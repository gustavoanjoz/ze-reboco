import { Hono } from 'hono';
import { createMiddleware } from 'hono/factory';
import { HTTPException } from 'hono/http-exception';
import type { AppEnv, Role, SessionUser } from './types';
import { newId, randomToken, sha256Hex } from './util';
import { clearRateLimit, hashPassword, normalizePhone, parseIdentifier, rateLimit, verifyPassword } from './password';
import { type GoogleClaims, verifyGoogleIdToken } from './google';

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

const clientIp = (c: { req: { header: (n: string) => string | undefined } }) =>
  c.req.header('CF-Connecting-IP') ?? 'local';

/** Acha a conta pelo e-mail ou pelo celular (só dígitos). */
async function findUser(db: D1Database, id: { kind: 'email' | 'phone'; value: string }) {
  const column = id.kind === 'email' ? 'email' : 'phone';
  return db
    .prepare(`SELECT id, password_hash FROM users WHERE ${column} = ?`)
    .bind(id.value)
    .first<{ id: string; password_hash: string | null }>();
}

/**
 * Primeiro passo do "Continuar com": diz se a conta existe e se já tem senha.
 * Limite de 10 consultas por minuto por IP, para não virar lista de e-mails.
 */
authRoutes.post('/lookup', async (c) => {
  await rateLimit(c.env.DB, `lookup:ip:${clientIp(c)}`, 10, 60);
  const { identifier } = await c.req.json<{ identifier?: string }>().catch(() => ({ identifier: '' }));
  const id = parseIdentifier(identifier);
  if (!id) throw new HTTPException(400, { message: 'invalid_identifier' });
  const user = await findUser(c.env.DB, id);
  return c.json({ exists: !!user, has_password: !!user?.password_hash, kind: id.kind });
});

/** Login com e-mail ou celular + senha. Erro igual para conta inexistente e senha errada. */
authRoutes.post('/password/login', async (c) => {
  const db = c.env.DB;
  const body = await c.req.json<{ identifier?: string; password?: string }>().catch(() => ({}) as { identifier?: string; password?: string });
  const id = parseIdentifier(body.identifier);
  if (!id) throw new HTTPException(400, { message: 'invalid_identifier' });
  await rateLimit(db, `login:ip:${clientIp(c)}`, 30, 900);
  await rateLimit(db, `login:id:${id.value}`, 8, 900);

  const user = await findUser(db, id);
  const ok = await verifyPassword(String(body.password ?? ''), user?.password_hash ?? null);
  if (!user || !ok) throw new HTTPException(401, { message: 'invalid_credentials' });

  await clearRateLimit(db, `login:id:${id.value}`);
  return c.json(await createSession(db, user.id));
});

/**
 * Define ou troca a senha da conta logada (depois do código de e-mail no cadastro).
 * Também grava nome e celular, se vierem.
 */
authRoutes.post('/password/set', requireAuth, async (c) => {
  const db = c.env.DB;
  const body = await c.req.json<{ password?: string; name?: string; phone?: string }>();
  const password = String(body.password ?? '');
  if (password.length < 6 || password.length > 128) throw new HTTPException(400, { message: 'weak_password' });

  let phone: string | null = null;
  if (body.phone != null && body.phone !== '') {
    phone = normalizePhone(body.phone);
    if (!phone) throw new HTTPException(400, { message: 'invalid_phone' });
    const other = await db.prepare('SELECT id FROM users WHERE phone = ? AND id <> ?').bind(phone, c.var.user.id).first();
    if (other) throw new HTTPException(409, { message: 'phone_in_use' });
  }
  const name = typeof body.name === 'string' && body.name.trim() ? body.name.trim().slice(0, 80) : null;

  const at = new Date().toISOString();
  await db
    .prepare(
      `UPDATE users SET password_hash = ?, password_updated_at = ?,
         name = COALESCE(?, name), phone = COALESCE(?, phone) WHERE id = ?`,
    )
    .bind(await hashPassword(password), at, name, phone, c.var.user.id)
    .run();
  return c.json({ ok: true, password_updated_at: at });
});

/**
 * "Continuar com Google": o app manda o id_token que o SDK do Google devolveu.
 * Entra na conta ligada a esse Google, ou na conta com o mesmo e-mail (o Google garante que é verificado), ou cria uma.
 */
authRoutes.post('/google', async (c) => {
  const clientIds = (c.env.GOOGLE_CLIENT_ID ?? '').split(',').map((s) => s.trim()).filter(Boolean);
  if (!clientIds.length) throw new HTTPException(503, { message: 'google_not_configured' });
  await rateLimit(c.env.DB, `google:ip:${clientIp(c)}`, 30, 900);

  const body = await c.req.json<{ id_token?: string }>().catch(() => ({}) as { id_token?: string });
  const token = typeof body.id_token === 'string' ? body.id_token : '';
  let claims: GoogleClaims | null = null;
  try {
    claims = token ? await verifyGoogleIdToken(token, clientIds) : null;
  } catch {
    // Falha ao buscar as chaves do Google: trata como token não conferido.
    claims = null;
  }
  if (!claims) throw new HTTPException(401, { message: 'invalid_google_token' });

  const db = c.env.DB;
  const byIdentity = await db
    .prepare(`SELECT user_id AS id FROM auth_identities WHERE provider = 'google' AND provider_subject = ?`)
    .bind(claims.sub)
    .first<{ id: string }>();
  let userId = byIdentity?.id;
  if (!userId) {
    await db.batch([
      db
        .prepare('INSERT INTO users (id, name, email) VALUES (?, ?, ?) ON CONFLICT(email) DO NOTHING')
        .bind(newId('u'), claims.name ?? '', claims.email),
      db
        .prepare(
          `INSERT OR IGNORE INTO auth_identities (provider, provider_subject, user_id)
           SELECT 'google', ?, id FROM users WHERE email = ?`,
        )
        .bind(claims.sub, claims.email),
      db
        .prepare(
          `INSERT OR IGNORE INTO auth_identities (provider, provider_subject, user_id)
           SELECT 'email', ?, id FROM users WHERE email = ?`,
        )
        .bind(claims.email, claims.email),
      // Conta antiga sem nome ganha o nome do Google.
      db.prepare(`UPDATE users SET name = ? WHERE email = ? AND (name IS NULL OR name = '')`).bind(claims.name ?? '', claims.email),
    ]);
    userId = (await db.prepare('SELECT id FROM users WHERE email = ?').bind(claims.email).first<{ id: string }>())?.id;
  }
  if (!userId) throw new HTTPException(401, { message: 'invalid_google_token' });
  return c.json(await createSession(db, userId));
});

/** Sign in with Apple: depende do Apple Developer Program (pago). Fica para depois. */
authRoutes.post('/apple', (c) => c.json({ error: 'not_implemented' }, 501));

authRoutes.post('/logout', requireAuth, async (c) => {
  const token = (c.req.header('Authorization') ?? '').slice(7);
  await c.env.DB.prepare('DELETE FROM sessions WHERE token_hash = ?').bind(await sha256Hex(token)).run();
  return c.body(null, 204);
});
