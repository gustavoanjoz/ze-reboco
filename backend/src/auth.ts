import { Hono } from 'hono';
import { createMiddleware } from 'hono/factory';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv, Role, SessionUser } from './types';
import { newId, randomToken, sha256Hex } from './util';

const SESSION_DAYS = 30;
const CODE_MINUTES = 10;
const MAX_ATTEMPTS = 5;

/** Exige um token Bearer válido e coloca o usuário em c.var.user. */
export const requireAuth = createMiddleware<AppEnv>(async (c, next) => {
  const header = c.req.header('Authorization') ?? '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (!token) throw new HTTPException(401, { message: 'missing_token' });

  const user = await c.env.DB.prepare(
    `SELECT u.id, u.name, u.email, u.role FROM sessions s
     JOIN users u ON u.id = s.user_id
     WHERE s.token_hash = ? AND s.expires_at > ?`,
  )
    .bind(await sha256Hex(token), new Date().toISOString())
    .first<SessionUser>();
  if (!user) throw new HTTPException(401, { message: 'invalid_token' });

  c.set('user', user);
  await next();
});

export const requireRole = (...roles: Role[]) =>
  createMiddleware<AppEnv>(async (c, next) => {
    if (!roles.includes(c.var.user.role)) throw new HTTPException(403, { message: 'forbidden' });
    await next();
  });

async function createSession(db: D1Database, userId: string) {
  const token = randomToken();
  const expires = new Date(Date.now() + SESSION_DAYS * 864e5).toISOString();
  await db
    .prepare('INSERT INTO sessions (token_hash, user_id, expires_at) VALUES (?, ?, ?)')
    .bind(await sha256Hex(token), userId, expires)
    .run();
  return { token, expires_at: expires };
}

export const authRoutes = new Hono<AppEnv>();

/**
 * Login por código de e-mail. O envio do e-mail ainda não está ligado:
 * escolher um provedor com plano gratuito (suposição: Resend) antes de publicar.
 */
authRoutes.post('/email/start', async (c) => {
  const { email } = await c.req.json<{ email?: string }>();
  const normalized = (email ?? '').trim().toLowerCase();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(normalized)) throw new HTTPException(400, { message: 'invalid_email' });

  const code = String(crypto.getRandomValues(new Uint32Array(1))[0] % 1_000_000).padStart(6, '0');
  const expires = new Date(Date.now() + CODE_MINUTES * 6e4).toISOString();
  await c.env.DB.prepare(
    `INSERT INTO email_codes (email, code_hash, attempts, expires_at) VALUES (?, ?, 0, ?)
     ON CONFLICT(email) DO UPDATE SET code_hash = excluded.code_hash, attempts = 0, expires_at = excluded.expires_at`,
  )
    .bind(normalized, await sha256Hex(`${normalized}:${code}`), expires)
    .run();

  // TODO: enviar `code` por e-mail. Em desenvolvimento ele volta na resposta.
  const dev = c.env.ENVIRONMENT === 'development';
  return c.json({ sent: true, ...(dev ? { dev_code: code } : {}) });
});

authRoutes.post('/email/verify', async (c) => {
  const { email, code } = await c.req.json<{ email?: string; code?: string }>();
  const normalized = (email ?? '').trim().toLowerCase();
  const db = c.env.DB;

  const row = await db
    .prepare('SELECT code_hash, attempts, expires_at FROM email_codes WHERE email = ?')
    .bind(normalized)
    .first<{ code_hash: string; attempts: number; expires_at: string }>();
  if (!row || row.expires_at < new Date().toISOString() || row.attempts >= MAX_ATTEMPTS) {
    throw new HTTPException(400, { message: 'code_expired' });
  }
  if ((await sha256Hex(`${normalized}:${code ?? ''}`)) !== row.code_hash) {
    await db.prepare('UPDATE email_codes SET attempts = attempts + 1 WHERE email = ?').bind(normalized).run();
    throw new HTTPException(400, { message: 'code_invalid' });
  }
  await db.prepare('DELETE FROM email_codes WHERE email = ?').bind(normalized).run();

  let user = await db
    .prepare(
      `SELECT u.id FROM auth_identities a JOIN users u ON u.id = a.user_id
       WHERE a.provider = 'email' AND a.provider_subject = ?`,
    )
    .bind(normalized)
    .first<{ id: string }>();
  if (!user) {
    const id = newId('u');
    await db.batch([
      db.prepare('INSERT INTO users (id, email) VALUES (?, ?) ON CONFLICT(email) DO NOTHING').bind(id, normalized),
      db
        .prepare(
          `INSERT INTO auth_identities (provider, provider_subject, user_id)
           SELECT 'email', ?, id FROM users WHERE email = ?`,
        )
        .bind(normalized, normalized),
    ]);
    user = await db.prepare('SELECT id FROM users WHERE email = ?').bind(normalized).first<{ id: string }>();
  }
  return c.json(await createSession(db, user!.id));
});

/** Sign in with Apple: depende do Apple Developer Program (pago). Fica para depois. */
authRoutes.post('/apple', (c) => c.json({ error: 'not_implemented' }, 501));

authRoutes.post('/logout', requireAuth, async (c) => {
  const token = (c.req.header('Authorization') ?? '').slice(7);
  await c.env.DB.prepare('DELETE FROM sessions WHERE token_hash = ?').bind(await sha256Hex(token)).run();
  return c.body(null, 204);
});
