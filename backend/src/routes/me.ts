import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv } from '../types';
import { newId } from '../util';
import { normalizePhone } from '../password';

export const meRoutes = new Hono<AppEnv>();

async function profileExtras(db: D1Database, userId: string) {
  const row = await db
    .prepare(
      `SELECT u.phone, u.password_hash IS NOT NULL AS has_password, a.updated_at AS avatar_updated_at
       FROM users u LEFT JOIN user_avatars a ON a.user_id = u.id WHERE u.id = ?`,
    )
    .bind(userId)
    .first<{ phone: string | null; has_password: number; avatar_updated_at: string | null }>();
  return {
    phone: row?.phone ?? null,
    has_password: !!row?.has_password,
    has_avatar: !!row?.avatar_updated_at,
    avatar_updated_at: row?.avatar_updated_at ?? null,
  };
}

meRoutes.get('/', async (c) => c.json({ user: { ...c.var.user, ...(await profileExtras(c.env.DB, c.var.user.id)) } }));

const MAX_AVATAR_BYTES = 200_000;

/** Foto de perfil: corpo binário JPEG ou PNG, até 200 KB. Guardada no D1 enquanto não há R2. */
meRoutes.put('/avatar', async (c) => {
  const type = (c.req.header('Content-Type') ?? '').split(';')[0].trim();
  if (!['image/jpeg', 'image/png'].includes(type)) throw new HTTPException(415, { message: 'unsupported_image' });
  const declared = Number(c.req.header('Content-Length') ?? 0);
  if (declared > MAX_AVATAR_BYTES) throw new HTTPException(413, { message: 'image_too_large' });
  const bytes = new Uint8Array(await c.req.arrayBuffer());
  if (!bytes.length) throw new HTTPException(400, { message: 'empty_image' });
  if (bytes.length > MAX_AVATAR_BYTES) throw new HTTPException(413, { message: 'image_too_large' });
  // Confere a assinatura do arquivo, não só o cabeçalho.
  const isJpeg = bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
  const isPng = bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47;
  if ((type === 'image/jpeg' && !isJpeg) || (type === 'image/png' && !isPng)) throw new HTTPException(415, { message: 'unsupported_image' });

  const at = new Date().toISOString();
  await c.env.DB.prepare(
    `INSERT INTO user_avatars (user_id, content_type, data, updated_at) VALUES (?, ?, ?, ?)
     ON CONFLICT(user_id) DO UPDATE SET content_type = excluded.content_type, data = excluded.data, updated_at = excluded.updated_at`,
  )
    .bind(c.var.user.id, type, bytes.buffer, at)
    .run();
  return c.json({ avatar_updated_at: at });
});

meRoutes.get('/avatar', async (c) => {
  const row = await c.env.DB.prepare('SELECT content_type, data, updated_at FROM user_avatars WHERE user_id = ?')
    .bind(c.var.user.id)
    .first<{ content_type: string; data: number[] | ArrayBuffer; updated_at: string }>();
  if (!row) throw new HTTPException(404, { message: 'no_avatar' });
  const body = row.data instanceof ArrayBuffer ? new Uint8Array(row.data) : new Uint8Array(row.data);
  return new Response(body, {
    headers: { 'Content-Type': row.content_type, 'Cache-Control': 'private, max-age=0, must-revalidate', 'Last-Modified': new Date(row.updated_at).toUTCString() },
  });
});

meRoutes.delete('/avatar', async (c) => {
  await c.env.DB.prepare('DELETE FROM user_avatars WHERE user_id = ?').bind(c.var.user.id).run();
  return c.body(null, 204);
});

meRoutes.patch('/', async (c) => {
  const body = await c.req.json<{ name?: string; phone?: string }>();
  let phone: string | null = null;
  if (body.phone != null && body.phone !== '') {
    phone = normalizePhone(body.phone);
    if (!phone) throw new HTTPException(400, { message: 'invalid_phone' });
    const other = await c.env.DB.prepare('SELECT id FROM users WHERE phone = ? AND id <> ?').bind(phone, c.var.user.id).first();
    if (other) throw new HTTPException(409, { message: 'phone_in_use' });
  }
  await c.env.DB.prepare('UPDATE users SET name = COALESCE(?, name), phone = COALESCE(?, phone) WHERE id = ?')
    .bind(body.name ?? null, phone, c.var.user.id)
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
