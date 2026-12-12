import { DurableObject } from 'cloudflare:workers';
import type { Env } from './types';

/**
 * Um objeto por pedido. Guarda as conexões WebSocket de quem acompanha o pedido
 * e repassa cada mudança de status. Usa a API de hibernação: conexões paradas
 * não consomem duração, o que mantém o uso dentro da cota gratuita.
 */
export class OrderLive extends DurableObject<Env> {
  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);

    if (url.pathname === '/connect') {
      const pair = new WebSocketPair();
      this.ctx.acceptWebSocket(pair[1]);
      const last = await this.ctx.storage.get<string>('last');
      if (last) pair[1].send(last);
      return new Response(null, { status: 101, webSocket: pair[0] });
    }

    if (url.pathname === '/notify' && request.method === 'POST') {
      const msg = await request.text();
      await this.ctx.storage.put('last', msg);
      for (const ws of this.ctx.getWebSockets()) {
        try {
          ws.send(msg);
        } catch {
          // conexão já fechada
        }
      }
      const { status } = JSON.parse(msg) as { status: string };
      if (['delivered', 'canceled', 'rejected'].includes(status)) {
        // Pedido encerrado: apaga o estado depois de 1 hora.
        await this.ctx.storage.setAlarm(Date.now() + 3600_000);
      }
      return new Response(null, { status: 204 });
    }

    return new Response('not found', { status: 404 });
  }

  async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer) {
    if (message === 'ping') ws.send('pong');
  }

  async webSocketClose(ws: WebSocket, code: number) {
    ws.close(code, 'closed');
  }

  async alarm() {
    for (const ws of this.ctx.getWebSockets()) ws.close(1000, 'order_finished');
    await this.ctx.storage.deleteAll();
  }
}
