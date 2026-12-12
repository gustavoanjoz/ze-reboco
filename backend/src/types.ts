export interface Env {
  DB: D1Database;
  /** Opcional: só existe quando o R2 estiver ativado. */
  IMAGES?: R2Bucket;
  ORDER_LIVE: DurableObjectNamespace;
  /** "development" mostra o código de login na resposta; nunca usar em produção. */
  ENVIRONMENT?: string;
}

export type Role = 'customer' | 'merchant' | 'courier' | 'admin';

export interface SessionUser {
  id: string;
  name: string;
  email: string | null;
  role: Role;
}

export type AppEnv = { Bindings: Env; Variables: { user: SessionUser } };

export const ORDER_STATUSES = [
  'placed',
  'accepted',
  'preparing',
  'out_for_delivery',
  'delivered',
  'canceled',
  'rejected',
] as const;
export type OrderStatus = (typeof ORDER_STATUSES)[number];
