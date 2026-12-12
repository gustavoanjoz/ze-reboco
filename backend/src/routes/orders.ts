import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv, Env, OrderStatus, SessionUser } from '../types';
import { quoteCart, type QuoteInput } from '../quote';
import { newId, nowIso, parseJson } from '../util';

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
    env.DB.prepare(
      `UPDATE orders SET status = ?, updated_at = ?, delivered_at = CASE WHEN ? = 'delivered' THEN ? ELSE delivered_at END
       WHERE id = ? AND status = ?`,
    ).bind(to, at, to, at, orderId, order.status),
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

const PAYMENT_METHODS = ['pix_on_delivery', 'cash', 'card_on_delivery'];
const SUBSTITUTION = ['similar', 'call', 'remove'];

interface CreateOrderInput extends QuoteInput {
  payment_method: 'pix_on_delivery' | 'cash' | 'card_on_delivery';
  substitution_policy?: 'similar' | 'call' | 'remove';
  change_for_cents?: number;
  notes?: string;
}

/** Cotação do carrinho para o checkout: taxa, veículo, frete grátis e "chega até". Não reserva nada. */
orderRoutes.post('/quote', async (c) => {
  const input = await c.req.json<QuoteInput>();
  const { quote } = await quoteCart(c.env.DB, c.var.user.id, input);
  return c.json({ quote });
});

orderRoutes.post('/', async (c) => {
  const input = await c.req.json<CreateOrderInput>();
  const db = c.env.DB;
  const user = c.var.user;

  if (!PAYMENT_METHODS.includes(input.payment_method)) throw new HTTPException(400, { message: 'invalid_payment_method' });
  const substitution = input.substitution_policy ?? 'call';
  if (!SUBSTITUTION.includes(substitution)) throw new HTTPException(400, { message: 'invalid_substitution_policy' });

  const { store, address, products, qtyById, quote } = await quoteCart(db, user.id, input);
  if (quote.problems.length) {
    throw new HTTPException(409, { message: quote.problems[0], cause: quote.out_of_stock });
  }

  const orderId = newId('o');
  const at = nowIso();
  const deliveryAddress = JSON.stringify({
    label: address.label, street: address.street, number: address.number, complement: address.complement,
    district: address.district, city: address.city, state: address.state, cep: address.cep,
    recipient_name: address.recipient_name, recipient_phone: address.recipient_phone,
    reference: address.reference, place_type: address.place_type,
  });

  // D1 executa o batch como uma transação.
  await db.batch([
    db
      .prepare(
        `INSERT INTO orders (id, customer_id, store_id, status, delivery_address, delivery_lat, delivery_lng,
                             subtotal_cents, delivery_fee_cents, total_cents, payment_method, change_for_cents, notes,
                             promised_at, vehicle, substitution_policy, total_weight_g, created_at, updated_at)
         VALUES (?, ?, ?, 'placed', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
      .bind(orderId, user.id, store.id, deliveryAddress, address.lat, address.lng, quote.subtotal_cents,
        quote.delivery_fee_cents, quote.total_cents, input.payment_method, input.change_for_cents ?? null,
        input.notes ?? null, quote.promised_at, quote.vehicle, substitution, quote.total_weight_g, at, at),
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

  return c.json({
    id: orderId,
    status: 'placed',
    subtotal_cents: quote.subtotal_cents,
    delivery_fee_cents: quote.delivery_fee_cents,
    total_cents: quote.total_cents,
    promised_at: quote.promised_at,
    vehicle: quote.vehicle,
    substitution_policy: substitution,
  }, 201);
});

orderRoutes.get('/', async (c) => {
  const { results } = await c.env.DB.prepare(
    `SELECT o.id, o.store_id, s.name AS store_name, o.status, o.total_cents, o.promised_at, o.delivered_at, o.created_at,
            (SELECT rating FROM order_reviews r WHERE r.order_id = o.id) AS rating
     FROM orders o JOIN stores s ON s.id = o.store_id
     WHERE o.customer_id = ? ORDER BY o.created_at DESC LIMIT 30`,
  )
    .bind(c.var.user.id)
    .all();
  return c.json({ orders: results });
});

orderRoutes.get('/:id', async (c) => {
  const { order } = await loadOrderFor(c.env, c.var.user, c.req.param('id'));
  const db = c.env.DB;
  const [{ results: items }, { results: events }, review, { results: issues }] = await Promise.all([
    db.prepare('SELECT product_id, name_snapshot AS name, unit, unit_price_cents, qty FROM order_items WHERE order_id = ?').bind(order.id).all(),
    db.prepare('SELECT status, created_at FROM order_events WHERE order_id = ? ORDER BY id').bind(order.id).all(),
    db.prepare('SELECT rating, comment, created_at FROM order_reviews WHERE order_id = ?').bind(order.id).first(),
    db.prepare('SELECT id, kind, product_id, description, photo_key, status, resolution, created_at FROM order_issues WHERE order_id = ? ORDER BY created_at').bind(order.id).all(),
  ]);
  const { store_owner_id: _hidden, ...rest } = order;
  const onTime = order.delivered_at && order.promised_at ? (order.delivered_at as string) <= (order.promised_at as string) : null;
  return c.json({
    order: { ...rest, delivery_address: parseJson(order.delivery_address, {}), on_time: onTime, items, events, review, issues },
  });
});

orderRoutes.post('/:id/cancel', async (c) => c.json(await changeStatus(c.env, c.var.user, c.req.param('id'), 'canceled')));

/** WebSocket com o status ao vivo. Autentica antes de repassar ao Durable Object. */
orderRoutes.get('/:id/live', async (c) => {
  if (c.req.header('Upgrade') !== 'websocket') throw new HTTPException(426, { message: 'websocket_required' });
  const { order } = await loadOrderFor(c.env, c.var.user, c.req.param('id'));
  const stub = c.env.ORDER_LIVE.get(c.env.ORDER_LIVE.idFromName(order.id));
  return stub.fetch('https://order-live/connect', { headers: { Upgrade: 'websocket' } });
});

/** Avaliação de 1 toque, só do cliente e só depois de entregue. */
orderRoutes.post('/:id/review', async (c) => {
  const { order, side } = await loadOrderFor(c.env, c.var.user, c.req.param('id'));
  if (side !== 'customer') throw new HTTPException(403, { message: 'forbidden' });
  if (order.status !== 'delivered') throw new HTTPException(409, { message: 'not_delivered' });
  const { rating, comment } = await c.req.json<{ rating: number; comment?: string }>();
  if (!Number.isInteger(rating) || rating < 1 || rating > 5) throw new HTTPException(400, { message: 'invalid_rating' });
  await c.env.DB.prepare(
    `INSERT INTO order_reviews (order_id, rating, comment) VALUES (?, ?, ?)
     ON CONFLICT(order_id) DO UPDATE SET rating = excluded.rating, comment = excluded.comment`,
  )
    .bind(order.id, rating, comment?.slice(0, 500) ?? null)
    .run();
  return c.json({ ok: true });
});

const ISSUE_KINDS = ['missing_item', 'wrong_item', 'damaged', 'late', 'other'];

/** "Reportar problema" no pedido. A foto vai depois, em PUT .../issues/:issueId/photo. */
orderRoutes.post('/:id/issues', async (c) => {
  const { order, side } = await loadOrderFor(c.env, c.var.user, c.req.param('id'));
  if (side !== 'customer') throw new HTTPException(403, { message: 'forbidden' });
  if (!['out_for_delivery', 'delivered'].includes(order.status)) throw new HTTPException(409, { message: 'too_early_to_report' });
  const b = await c.req.json<{ kind: string; product_id?: string; description?: string }>();
  if (!ISSUE_KINDS.includes(b.kind)) throw new HTTPException(400, { message: 'invalid_kind' });
  const id = newId('i');
  await c.env.DB.prepare(
    'INSERT INTO order_issues (id, order_id, reporter_id, kind, product_id, description) VALUES (?, ?, ?, ?, ?, ?)',
  )
    .bind(id, order.id, c.var.user.id, b.kind, b.product_id ?? null, (b.description ?? '').slice(0, 1000))
    .run();
  return c.json({ id }, 201);
});

orderRoutes.put('/:id/issues/:issueId/photo', async (c) => {
  if (!c.env.IMAGES) throw new HTTPException(503, { message: 'images_disabled' });
  const { order, side } = await loadOrderFor(c.env, c.var.user, c.req.param('id'));
  if (side !== 'customer') throw new HTTPException(403, { message: 'forbidden' });
  const type = c.req.header('Content-Type') ?? '';
  if (!['image/jpeg', 'image/heic', 'image/png', 'image/webp'].includes(type)) throw new HTTPException(415, { message: 'unsupported_image' });
  const len = Number(c.req.header('Content-Length') ?? 0);
  if (!len || len > 1_000_000) throw new HTTPException(413, { message: 'image_too_large' });
  const issueId = c.req.param('issueId');
  const key = `issues/${order.id}/${issueId}/${crypto.randomUUID()}`;
  const res = await c.env.DB.prepare('UPDATE order_issues SET photo_key = ? WHERE id = ? AND order_id = ?').bind(key, issueId, order.id).run();
  if (!res.meta.changes) throw new HTTPException(404, { message: 'issue_not_found' });
  await c.env.IMAGES.put(key, c.req.raw.body!, { httpMetadata: { contentType: type } });
  return c.json({ photo_key: key, url: `/img/${key}` });
});
