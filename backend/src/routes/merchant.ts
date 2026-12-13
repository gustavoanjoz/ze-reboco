import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import { requireRole } from '../auth';
import type { AppEnv, OrderStatus } from '../types';
import { ORDER_STATUSES } from '../types';
import { newId, nowIso } from '../util';
import { productOut } from './catalog';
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
  const b = await c.req.json<{
    is_open?: boolean; min_order_cents?: number; delivery_fee_cents?: number; prep_minutes?: number;
    car_delivery_fee_cents?: number | null; free_delivery_over_cents?: number | null;
    moto_max_weight_g?: number; moto_max_length_cm?: number; brand_color?: string;
  }>();
  if (b.brand_color !== undefined && !/^#[0-9A-Fa-f]{6}$/.test(b.brand_color)) throw new HTTPException(400, { message: 'invalid_brand_color' });
  // Campos que aceitam null (desligar carro / frete grátis) só mudam quando vêm no corpo.
  const has = (k: string) => Object.prototype.hasOwnProperty.call(b, k);
  await c.env.DB.prepare(
    `UPDATE stores SET is_open = COALESCE(?, is_open), min_order_cents = COALESCE(?, min_order_cents),
       delivery_fee_cents = COALESCE(?, delivery_fee_cents), prep_minutes = COALESCE(?, prep_minutes),
       moto_max_weight_g = COALESCE(?, moto_max_weight_g), moto_max_length_cm = COALESCE(?, moto_max_length_cm), brand_color = COALESCE(?, brand_color),
       car_delivery_fee_cents = CASE WHEN ? THEN ? ELSE car_delivery_fee_cents END,
       free_delivery_over_cents = CASE WHEN ? THEN ? ELSE free_delivery_over_cents END
     WHERE id = ?`,
  )
    .bind(b.is_open === undefined ? null : Number(b.is_open), b.min_order_cents ?? null, b.delivery_fee_cents ?? null,
      b.prep_minutes ?? null, b.moto_max_weight_g ?? null, b.moto_max_length_cm ?? null, b.brand_color ?? null,
      Number(has('car_delivery_fee_cents')), b.car_delivery_fee_cents ?? null,
      Number(has('free_delivery_over_cents')), b.free_delivery_over_cents ?? null, storeId)
    .run();
  return c.json({ ok: true });
});

merchantRoutes.get('/orders', async (c) => {
  const storeId = await ownStoreId(c);
  const status = c.req.query('status');
  const { results } = await c.env.DB.prepare(
    `SELECT id, status, total_cents, payment_method, vehicle, substitution_policy, promised_at, delivered_at, created_at,
            (SELECT COUNT(*) FROM order_issues i WHERE i.order_id = orders.id AND i.status = 'open') AS open_issues
     FROM orders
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
  sku?: string;
  ean?: string;
  weight_g?: number;
  length_cm?: number;
  width_cm?: number;
  height_cm?: number;
  image_url?: string;
  attributes?: Record<string, string | number | boolean>;
}

merchantRoutes.get('/products', async (c) => {
  const storeId = await ownStoreId(c);
  const { results } = await c.env.DB.prepare('SELECT * FROM products WHERE store_id = ? ORDER BY name').bind(storeId).all();
  return c.json({ products: results.map(productOut) });
});

merchantRoutes.post('/products', async (c) => {
  const storeId = await ownStoreId(c);
  const p = await c.req.json<ProductInput>();
  if (p.image_url !== undefined && !/^https:\/\//.test(p.image_url)) throw new HTTPException(400, { message: 'invalid_image_url' });
  if (!p.name || !p.category_id || !Number.isInteger(p.price_cents)) throw new HTTPException(400, { message: 'invalid_product' });
  const id = newId('p');
  await c.env.DB.prepare(
    `INSERT INTO products (id, store_id, category_id, name, description, brand, unit, price_cents, stock_qty, is_active,
                           sku, ean, weight_g, length_cm, width_cm, height_cm, attributes, image_url)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(id, storeId, p.category_id, p.name, p.description ?? '', p.brand ?? null, p.unit ?? 'un', p.price_cents, p.stock_qty ?? 0,
      Number(p.is_active ?? true), p.sku ?? null, p.ean ?? null, p.weight_g ?? null, p.length_cm ?? null, p.width_cm ?? null,
      p.height_cm ?? null, JSON.stringify(p.attributes ?? {}), p.image_url ?? null)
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
       is_active = COALESCE(?, is_active), sku = COALESCE(?, sku), ean = COALESCE(?, ean),
       weight_g = COALESCE(?, weight_g), length_cm = COALESCE(?, length_cm), width_cm = COALESCE(?, width_cm),
       height_cm = COALESCE(?, height_cm), attributes = COALESCE(?, attributes),
       image_url = COALESCE(?, image_url), updated_at = ?
     WHERE id = ? AND store_id = ?`,
  )
    .bind(p.category_id ?? null, p.name ?? null, p.description ?? null, p.brand ?? null, p.unit ?? null, p.price_cents ?? null,
      p.stock_qty ?? null, p.is_active === undefined ? null : Number(p.is_active), p.sku ?? null, p.ean ?? null,
      p.weight_g ?? null, p.length_cm ?? null, p.width_cm ?? null, p.height_cm ?? null,
      p.attributes ? JSON.stringify(p.attributes) : null, p.image_url ?? null, nowIso(), c.req.param('id'), storeId)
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

merchantRoutes.get('/issues', async (c) => {
  const storeId = await ownStoreId(c);
  const status = c.req.query('status') ?? 'open';
  const { results } = await c.env.DB.prepare(
    `SELECT i.id, i.order_id, i.kind, i.product_id, i.description, i.photo_key, i.status, i.resolution, i.created_at
     FROM order_issues i JOIN orders o ON o.id = i.order_id
     WHERE o.store_id = ? AND i.status = ? ORDER BY i.created_at DESC LIMIT 50`,
  )
    .bind(storeId, status)
    .all();
  return c.json({ issues: results });
});

merchantRoutes.post('/issues/:id/resolve', async (c) => {
  const storeId = await ownStoreId(c);
  const { resolution } = await c.req.json<{ resolution?: string }>();
  const res = await c.env.DB.prepare(
    `UPDATE order_issues SET status = 'resolved', resolution = ?
     WHERE id = ? AND order_id IN (SELECT id FROM orders WHERE store_id = ?)`,
  )
    .bind((resolution ?? '').slice(0, 500), c.req.param('id'), storeId)
    .run();
  if (!res.meta.changes) throw new HTTPException(404, { message: 'issue_not_found' });
  return c.json({ ok: true });
});

/**
 * Métricas de confiança da loja nos últimos `days` dias (padrão 30):
 * % entregue no prazo, nota média, % de pedidos com problema e recompra em 30 dias
 * (clientes com entrega entre 60 e 30 dias atrás que pediram de novo em até 30 dias).
 */
merchantRoutes.get('/metrics', async (c) => {
  const storeId = await ownStoreId(c);
  const days = Math.min(365, Math.max(1, Number(c.req.query('days') ?? 30) || 30));
  const since = new Date(Date.now() - days * 864e5).toISOString();
  const d30 = new Date(Date.now() - 30 * 864e5).toISOString();
  const d60 = new Date(Date.now() - 60 * 864e5).toISOString();
  const db = c.env.DB;

  const [delivery, rating, issues, repurchase] = await Promise.all([
    db.prepare(
      `SELECT COUNT(*) AS delivered, SUM(CASE WHEN delivered_at <= promised_at THEN 1 ELSE 0 END) AS on_time
       FROM orders WHERE store_id = ? AND status = 'delivered' AND delivered_at >= ?`,
    ).bind(storeId, since).first<{ delivered: number; on_time: number | null }>(),
    db.prepare(
      `SELECT AVG(r.rating) AS avg_rating, COUNT(*) AS reviews FROM order_reviews r JOIN orders o ON o.id = r.order_id
       WHERE o.store_id = ? AND r.created_at >= ?`,
    ).bind(storeId, since).first<{ avg_rating: number | null; reviews: number }>(),
    db.prepare(
      `SELECT COUNT(DISTINCT i.order_id) AS with_issue FROM order_issues i JOIN orders o ON o.id = i.order_id
       WHERE o.store_id = ? AND i.created_at >= ?`,
    ).bind(storeId, since).first<{ with_issue: number }>(),
    db.prepare(
      `WITH base AS (
         SELECT customer_id, MIN(delivered_at) AS first_at FROM orders
         WHERE store_id = ? AND status = 'delivered' AND delivered_at BETWEEN ? AND ?
         GROUP BY customer_id)
       SELECT COUNT(*) AS customers,
              SUM(CASE WHEN EXISTS (
                SELECT 1 FROM orders o2 WHERE o2.store_id = ? AND o2.customer_id = base.customer_id
                  AND o2.created_at > base.first_at
                  AND o2.created_at <= strftime('%Y-%m-%dT%H:%M:%fZ', base.first_at, '+30 days')
              ) THEN 1 ELSE 0 END) AS repurchased
       FROM base`,
    ).bind(storeId, d60, d30, storeId).first<{ customers: number; repurchased: number | null }>(),
  ]);

  const pct = (part: number | null | undefined, total: number | undefined) =>
    total ? Math.round(((part ?? 0) / total) * 1000) / 10 : null;
  return c.json({
    days,
    delivered: delivery?.delivered ?? 0,
    on_time_pct: pct(delivery?.on_time, delivery?.delivered),
    avg_rating: rating?.avg_rating ? Math.round(rating.avg_rating * 10) / 10 : null,
    reviews: rating?.reviews ?? 0,
    issue_pct: pct(issues?.with_issue, delivery?.delivered),
    repurchase_30d_pct: pct(repurchase?.repurchased, repurchase?.customers),
    repurchase_base_customers: repurchase?.customers ?? 0,
  });
});
