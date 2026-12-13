# Zé Reboco API (backend)

API do Zé Reboco em Cloudflare Workers, usando só o plano gratuito: Workers + D1 (banco) + R2 (fotos) + Durable Objects com SQLite (status do pedido ao vivo). Ao estourar uma cota gratuita a Cloudflare recusa a operação; não cobra.

## Rodar localmente

Nada aqui precisa de conta Cloudflare: o `wrangler dev` simula D1, R2 e Durable Objects na máquina.

```sh
cd backend
npm install
echo "ENVIRONMENT=development" > .dev.vars   # faz /auth/email/start devolver o código
npm run db:migrate:local
npm run db:seed:local                      # seeds/0001 a 0005
npm run dev                                  # http://localhost:8787
```

## Contrato da API (`/v1`)

JSON em tudo. Preços em centavos (inteiro). Datas ISO 8601 UTC. Erros: `{ "error": "<codigo>" }` com o status HTTP.
Rotas autenticadas pedem `Authorization: Bearer <token>`.

| Método e rota | Auth | O que faz |
| --- | --- | --- |
| `POST /v1/auth/email/start` `{email}` | não | Gera código de 6 dígitos (envio de e-mail ainda não ligado) |
| `POST /v1/auth/email/verify` `{email, code}` | não | Devolve `{token, expires_at}` (30 dias) |
| `POST /v1/auth/lookup` `{identifier}` | não | E-mail ou celular (11 dígitos, aceita máscara e +55). Devolve `{exists, has_password, kind}`. 10 por minuto por IP (429 `too_many_requests`); 400 `invalid_identifier` |
| `POST /v1/auth/password/login` `{identifier, password}` | não | Devolve `{token, expires_at}`. 401 `invalid_credentials` para conta inexistente e senha errada. Limite: 8 erros por conta e 30 por IP a cada 15 min (429) |
| `POST /v1/auth/password/set` `{password, name?, phone?}` | sim | Define ou troca a senha (6 a 128 caracteres, PBKDF2 com sal). 400 `weak_password`, 400 `invalid_phone`, 409 `phone_in_use`. Devolve `{ok, password_updated_at}` |
| `POST /v1/auth/google` `{id_token}` | não | Confere o id_token do Google (assinatura pelas chaves do Google, `iss`, `aud` = `GOOGLE_CLIENT_ID`, validade, `email_verified`). Entra na conta ligada ao Google ou com o mesmo e-mail, ou cria uma (nome do Google). Devolve `{token, expires_at}`. 401 `invalid_google_token`; 503 `google_not_configured` enquanto `GOOGLE_CLIENT_ID` estiver vazio em `wrangler.toml`; 30 por IP a cada 15 min |
| `POST /v1/auth/apple` | não | 501 até haver Apple Developer Program |
| `POST /v1/auth/logout` | sim | Encerra a sessão |
| `GET /v1/me` · `PATCH /v1/me` `{name?, phone?}` | sim | Perfil; `GET` traz `phone`, `has_password`, `has_avatar` e `avatar_updated_at`. Celular é gravado só com dígitos e é único (400 `invalid_phone`, 409 `phone_in_use`) |
| `PUT /v1/me/avatar` (corpo = JPEG ou PNG, até 200 KB) · `GET` · `DELETE` | sim | Foto de perfil, guardada no D1. `PUT` responde `{avatar_updated_at}`; `GET` devolve a imagem ou 404 |
| `GET/POST /v1/me/addresses` · `DELETE /v1/me/addresses/:id` | sim | Endereços (com `lat`, `lng`) |
| `GET /v1/categories` | não | Categorias (`icon` = SF Symbol) |
| `GET /v1/stores?lat=&lng=` | não | Lojas que entregam no ponto, com `distance_km`, `delivers_here` e `eta_minutes` (moto, calculado) |
| `GET /v1/stores?lat=&lng=&scope=all&offset=&limit=` | não | Todas as lojas por distância, 20 por página (máx. 50), `next_offset`; cada uma com `delivers_here`, `eta_minutes`, `delivery_fee_cents`, `logo_key`, `brand_color`, `district` |
| `GET /v1/stores/:id` | não | Detalhe da loja |
| `GET /v1/stores/:id/products?category=&q=&offset=` | não | Produtos, 30 por página, `next_offset`; foto em `image_url` (URL completa) ou `image_key` (R2, via `/img/`). `q` usa busca FTS5 sem acento, por prefixo e com sinônimos do balcão (teflon = veda, cabo = fio...) |
| `POST /v1/orders/quote` `{store_id, address_id, items}` | sim | Cotação do checkout: taxa, `vehicle` (moto/carro), frete grátis, `missing_for_free_delivery_cents`, `eta_minutes`, `promised_at` e `problems` |
| `POST /v1/orders` `{store_id, address_id, payment_method, substitution_policy?, items:[{product_id, qty}], change_for_cents?, notes?}` | sim | Cria pedido com o mesmo cálculo da cotação; recusa se `problems` não estiver vazio |
| `GET /v1/orders` · `GET /v1/orders/:id` | sim | Lista e detalhe (com itens e eventos) |
| `POST /v1/orders/:id/cancel` | sim | Cliente cancela enquanto `placed` |
| `POST /v1/orders/:id/review` `{rating 1-5, comment?}` | sim | Avaliação de 1 toque, depois de entregue |
| `POST /v1/orders/:id/issues` `{kind, product_id?, description?}` | sim | Reportar problema (`missing_item`, `wrong_item`, `damaged`, `late`, `other`) |
| `PUT /v1/orders/:id/issues/:issueId/photo` | sim | Foto do problema no R2 (503 `images_disabled` enquanto o R2 estiver desligado) |
| `GET /v1/orders/:id/live` (WebSocket) | sim | Recebe `{order_id, status, at}` a cada mudança |
| `PATCH /v1/merchant/store` | lojista | Abre/fecha loja, taxas, `brand_color`, `prep_minutes`, `car_delivery_fee_cents`, `free_delivery_over_cents`, limites da moto |
| `GET /v1/merchant/orders?status=` | lojista | Pedidos da loja |
| `POST /v1/merchant/orders/:id/status` `{status}` | lojista | Avança o status |
| `GET/POST /v1/merchant/products` · `PATCH/DELETE /v1/merchant/products/:id` | lojista | Catálogo, com `sku`, `ean`, `image_url` (https), `weight_g`, medidas em cm e `attributes` (JSON) |
| `GET /v1/merchant/issues?status=open` · `POST /v1/merchant/issues/:id/resolve` | lojista | Problemas reportados |
| `GET /v1/merchant/metrics?days=30` | lojista | % no prazo, nota média, % com problema, recompra em 30 dias |
| `PUT /v1/merchant/products/:id/image` (corpo = imagem, até 1 MB) | lojista | Foto no R2 |
| `GET /img/<image_key>` | não | Serve a foto com cache longo |

Status do pedido: `placed` → `accepted` → `preparing` → `out_for_delivery` → `delivered`; saídas `canceled` e `rejected` (devolvem o estoque).
`payment_method`: `pix_on_delivery`, `cash`, `card_on_delivery` (pagamento fora do app no piloto).
`substitution_policy`: `similar` (troca por similar), `call` (avisar antes, padrão), `remove` (tirar o item).

Prazo e veículo são decididos no servidor: moto se o peso total cabe em `moto_max_weight_g` e a maior medida em `moto_max_length_cm`, senão carro (se a loja tiver `car_delivery_fee_cents`). `eta_minutes` = separação da loja + trajeto (moto 25 km/h, carro 18 km/h, suposição a calibrar) + 5 de folga, arredondado de 5 em 5. Produto sem peso cadastrado conta como 0 kg.
Endereços aceitam `recipient_name`, `recipient_phone`, `reference` e `place_type` (`casa`, `obra`, `loja`, `outro`); o pedido guarda uma cópia.

## Publicar

Exige uma conta Cloudflare gratuita. No computador (Windows, macOS ou Linux), com Node instalado:

```sh
cd backend
npm install
npx wrangler login                        # abre o navegador para autorizar
npx wrangler d1 create ze-reboco          # copie o database_id para wrangler.toml
npx wrangler d1 migrations apply ze-reboco --remote
npx wrangler d1 execute ze-reboco --remote --file=./seeds/0001_exemplo.sql   # loja de exemplo no centro de SP
npx wrangler d1 execute ze-reboco --remote --file=./seeds/0002_exemplo.sql
npx wrangler d1 execute ze-reboco --remote --file=./seeds/0003_jardim.sql
npx wrangler d1 execute ze-reboco --remote --file=./seeds/0004_lojas_teste.sql   # 15 lojas de teste
npx wrangler d1 execute ze-reboco --remote --file=./seeds/0005_catalogo_okinalar.sql   # 9 categorias e 48 produtos do app
npx wrangler d1 execute ze-reboco --remote --file=./seeds/0006_conta_admin_teste.sql   # conta de teste admin@example.com / 123456
npm run deploy                            # https://ze-reboco-api.<conta>.workers.dev
```

Fotos (R2) estão desligadas por padrão: o R2 exige ativar uma assinatura no painel. Veja o comentário em `wrangler.toml`.

Para testes sem envio de e-mail, `npx wrangler secret put ENVIRONMENT` com o valor `development` faz `/auth/email/start` devolver o código. **Atenção:** assim qualquer pessoa entra com qualquer e-mail. Use só enquanto não houver dados reais, e remova com `npx wrangler secret delete ENVIRONMENT`.

Conta de teste com senha: `admin@example.com` / `123456` (papel cliente, `seeds/0006`). A senha é pública: apague a conta antes de abrir para clientes (`DELETE FROM users WHERE id = 'u_admin_teste'` e as linhas ligadas a ela).
