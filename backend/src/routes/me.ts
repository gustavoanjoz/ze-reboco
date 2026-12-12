import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv } from '../types';
import { newId } from '../util';

export const meRoutes = new Hono<AppEnv>();

meRoutes.get('/', (c) => c.json({ user: c.var.user }));

meRoutes.patch('/', async (c) => {
  const body = await c.req.json<{ name?: string; phone?: string }>();
  await c.env.DB.prepare('UPDATE users SET name = COALESCE(?, name), phone = COALESCE(?, phone) WHERE id = ?')
    .bind(body.name ?? null, body.phone ?? null, c.var.user.id)
    .run();
  const user = await c.env.DB.prepare('SELECT id, name, email, phone, role FROM users WHERE id = ?')
    .bind(c.var.user.id)
    .first();
  return c.json({ user });
});

meRoutes.get('/addresses', async (c) => {
  const { results } = await c.env.DB.prepare('SELECT * FROM addresses WHERE user_id = ? ORDER BY created_at')
    .bind(c.var.user.id)
    .all();
  return c.json({ addresses: results });
});

interface AddressInput {
  label?: string;
  street: string;
  number: string;
  complement?: string;
  district: string;
  city: string;
  state: string;
  cep: string;
  lat: number;
  lng: number;
  recipient_name?: string;
  recipient_phone?: string;
  reference?: string;
  place_type?: 'casa' | 'obra' | 'loja' | 'outro';
}

meRoutes.post('/addresses', async (c) => {
  const a = await c.req.json<AddressInput>();
  for (const k of ['street', 'number', 'district', 'city', 'state', 'cep'] as const) {
    if (!a[k]) throw new HTTPException(400, { message: `missing_${k}` });
  }
  if (!Number.isFinite(a.lat) || !Number.isFinite(a.lng)) throw new HTTPException(400, { message: 'lat_lng_required' });
  const placeType = a.place_type ?? 'casa';
  if (!['casa', 'obra', 'loja', 'outro'].includes(placeType)) throw new HTTPException(400, { message: 'invalid_place_type' });
  const id = newId('a');
  await c.env.DB.prepare(
    `INSERT INTO addresses (id, user_id, label, street, number, complement, district, city, state, cep, lat, lng,
                            recipient_name, recipient_phone, reference, place_type)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(id, c.var.user.id, a.label ?? 'Casa', a.street, a.number, a.complement ?? null, a.district, a.city, a.state, a.cep,
      a.lat, a.lng, a.recipient_name ?? null, a.recipient_phone ?? null, a.reference ?? null, placeType)
    .run();
  return c.json({ id }, 201);
});

meRoutes.delete('/addresses/:id', async (c) => {
  await c.env.DB.prepare('DELETE FROM addresses WHERE id = ? AND user_id = ?').bind(c.req.param('id'), c.var.user.id).run();
  return c.body(null, 204);
});
