import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv } from '../types';
import { distanceKm } from '../util';

export const catalogRoutes = new Hono<AppEnv>();

const PAGE = 30;

catalogRoutes.get('/categories', async (c) => {
  const { results } = await c.env.DB.prepare('SELECT id, name, icon FROM categories ORDER BY sort').all();
  c.header('Cache-Control', 'public, max-age=3600');
  return c.json({ categories: results });
});

interface StoreRow {
  id: string;
  name: string;
  lat: number;
  lng: number;
  delivery_radius_km: number;
  min_order_cents: number;
  delivery_fee_cents: number;
  eta_minutes: number;
  logo_key: string | null;
  is_open: number;
}

/** Lojas que entregam no ponto (lat, lng). Filtro grosso por caixa no SQL, fino no Worker. */
catalogRoutes.get('/stores', async (c) => {
  const lat = Number(c.req.query('lat'));
  const lng = Number(c.req.query('lng'));
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) throw new HTTPException(400, { message: 'lat_lng_required' });

  const maxKm = 15; // maior raio aceito por loja
  const dLat = maxKm / 111;
  const dLng = maxKm / (111 * Math.cos((lat * Math.PI) / 180));
  const { results } = await c.env.DB.prepare(
    `SELECT id, name, lat, lng, delivery_radius_km, min_order_cents, delivery_fee_cents, eta_minutes, logo_key, is_open
     FROM stores WHERE lat BETWEEN ? AND ? AND lng BETWEEN ? AND ?`,
  )
    .bind(lat - dLat, lat + dLat, lng - dLng, lng + dLng)
    .all<StoreRow>();

  const stores = results
    .map((s) => ({ ...s, is_open: s.is_open === 1, distance_km: Number(distanceKm(lat, lng, s.lat, s.lng).toFixed(2)) }))
    .filter((s) => s.distance_km <= s.delivery_radius_km)
    .sort((a, b) => Number(b.is_open) - Number(a.is_open) || a.distance_km - b.distance_km);
  return c.json({ stores });
});

catalogRoutes.get('/stores/:id', async (c) => {
  const store = await c.env.DB.prepare(
    `SELECT id, name, phone, street, number, district, city, state, lat, lng, delivery_radius_km,
            min_order_cents, delivery_fee_cents, eta_minutes, logo_key, is_open
     FROM stores WHERE id = ?`,
  )
    .bind(c.req.param('id'))
    .first();
  if (!store) throw new HTTPException(404, { message: 'store_not_found' });
  return c.json({ store: { ...store, is_open: store.is_open === 1 } });
});

catalogRoutes.get('/stores/:id/products', async (c) => {
  const category = c.req.query('category');
  const q = c.req.query('q')?.trim();
  const offset = Math.max(0, Number(c.req.query('offset') ?? 0) || 0);

  let sql = `SELECT id, category_id, name, description, brand, unit, price_cents, stock_qty, image_key
             FROM products WHERE store_id = ? AND is_active = 1`;
  const params: unknown[] = [c.req.param('id')];
  if (category) {
    sql += ' AND category_id = ?';
    params.push(category);
  }
  if (q) {
    sql += ' AND name LIKE ?';
    params.push(`%${q.replace(/[%_]/g, '')}%`);
  }
  sql += ' ORDER BY name LIMIT ? OFFSET ?';
  params.push(PAGE + 1, offset);

  const { results } = await c.env.DB.prepare(sql).bind(...params).all();
  const hasMore = results.length > PAGE;
  c.header('Cache-Control', 'public, max-age=60');
  return c.json({ products: results.slice(0, PAGE), next_offset: hasMore ? offset + PAGE : null });
});
