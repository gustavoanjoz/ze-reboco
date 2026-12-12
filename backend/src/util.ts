export const newId = (prefix: string) => `${prefix}_${crypto.randomUUID().replace(/-/g, '')}`;

export const nowIso = () => new Date().toISOString();

export async function sha256Hex(input: string): Promise<string> {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(input));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export function randomToken(bytes = 32): string {
  const arr = crypto.getRandomValues(new Uint8Array(bytes));
  return btoa(String.fromCharCode(...arr)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

/** Distância em km entre dois pontos (fórmula de haversine). */
export function distanceKm(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const R = 6371;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

/** Velocidade média urbana usada no prazo (km/h). Suposição a calibrar com entregas reais. */
const SPEED_KMH = { moto: 25, carro: 18 } as const;
export type Vehicle = keyof typeof SPEED_KMH;

/** Minutos até a entrega: separação + trajeto + 5 de folga, arredondado para cima de 5 em 5. */
export function etaMinutes(prepMinutes: number, km: number, vehicle: Vehicle): number {
  const travel = (km / SPEED_KMH[vehicle]) * 60;
  return Math.ceil((prepMinutes + travel + 5) / 5) * 5;
}

export function parseJson<T>(text: unknown, fallback: T): T {
  if (typeof text !== 'string') return fallback;
  try {
    return JSON.parse(text) as T;
  } catch {
    return fallback;
  }
}
