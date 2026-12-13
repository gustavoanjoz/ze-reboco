/**
 * Confere o id_token do "Continuar com Google" sem biblioteca externa:
 * assinatura RS256 pelas chaves públicas do Google (JWKS), emissor, público (aud), validade e e-mail verificado.
 */
const JWKS_URL = 'https://www.googleapis.com/oauth2/v3/certs';
const ISSUERS = ['accounts.google.com', 'https://accounts.google.com'];
const SKEW_SECONDS = 60;

export interface GoogleClaims {
  sub: string;
  email: string;
  name: string | null;
  picture: string | null;
}

interface Jwk extends JsonWebKey {
  kid?: string;
}

type JwksFetcher = () => Promise<{ keys: Jwk[]; maxAgeSeconds: number }>;

let cache: { keys: Jwk[]; until: number } | null = null;

const fetchGoogleJwks: JwksFetcher = async () => {
  const res = await fetch(JWKS_URL);
  if (!res.ok) throw new Error(`jwks_${res.status}`);
  const maxAge = Number(/max-age=(\d+)/.exec(res.headers.get('Cache-Control') ?? '')?.[1] ?? 3600);
  const body = await res.json<{ keys: Jwk[] }>();
  return { keys: body.keys, maxAgeSeconds: maxAge };
};

/** Chaves do Google, guardadas na memória do Worker pelo tempo que o Google indica. */
async function keyFor(kid: string, fetcher: JwksFetcher): Promise<Jwk | undefined> {
  const now = Date.now();
  if (!cache || cache.until < now || !cache.keys.some((k) => k.kid === kid)) {
    const { keys, maxAgeSeconds } = await fetcher();
    cache = { keys, until: now + Math.min(maxAgeSeconds, 86_400) * 1000 };
  }
  return cache.keys.find((k) => k.kid === kid);
}

const b64urlBytes = (s: string) => {
  const b64 = s.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - (s.length % 4)) % 4);
  return Uint8Array.from(atob(b64), (ch) => ch.charCodeAt(0));
};
const b64urlJson = (s: string) => JSON.parse(new TextDecoder().decode(b64urlBytes(s)));

/**
 * Devolve os dados da conta Google, ou null se o token não for válido para um dos `clientIds`.
 * `fetcher` só muda nos testes.
 */
export async function verifyGoogleIdToken(
  idToken: string,
  clientIds: string[],
  fetcher: JwksFetcher = fetchGoogleJwks,
): Promise<GoogleClaims | null> {
  const parts = idToken.split('.');
  if (parts.length !== 3) return null;
  let header: { alg?: string; kid?: string };
  let payload: Record<string, unknown>;
  try {
    header = b64urlJson(parts[0]);
    payload = b64urlJson(parts[1]);
  } catch {
    return null;
  }
  if (header.alg !== 'RS256' || !header.kid) return null;

  const jwk = await keyFor(header.kid, fetcher);
  if (!jwk) return null;
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  const signed = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  if (!(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64urlBytes(parts[2]), signed))) return null;

  const now = Math.floor(Date.now() / 1000);
  if (!ISSUERS.includes(String(payload.iss))) return null;
  if (!clientIds.includes(String(payload.aud))) return null;
  if (typeof payload.exp !== 'number' || payload.exp + SKEW_SECONDS < now) return null;
  if (typeof payload.iat === 'number' && payload.iat - SKEW_SECONDS > now) return null;
  if (payload.email_verified !== true && payload.email_verified !== 'true') return null;
  if (typeof payload.sub !== 'string' || typeof payload.email !== 'string') return null;

  return {
    sub: payload.sub,
    email: payload.email.trim().toLowerCase(),
    name: typeof payload.name === 'string' ? payload.name.slice(0, 80) : null,
    picture: typeof payload.picture === 'string' ? payload.picture : null,
  };
}

/** Só para testes: esquece as chaves guardadas. */
export function resetGoogleKeyCache() {
  cache = null;
}
