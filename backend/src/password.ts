import { HTTPException } from 'hono/http-exception';

/**
 * Senhas com PBKDF2-SHA256 do WebCrypto. 30 mil iterações cabem nos 10 ms de CPU do plano
 * gratuito (medido ~4 ms); o número fica gravado no hash para subir depois sem quebrar contas.
 */
const ITERATIONS = 30_000;
const DUMMY_SALT = 'AAAAAAAAAAAAAAAAAAAAAA==';
const b64 = (b: ArrayBuffer | Uint8Array) => btoa(String.fromCharCode(...new Uint8Array(b)));
const unb64 = (s: string) => Uint8Array.from(atob(s), (ch) => ch.charCodeAt(0));

async function derive(password: string, salt: Uint8Array, iterations: number) {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(password), 'PBKDF2', false, ['deriveBits']);
  return crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations }, key, 256);
}

export async function hashPassword(password: string): Promise<string> {
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const hash = await derive(password, salt, ITERATIONS);
  return ['pbkdf2-sha256', String(ITERATIONS), b64(salt), b64(hash)].join('$');
}

export async function verifyPassword(password: string, stored: string | null): Promise<boolean> {
  const parts = (stored ?? '').split('$');
  if (!stored || parts.length !== 4 || parts[0] !== 'pbkdf2-sha256') {
    // Sem senha cadastrada: gasta o mesmo tempo, para não revelar se a conta existe.
    await derive(password, unb64(DUMMY_SALT), ITERATIONS);
    return false;
  }
  const got = new Uint8Array(await derive(password, unb64(parts[2]), Number(parts[1])));
  const want = unb64(parts[3]);
  if (got.length !== want.length) return false;
  let diff = 0;
  for (let i = 0; i < got.length; i++) diff |= got[i] ^ want[i];
  return diff === 0;
}

/** E-mail em minúsculas, ou celular só com números (11 dígitos com DDD). Nulo se não for nenhum dos dois. */
export function parseIdentifier(raw: unknown): { kind: 'email' | 'phone'; value: string } | null {
  const s = String(raw ?? '').trim();
  if (s.includes('@')) {
    const email = s.toLowerCase();
    return /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email) ? { kind: 'email', value: email } : null;
  }
  const digits = s.replace(/\D/g, '').replace(/^55(?=\d{11}$)/, '');
  return /^\d{11}$/.test(digits) ? { kind: 'phone', value: digits } : null;
}

export function normalizePhone(raw: unknown): string | null {
  const id = parseIdentifier(raw);
  return id?.kind === 'phone' ? id.value : null;
}

/**
 * Limite de tentativas numa janela fixa, contado no D1 (KV só aceita 1 mil escritas/dia no plano grátis).
 * Lança 429 too_many_requests quando passa de `max` na janela.
 */
export async function rateLimit(db: D1Database, key: string, max: number, windowSeconds: number) {
  const size = windowSeconds * 1000;
  const windowStart = new Date(Math.floor(Date.now() / size) * size).toISOString();
  const row = await db
    .prepare(
      `INSERT INTO auth_attempts (key, window_start, count) VALUES (?, ?, 1)
       ON CONFLICT(key) DO UPDATE SET
         count = CASE WHEN window_start = excluded.window_start THEN count + 1 ELSE 1 END,
         window_start = excluded.window_start
       RETURNING count`,
    )
    .bind(key, windowStart)
    .first<{ count: number }>();
  if ((row?.count ?? 0) > max) throw new HTTPException(429, { message: 'too_many_requests' });
}

/** Zera o contador de uma chave (ex.: depois de um login certo). */
export async function clearRateLimit(db: D1Database, key: string) {
  await db.prepare('UPDATE auth_attempts SET count = 0 WHERE key = ?').bind(key).run();
}
