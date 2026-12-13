import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv } from '../types';
import { distanceKm, etaMinutes, parseJson } from '../util';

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
  prep_minutes: number;
  free_delivery_over_cents: number | null;
  logo_key: string | null;
  brand_color: string | null;
  district: string;
  city: string;
  is_open: number;
}

const STORES_PAGE = 20;

/**
 * Lojas ordenadas pela distância até (lat, lng), com `delivers_here`, prazo e taxa.
 * - padrão: só as que entregam no ponto (compatível com o app antigo).
 * - `scope=all`: todas as lojas, paginadas (`limit` padrão 20, máx. 50; `offset`, `next_offset`), para "Lojas perto de você".
 * A ordem vem do SQL por uma distância aproximada (plana, boa para uma cidade); a exata é calculada no Worker.
 */
catalogRoutes.get('/stores', async (c) => {
  const lat = Number(c.req.query('lat'));
  const lng = Number(c.req.query('lng'));
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) throw new HTTPException(400, { message: 'lat_lng_required' });
  const all = c.req.query('scope') === 'all';
  const offset = Math.max(0, Number(c.req.query('offset') ?? 0) || 0);
  const page = Math.min(50, Math.max(1, Number(c.req.query('limit') ?? STORES_PAGE) || STORES_PAGE));
  const kx = Math.cos((lat * Math.PI) / 180);

  const columns = `id, name, district, city, lat, lng, delivery_radius_km, min_order_cents, delivery_fee_cents, prep_minutes,
                   free_delivery_over_cents, logo_key, brand_color, is_open`;
  const order = '((lat - ?1) * (lat - ?1) + (lng - ?2) * (lng - ?2) * ?3 * ?3)';
  let rows: StoreRow[];
  if (all) {
    ({ results: rows } = await c.env.DB.prepare(`SELECT ${columns} FROM stores ORDER BY ${order}, id LIMIT ?4 OFFSET ?5`)
      .bind(lat, lng, kx, page + 1, offset)
      .all<StoreRow>());
  } else {
    const maxKm = 15; // maior raio aceito por loja
    const dLat = maxKm / 111;
    const dLng = maxKm / (111 * kx);
    ({ results: rows } = await c.env.DB.prepare(
      `SELECT ${columns} FROM stores WHERE lat BETWEEN ?4 AND ?5 AND lng BETWEEN ?6 AND ?7 ORDER BY ${order}`,
    )
      .bind(lat, lng, kx, lat - dLat, lat + dLat, lng - dLng, lng + dLng)
      .all<StoreRow>());
  }

  const stores = rows
    .slice(0, all ? page : undefined)
    .map((s) => {
      const km = distanceKm(lat, lng, s.lat, s.lng);
      return {
        ...s,
        is_open: s.is_open === 1,
        distance_km: Number(km.toFixed(2)),
        delivers_here: km <= s.delivery_radius_km,
        // Prazo de moto até este ponto (separação + trajeto); só faz sentido quando delivers_here.
        eta_minutes: etaMinutes(s.prep_minutes, km, 'moto'),
      };
    })
    .filter((s) => all || s.delivers_here);
  if (!all) stores.sort((a, b) => Number(b.is_open) - Number(a.is_open) || a.distance_km - b.distance_km);
  const nextOffset = all && rows.length > page ? offset + page : null;
  return c.json({ stores, next_offset: nextOffset });
});

catalogRoutes.get('/stores/:id', async (c) => {
  const store = await c.env.DB.prepare(
    `SELECT id, name, phone, street, number, district, city, state, lat, lng, delivery_radius_km,
            min_order_cents, delivery_fee_cents, car_delivery_fee_cents, free_delivery_over_cents, prep_minutes,
            moto_max_weight_g, moto_max_length_cm, eta_minutes, logo_key, brand_color, is_open
     FROM stores WHERE id = ?`,
  )
    .bind(c.req.param('id'))
    .first();
  if (!store) throw new HTTPException(404, { message: 'store_not_found' });
  return c.json({ store: { ...store, is_open: store.is_open === 1 } });
});

const PRODUCT_COLUMNS = `p.id, p.category_id, p.name, p.description, p.brand, p.sku, p.ean, p.unit, p.price_cents,
  p.stock_qty, p.image_key, p.image_url, p.weight_g, p.length_cm, p.width_cm, p.height_cm, p.attributes`;

export const productOut = (p: Record<string, unknown>) => ({ ...p, attributes: parseJson(p.attributes, {}) });

/** Termos da busca + sinônimos do balcão, já no formato de consulta do FTS5. */
async function ftsQuery(db: D1Database, q: string): Promise<string | null> {
  const clean = q.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9 ]/g, ' ').trim();
  const words = clean.split(/\s+/).filter((w) => w.length > 0).slice(0, 6);
  if (!words.length) return null;
  const { results } = await db
    .prepare(`SELECT term, synonym FROM search_synonyms WHERE term IN (${[clean, ...words].map(() => '?').join(',')})`)
    .bind(clean, ...words)
    .all<{ term: string; synonym: string }>();
  const phrase = (t: string) => `"${t.replace(/"/g, '')}"*`;
  // Cada palavra (ou um sinônimo dela) precisa aparecer; sinônimo da frase inteira também vale.
  const perWord = words.map((w) => {
    const alts = [w, ...results.filter((r) => r.term === w).map((r) => r.synonym)];
    return `(${alts.map(phrase).join(' OR ')})`;
  });
  const whole = results.filter((r) => r.term === clean && words.length > 1).map((r) => phrase(r.synonym));
  return [perWord.join(' AND '), ...whole].map((x) => `(${x})`).join(' OR ');
}

catalogRoutes.get('/stores/:id/products', async (c) => {
  const category = c.req.query('category');
  const q = c.req.query('q')?.trim();
  const offset = Math.max(0, Number(c.req.query('offset') ?? 0) || 0);
  const db = c.env.DB;

  const match = q ? await ftsQuery(db, q) : null;
  let sql = match
    ? `SELECT ${PRODUCT_COLUMNS} FROM products_fts f JOIN products p ON p.rowid = f.rowid
       WHERE products_fts MATCH ? AND p.store_id = ? AND p.is_active = 1`
    : `SELECT ${PRODUCT_COLUMNS} FROM products p WHERE p.store_id = ? AND p.is_active = 1`;
  const params: unknown[] = match ? [match, c.req.param('id')] : [c.req.param('id')];
  if (q && !match) return c.json({ products: [], next_offset: null });
  if (category) {
    sql += ' AND p.category_id = ?';
    params.push(category);
  }
  sql += match ? ' ORDER BY bm25(products_fts), p.name' : ' ORDER BY p.name';
  sql += ' LIMIT ? OFFSET ?';
  params.push(PAGE + 1, offset);

  const { results } = await db.prepare(sql).bind(...params).all();
  const hasMore = results.length > PAGE;
  c.header('Cache-Control', 'public, max-age=60');
  return c.json({ products: results.slice(0, PAGE).map(productOut), next_offset: hasMore ? offset + PAGE : null });
});
