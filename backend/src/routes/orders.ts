import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv, Env, OrderStatus, SessionUser } from '../types';
import { distanceKm, newId, nowIso } from '../util';

/** Quem pode levar o pedido de um status para outro. */
const TRANSITIONS: Record<OrderStatus, Partial<Record<OrderStatus, Array<'customer' | 'store'>>>> = {
  placed: { accepted: ['store'], rejected: ['store'], canceled: ['customer', 'store'] },
  accepted: { preparing: ['store'], canceled: ['store'] },
  preparing: { out_for_delivery: ['store'], canceled: ['store'] },
  out_for_delivery: { delivered: ['store'] },
  delivered: {},
  canceled: {},
  rejected: {},
};

interface OrderRow {
  id: string;
  customer_id: string;
  store_id: string;
  status: OrderStatus;
  [k: string]: unknown;
}

async function loadOrderFor(env: Env, user: SessionUser, orderId: string) {
  const order = await env.DB.prepare(
    `SELECT o.*, s.owner_id AS store_owner_id, s.name AS store_name FROM orders o
     JOIN stores s ON s.id = o.store_id WHERE o.id = ?`,
  )
    .bind(orderId)
    .first<OrderRow & { store_owner_id: string }>();
  if (!order) throw new HTTPException(404, { message: 'order_not_found' });
  const side = order.customer_id === user.id ? 'customer' : order.store_owner_id === user.id || user.role === 'admin' ? 'store' : null;
  if (!side) throw new HTTPException(404, { message: 'order_not_found' });
  return { order, side } as const;
}

/** Muda o status, grava o evento e avisa quem está acompanhando ao vivo. */
export async function changeStatus(env: Env, user: SessionUser, orderId: string, to: OrderStatus) {
  const { order, side } = await loadOrderFor(env, user, orderId);
  const allowed = TRANSITIONS[order.status]?.[to];
  if (!allowed || !allowed.includes(side)) throw new HTTPException(409, { message: 'invalid_transition' });

  const at = nowIso();
  const stmts = [
    env.DB.prepare('UPDATE orders SET status = ?, updated_at = ? WHERE id = ? AND status = ?').bind(to, at, orderId, order.status),
    env.DB.prepare('INSERT INTO order_events (order_id, status, actor_id, created_at) VALUES (?, ?, ?, ?)').bind(orderId, to, user.id, at),
  ];
  if (to === 'canceled' || to === 'rejected') {
    // Devolve o estoque
    stmts.push(
      env.DB.prepare(
        `UPDATE products SET stock_qty = stock_qty + (SELECT qty FROM order_items WHERE order_id = ? AND product_id = products.id)
         WHERE id IN (SELECT product_id FROM order_items WHERE order_id = ?)`,
      ).bind(orderId, orderId),
    );
  }
  const [upd] = await env.DB.batch(stmts);
  if (!upd.meta.changes) throw new HTTPException(409, { message: 'status_changed_concurrently' });

  const stub = env.ORDER_LIVE.get(env.ORDER_LIVE.idFromName(orderId));
  await stub.fetch('https://order-live/notify', { method: 'POST', body: JSON.stringify({ order_id: orderId, status: to, at }) });
  return { id: orderId, status: to, updated_at: at };
}

export const orderRoutes = new Hono<AppEnv>();

interface CreateOrderInput {
  store_id: string;
  address_id: string;
  items: Array<{ product_id: string; qty: number }>;
  payment_method: 'pix_on_delivery' | 'cash' | 'card_on_delivery';
  change_for_cents?: number;
  notes?: string;
}

orderRoutes.post('/', async (c) => {
  const input = await c.req.json<CreateOrderInput>();
  const db = c.env.DB;
  const user = c.var.user;

  if (!input.items?.length || input.items.length > 50) throw new HTTPException(400, { message: 'invalid_items' });
  if (!['pix_on_delivery', 'cash', 'card_on_delivery'].includes(input.payment_method)) {
    throw new HTTPException(400, { message: 'invalid_payment_method' });
  }
  const qtyById = new Map<string, number>();
  for (const it of input.items) {
    if (!Number.isInteger(it.qty) || it.qty < 1 || it.qty > 999) throw new HTTPException(400, { message: 'invalid_qty' });
    qtyById.set(it.product_id, (qtyById.get(it.product_id) ?? 0) + it.qty);
  }

  const [store, address] = await Promise.all([
    db.prepare('SELECT * FROM stores WHERE id = ?').bind(input.store_id).first<Record<string, any>>(),
    db.prepare('SELECT * FROM addresses WHERE id = ? AND user_id = ?').bind(input.address_id, user.id).first<Record<string, any>>(),
  ]);
  if (!store) throw new HTTPException(404, { message: 'store_not_found' });
  if (!store.is_open) throw new HTTPException(409, { message: 'store_closed' });
  if (!address) throw new HTTPException(404, { message: 'address_not_found' });
  if (distanceKm(store.lat, store.lng, address.lat, address.lng) > store.delivery_radius_km) {
    throw new HTTPException(409, { message: 'out_of_delivery_area' });
  }

  const ids = [...qtyById.keys()];
  const { results: products } = await db
    .prepare(
      `SELECT id, name, unit, price_cents, stock_qty FROM products
       WHERE store_id = ? AND is_active = 1 AND id IN (${ids.map(() => '?').join(',')})`,
    )
    .bind(store.id, ...ids)
    .all<{ id: string; name: string; unit: string; price_cents: number; stock_qty: number }>();
  if (products.length !== ids.length) throw new HTTPException(409, { message: 'product_unavailable' });
  for (const p of products) {
    if (p.stock_qty < qtyById.get(p.id)!) throw new HTTPException(409, { message: 'out_of_stock', cause: p.id });
  }

  const subtotal = products.reduce((sum, p) => sum + p.price_cents * qtyById.get(p.id)!, 0);
  if (subtotal < store.min_order_cents) throw new HTTPException(409, { message: 'below_min_order' });
  const total = subtotal + store.delivery_fee_cents;

  const orderId = newId('o');
  const at = nowIso();
  const deliveryAddress = JSON.stringify({
    label: address.label, street: address.street, number: address.number, complement: address.complement,
    district: address.district, city: address.city, state: address.state, cep: address.cep,
  });

  // D1 executa o batch como uma transação.
  await db.batch([
    db
      .prepare(
        `INSERT INTO orders (id, customer_id, store_id, status, delivery_address, delivery_lat, delivery_lng,
                             subtotal_cents, delivery_fee_cents, total_cents, payment_method, change_for_cents, notes,
                             created_at, updated_at)
         VALUES (?, ?, ?, 'placed', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
      .bind(orderId, user.id, store.id, deliveryAddress, address.lat, address.lng, subtotal, store.delivery_fee_cents,
        total, input.payment_method, input.change_for_cents ?? null, input.notes ?? null, at, at),
    ...products.map((p) =>
      db
        .prepare('INSERT INTO order_items (order_id, product_id, name_snapshot, unit, unit_price_cents, qty) VALUES (?, ?, ?, ?, ?, ?)')
        .bind(orderId, p.id, p.name, p.unit, p.price_cents, qtyById.get(p.id)!),
    ),
    ...products.map((p) =>
      db.prepare('UPDATE products SET stock_qty = stock_qty - ? WHERE id = ?').bind(qtyById.get(p.id)!, p.id),
    ),
    db.prepare("INSERT INTO order_events (order_id, status, actor_id, created_at) VALUES (?, 'placed', ?, ?)").bind(orderId, user.id, at),
  ]);
  // Suposição de piloto: a corrida entre dois pedidos do último item é rara; a loja pode rejeitar o pedido.

  return c.json({ id: orderId, status: 'placed', subtotal_cents: subtotal, delivery_fee_cents: store.delivery_fee_cents, total_cents: total }, 201);
});

orderRoutes.get('/', async (c) => {
  const { results } = await c.env.DB.prepare(
    `SELECT o.id, o.store_id, s.name AS store_name, o.status, o.total_cents, o.created_at
     FROM orders o JOIN stores s ON s.id = o.store_id
     WHERE o.customer_id = ? ORDER BY o.created_at DESC LIMIT 30`,
  )
    .bind(c.var.user.id)
    .all();
  return c.json({ orders: results });
});

orderRoutes.get('/:id', async (c) => {
  const { order } = await loadOrderFor(c.env, c.var.user, c.req.param('id'));
  const [{ results: items }, { results: events }] = await Promise.all([
    c.env.DB.prepare('SELECT product_id, name_snapshot AS name, unit, unit_price_cents, qty FROM order_items WHERE order_id = ?').bind(order.id).all(),
    c.env.DB.prepare('SELECT status, created_at FROM order_events WHERE order_id = ? ORDER BY id').bind(order.id).all(),
  ]);
  const { store_owner_id: _hidden, ...rest } = order;
  return c.json({ order: { ...rest, delivery_address: JSON.parse(order.delivery_address as string), items, events } });
});

orderRoutes.post('/:id/cancel', async (c) => c.json(await changeStatus(c.env, c.var.user, c.req.param('id'), 'canceled')));

/** WebSocket com o status ao vivo. Autentica antes de repassar ao Durable Object. */
orderRoutes.get('/:id/live', async (c) => {
  if (c.req.header('Upgrade') !== 'websocket') throw new HTTPException(426, { message: 'websocket_required' });
  const { order } = await loadOrderFor(c.env, c.var.user, c.req.param('id'));
  const stub = c.env.ORDER_LIVE.get(c.env.ORDER_LIVE.idFromName(order.id));
  return stub.fetch('https://order-live/connect', { headers: { Upgrade: 'websocket' } });
});
