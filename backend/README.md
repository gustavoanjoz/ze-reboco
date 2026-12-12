# Zé Reboco API (backend)

API do Zé Reboco em Cloudflare Workers, usando só o plano gratuito: Workers + D1 (banco) + R2 (fotos) + Durable Objects com SQLite (status do pedido ao vivo). Ao estourar uma cota gratuita a Cloudflare recusa a operação; não cobra.

## Rodar localmente

Nada aqui precisa de conta Cloudflare: o `wrangler dev` simula D1, R2 e Durable Objects na máquina.

```sh
cd backend
npm install
echo "ENVIRONMENT=development" > .dev.vars   # faz /auth/email/start devolver o código
npm run db:migrate:local
npm run db:seed:local
npm run dev                                  # http://localhost:8787
```

## Contrato da API (`/v1`)

JSON em tudo. Preços em centavos (inteiro). Datas ISO 8601 UTC. Erros: `{ "error": "<codigo>" }` com o status HTTP.
Rotas autenticadas pedem `Authorization: Bearer <token>`.

| Método e rota | Auth | O que faz |
| --- | --- | --- |
| `POST /v1/auth/email/start` `{email}` | não | Gera código de 6 dígitos (envio de e-mail ainda não ligado) |
| `POST /v1/auth/email/verify` `{email, code}` | não | Devolve `{token, expires_at}` (30 dias) |
| `POST /v1/auth/apple` | não | 501 até haver Apple Developer Program |
| `POST /v1/auth/logout` | sim | Encerra a sessão |
| `GET /v1/me` · `PATCH /v1/me` `{name?, phone?}` | sim | Perfil |
| `GET/POST /v1/me/addresses` · `DELETE /v1/me/addresses/:id` | sim | Endereços (com `lat`, `lng`) |
| `GET /v1/categories` | não | Categorias (`icon` = SF Symbol) |
| `GET /v1/stores?lat=&lng=` | não | Lojas que entregam no ponto, com `distance_km` |
| `GET /v1/stores/:id` | não | Detalhe da loja |
| `GET /v1/stores/:id/products?category=&q=&offset=` | não | Produtos, 30 por página, `next_offset` |
| `POST /v1/orders` `{store_id, address_id, payment_method, items:[{product_id, qty}], change_for_cents?, notes?}` | sim | Cria pedido; valida loja aberta, raio, estoque e pedido mínimo |
| `GET /v1/orders` · `GET /v1/orders/:id` | sim | Lista e detalhe (com itens e eventos) |
| `POST /v1/orders/:id/cancel` | sim | Cliente cancela enquanto `placed` |
| `GET /v1/orders/:id/live` (WebSocket) | sim | Recebe `{order_id, status, at}` a cada mudança |
| `PATCH /v1/merchant/store` | lojista | Abre/fecha loja, taxas |
| `GET /v1/merchant/orders?status=` | lojista | Pedidos da loja |
| `POST /v1/merchant/orders/:id/status` `{status}` | lojista | Avança o status |
| `GET/POST /v1/merchant/products` · `PATCH/DELETE /v1/merchant/products/:id` | lojista | Catálogo |
| `PUT /v1/merchant/products/:id/image` (corpo = imagem, até 1 MB) | lojista | Foto no R2 |
| `GET /img/<image_key>` | não | Serve a foto com cache longo |

Status do pedido: `placed` → `accepted` → `preparing` → `out_for_delivery` → `delivered`; saídas `canceled` e `rejected` (devolvem o estoque).
`payment_method`: `pix_on_delivery`, `cash`, `card_on_delivery` (pagamento fora do app no piloto).

## Publicar

Exige uma conta Cloudflare gratuita. No computador (Windows, macOS ou Linux), com Node instalado:

```sh
cd backend
npm install
npx wrangler login                        # abre o navegador para autorizar
npx wrangler d1 create ze-reboco          # copie o database_id para wrangler.toml
npx wrangler d1 migrations apply ze-reboco --remote
npx wrangler d1 execute ze-reboco --remote --file=./seed.sql   # loja de exemplo no centro de SP
npm run deploy                            # https://ze-reboco-api.<conta>.workers.dev
```

Fotos (R2) estão desligadas por padrão: o R2 exige ativar uma assinatura no painel. Veja o comentário em `wrangler.toml`.

Para testes sem envio de e-mail, `npx wrangler secret put ENVIRONMENT` com o valor `development` faz `/auth/email/start` devolver o código. **Atenção:** assim qualquer pessoa entra com qualquer e-mail. Use só enquanto não houver dados reais, e remova com `npx wrangler secret delete ENVIRONMENT`.
