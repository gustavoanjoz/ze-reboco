import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { HTTPException } from 'hono/http-exception';
import { authRoutes, requireAuth } from './auth';
import { catalogRoutes } from './routes/catalog';
import { meRoutes } from './routes/me';
import { merchantRoutes } from './routes/merchant';
import { orderRoutes } from './routes/orders';
import type { AppEnv } from './types';

export { OrderLive } from './order-live';

const app = new Hono<AppEnv>();

app.use('*', cors());

app.get('/', (c) => c.json({ name: 'ze-reboco-api', version: '0.1.0' }));

/** Fotos de produto servidas do R2, com cache longo (a chave muda a cada upload). */
app.get('/img/*', async (c) => {
  const key = c.req.path.slice('/img/'.length);
  if (!c.env.IMAGES) return c.notFound();
  const obj = await c.env.IMAGES.get(key);
  if (!obj) return c.notFound();
  return new Response(obj.body, {
    headers: {
      'Content-Type': obj.httpMetadata?.contentType ?? 'application/octet-stream',
      'Cache-Control': 'public, max-age=31536000, immutable',
      ETag: obj.httpEtag,
    },
  });
});

const v1 = new Hono<AppEnv>();
v1.route('/auth', authRoutes);
v1.route('/', catalogRoutes);
v1.use('/me/*', requireAuth);
v1.use('/me', requireAuth);
v1.route('/me', meRoutes);
v1.use('/orders/*', requireAuth);
v1.use('/orders', requireAuth);
v1.route('/orders', orderRoutes);
v1.use('/merchant/*', requireAuth);
v1.route('/merchant', merchantRoutes);
app.route('/v1', v1);

app.onError((err, c) => {
  if (err instanceof HTTPException) return c.json({ error: err.message }, err.status);
  console.error(err);
  return c.json({ error: 'internal_error' }, 500);
});

app.notFound((c) => c.json({ error: 'not_found' }, 404));

export default app;
