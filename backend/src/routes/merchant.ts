import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import { requireRole } from '../auth';
import type { AppEnv, OrderStatus } from '../types';
import { ORDER_STATUSES } from '../types';
import { newId, nowIso } from '../util';
import { changeStatus } from './orders';

/** Rotas do lojista. No piloto a própria loja entrega e avança os status. */
export const merchantRoutes = new Hono<AppEnv>();
merchantRoutes.use('*', requireRole('merchant', 'admin'));

const MAX_IMAGE_BYTES = 1_000_000;

async function ownStoreId(c: { env: AppEnv['Bindings']; var: AppEnv['Variables'] }) {
  const store = await c.env.DB.prepare('SELECT id FROM stores WHERE owner_id = ? LIMIT 1').bind(c.var.user.id).first<{ id: string }>();
  if (!store) throw new HTTPException(404, { message: 'no_store' });
  return store.id;
}

merchantRoutes.patch('/store', async (c) => {
  const storeId = await ownStoreId(c);
  const b = await c.req.json<{ is_open?: boolean; min_order_cents?: number; delivery_fee_cents?: number; eta_minutes?: number }>();
  await c.env.DB.prepare(
    `UPDATE stores SET is_open = COALESCE(?, is_open), min_order_cents = COALESCE(?, min_order_cents),
       delivery_fee_cents = COALESCE(?, delivery_fee_cents), eta_minutes = COALESCE(?, eta_minutes) WHERE id = ?`,
  )
    .bind(b.is_open === undefined ? null : Number(b.is_open), b.min_order_cents ?? null, b.delivery_fee_cents ?? null, b.eta_minutes ?? null, storeId)
    .run();
  return c.json({ ok: true });
});

merchantRoutes.get('/orders', async (c) => {
  const storeId = await ownStoreId(c);
  const status = c.req.query('status');
  const { results } = await c.env.DB.prepare(
    `SELECT id, status, total_cents, payment_method, created_at FROM orders
     WHERE store_id = ? AND (? IS NULL OR status = ?) ORDER BY created_at DESC LIMIT 50`,
  )
    .bind(storeId, status ?? null, status ?? null)
    .all();
  return c.json({ orders: results });
});

merchantRoutes.post('/orders/:id/status', async (c) => {
  const { status } = await c.req.json<{ status: OrderStatus }>();
  if (!ORDER_STATUSES.includes(status)) throw new HTTPException(400, { message: 'invalid_status' });
  return c.json(await changeStatus(c.env, c.var.user, c.req.param('id'), status));
});

interface ProductInput {
  category_id: string;
  name: string;
  description?: string;
  brand?: string;
  unit?: string;
  price_cents: number;
  stock_qty?: number;
  is_active?: boolean;
}

merchantRoutes.get('/products', async (c) => {
  const storeId = await ownStoreId(c);
  const { results } = await c.env.DB.prepare('SELECT * FROM products WHERE store_id = ? ORDER BY name').bind(storeId).all();
  return c.json({ products: results });
});

merchantRoutes.post('/products', async (c) => {
  const storeId = await ownStoreId(c);
  const p = await c.req.json<ProductInput>();
  if (!p.name || !p.category_id || !Number.isInteger(p.price_cents)) throw new HTTPException(400, { message: 'invalid_product' });
  const id = newId('p');
  await c.env.DB.prepare(
    `INSERT INTO products (id, store_id, category_id, name, description, brand, unit, price_cents, stock_qty, is_active)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(id, storeId, p.category_id, p.name, p.description ?? '', p.brand ?? null, p.unit ?? 'un', p.price_cents, p.stock_qty ?? 0, Number(p.is_active ?? true))
    .run();
  return c.json({ id }, 201);
});

merchantRoutes.patch('/products/:id', async (c) => {
  const storeId = await ownStoreId(c);
  const p = await c.req.json<Partial<ProductInput>>();
  const res = await c.env.DB.prepare(
    `UPDATE products SET category_id = COALESCE(?, category_id), name = COALESCE(?, name),
       description = COALESCE(?, description), brand = COALESCE(?, brand), unit = COALESCE(?, unit),
       price_cents = COALESCE(?, price_cents), stock_qty = COALESCE(?, stock_qty),
       is_active = COALESCE(?, is_active), updated_at = ?
     WHERE id = ? AND store_id = ?`,
  )
    .bind(p.category_id ?? null, p.name ?? null, p.description ?? null, p.brand ?? null, p.unit ?? null, p.price_cents ?? null,
      p.stock_qty ?? null, p.is_active === undefined ? null : Number(p.is_active), nowIso(), c.req.param('id'), storeId)
    .run();
  if (!res.meta.changes) throw new HTTPException(404, { message: 'product_not_found' });
  return c.json({ ok: true });
});

merchantRoutes.delete('/products/:id', async (c) => {
  const storeId = await ownStoreId(c);
  // Desativa em vez de apagar: pedidos antigos apontam para o produto.
  await c.env.DB.prepare('UPDATE products SET is_active = 0 WHERE id = ? AND store_id = ?').bind(c.req.param('id'), storeId).run();
  return c.body(null, 204);
});

/** Upload da foto (JPEG ou HEIC já comprimido no iPhone, até 1 MB) para o R2. */
merchantRoutes.put('/products/:id/image', async (c) => {
  if (!c.env.IMAGES) throw new HTTPException(503, { message: 'images_disabled' });
  const storeId = await ownStoreId(c);
  const type = c.req.header('Content-Type') ?? '';
  if (!['image/jpeg', 'image/heic', 'image/png', 'image/webp'].includes(type)) throw new HTTPException(415, { message: 'unsupported_image' });
  const len = Number(c.req.header('Content-Length') ?? 0);
  if (!len || len > MAX_IMAGE_BYTES) throw new HTTPException(413, { message: 'image_too_large' });

  const productId = c.req.param('id');
  const owned = await c.env.DB.prepare('SELECT id FROM products WHERE id = ? AND store_id = ?').bind(productId, storeId).first();
  if (!owned) throw new HTTPException(404, { message: 'product_not_found' });

  const key = `products/${productId}/${crypto.randomUUID()}`;
  await c.env.IMAGES!.put(key, c.req.raw.body!, { httpMetadata: { contentType: type } });
  await c.env.DB.prepare('UPDATE products SET image_key = ?, updated_at = ? WHERE id = ?').bind(key, nowIso(), productId).run();
  return c.json({ image_key: key, url: `/img/${key}` });
});
