import { HTTPException } from 'hono/http-exception';
import { distanceKm, etaMinutes, type Vehicle } from './util';

export interface QuoteInput {
  store_id: string;
  address_id: string;
  items: Array<{ product_id: string; qty: number }>;
}

export interface QuoteProduct {
  id: string;
  name: string;
  unit: string;
  price_cents: number;
  stock_qty: number;
  weight_g: number | null;
  length_cm: number | null;
}

/**
 * Calcula tudo o que o servidor decide sobre um carrinho: subtotal, veículo (moto ou carro
 * pelo peso e pela maior medida), taxa, frete grátis e o prazo prometido. Usado pela cotação
 * do checkout e pela criação do pedido, para os dois darem sempre o mesmo resultado.
 */
export async function quoteCart(db: D1Database, userId: string, input: QuoteInput) {
  if (!input.items?.length || input.items.length > 50) throw new HTTPException(400, { message: 'invalid_items' });
  const qtyById = new Map<string, number>();
  for (const it of input.items) {
    if (!Number.isInteger(it.qty) || it.qty < 1 || it.qty > 999) throw new HTTPException(400, { message: 'invalid_qty' });
    qtyById.set(it.product_id, (qtyById.get(it.product_id) ?? 0) + it.qty);
  }

  const [store, address] = await Promise.all([
    db.prepare('SELECT * FROM stores WHERE id = ?').bind(input.store_id).first<Record<string, any>>(),
    db.prepare('SELECT * FROM addresses WHERE id = ? AND user_id = ?').bind(input.address_id, userId).first<Record<string, any>>(),
  ]);
  if (!store) throw new HTTPException(404, { message: 'store_not_found' });
  if (!address) throw new HTTPException(404, { message: 'address_not_found' });
  const km = distanceKm(store.lat, store.lng, address.lat, address.lng);
  if (km > store.delivery_radius_km) throw new HTTPException(409, { message: 'out_of_delivery_area' });

  const ids = [...qtyById.keys()];
  const { results: products } = await db
    .prepare(
      `SELECT id, name, unit, price_cents, stock_qty, weight_g, length_cm FROM products
       WHERE store_id = ? AND is_active = 1 AND id IN (${ids.map(() => '?').join(',')})`,
    )
    .bind(store.id, ...ids)
    .all<QuoteProduct>();
  if (products.length !== ids.length) throw new HTTPException(409, { message: 'product_unavailable' });
  const outOfStock = products.filter((p) => p.stock_qty < qtyById.get(p.id)!).map((p) => p.id);

  const subtotal = products.reduce((sum, p) => sum + p.price_cents * qtyById.get(p.id)!, 0);
  const totalWeight = products.reduce((sum, p) => sum + (p.weight_g ?? 0) * qtyById.get(p.id)!, 0);
  const maxLength = Math.max(0, ...products.map((p) => p.length_cm ?? 0));
  // Produto sem peso ou medida cadastrados conta como 0: suposição do piloto.
  const fitsMoto = totalWeight <= store.moto_max_weight_g && maxLength <= store.moto_max_length_cm;
  const vehicle: Vehicle = fitsMoto ? 'moto' : 'carro';
  const deliverable = fitsMoto || store.car_delivery_fee_cents !== null;

  const baseFee = vehicle === 'moto' ? store.delivery_fee_cents : (store.car_delivery_fee_cents ?? 0);
  const freeOver: number | null = store.free_delivery_over_cents;
  const freeDelivery = freeOver !== null && subtotal >= freeOver;
  const fee = freeDelivery ? 0 : baseFee;
  const minutes = etaMinutes(store.prep_minutes, km, vehicle);
  const promisedAt = new Date(Date.now() + minutes * 6e4).toISOString();

  const problems: string[] = [];
  if (!store.is_open) problems.push('store_closed');
  if (!deliverable) problems.push('too_big_for_delivery');
  if (outOfStock.length) problems.push('out_of_stock');
  if (subtotal < store.min_order_cents) problems.push('below_min_order');

  return {
    store,
    address,
    products,
    qtyById,
    quote: {
      subtotal_cents: subtotal,
      delivery_fee_cents: fee,
      total_cents: subtotal + fee,
      vehicle,
      total_weight_g: totalWeight,
      eta_minutes: minutes,
      promised_at: promisedAt,
      distance_km: Number(km.toFixed(2)),
      min_order_cents: store.min_order_cents,
      free_delivery_over_cents: freeOver,
      missing_for_free_delivery_cents: freeOver !== null && !freeDelivery ? freeOver - subtotal : null,
      out_of_stock: outOfStock,
      problems,
    },
  };
}
