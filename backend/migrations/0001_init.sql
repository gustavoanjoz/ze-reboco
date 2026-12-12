-- Zé Reboco: esquema inicial (D1 / SQLite)
-- Preços em centavos (INTEGER). Datas em texto ISO 8601 UTC.

CREATE TABLE users (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL DEFAULT '',
  email       TEXT UNIQUE,
  phone       TEXT,
  role        TEXT NOT NULL DEFAULT 'customer'
              CHECK (role IN ('customer', 'merchant', 'courier', 'admin')),
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE TABLE auth_identities (
  provider          TEXT NOT NULL CHECK (provider IN ('apple', 'email')),
  provider_subject  TEXT NOT NULL,
  user_id           TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (provider, provider_subject)
);

-- Códigos de login por e-mail (6 dígitos, guardados como hash).
CREATE TABLE email_codes (
  email       TEXT PRIMARY KEY,
  code_hash   TEXT NOT NULL,
  attempts    INTEGER NOT NULL DEFAULT 0,
  expires_at  TEXT NOT NULL
);

CREATE TABLE sessions (
  token_hash  TEXT PRIMARY KEY,
  user_id     TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  expires_at  TEXT NOT NULL
);
CREATE INDEX sessions_user ON sessions(user_id);

CREATE TABLE addresses (
  id          TEXT PRIMARY KEY,
  user_id     TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  label       TEXT NOT NULL DEFAULT 'Casa',
  street      TEXT NOT NULL,
  number      TEXT NOT NULL,
  complement  TEXT,
  district    TEXT NOT NULL,
  city        TEXT NOT NULL,
  state       TEXT NOT NULL,
  cep         TEXT NOT NULL,
  lat         REAL NOT NULL,
  lng         REAL NOT NULL,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
CREATE INDEX addresses_user ON addresses(user_id);

CREATE TABLE stores (
  id                  TEXT PRIMARY KEY,
  owner_id            TEXT NOT NULL REFERENCES users(id),
  name                TEXT NOT NULL,
  cnpj                TEXT,
  phone               TEXT,
  street              TEXT NOT NULL,
  number              TEXT NOT NULL,
  district            TEXT NOT NULL,
  city                TEXT NOT NULL,
  state               TEXT NOT NULL,
  cep                 TEXT NOT NULL,
  lat                 REAL NOT NULL,
  lng                 REAL NOT NULL,
  delivery_radius_km  REAL NOT NULL DEFAULT 5,
  min_order_cents     INTEGER NOT NULL DEFAULT 0,
  delivery_fee_cents  INTEGER NOT NULL DEFAULT 0,
  eta_minutes         INTEGER NOT NULL DEFAULT 40,
  logo_key            TEXT,
  is_open             INTEGER NOT NULL DEFAULT 0,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
CREATE INDEX stores_geo ON stores(lat, lng);
CREATE INDEX stores_owner ON stores(owner_id);

CREATE TABLE store_hours (
  store_id  TEXT NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  weekday   INTEGER NOT NULL CHECK (weekday BETWEEN 0 AND 6), -- 0 = domingo
  opens_at  TEXT NOT NULL,  -- 'HH:MM' horário local
  closes_at TEXT NOT NULL,
  PRIMARY KEY (store_id, weekday)
);

CREATE TABLE categories (
  id    TEXT PRIMARY KEY,
  name  TEXT NOT NULL,
  icon  TEXT NOT NULL, -- nome de SF Symbol usado no app iOS
  sort  INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE products (
  id           TEXT PRIMARY KEY,
  store_id     TEXT NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  category_id  TEXT NOT NULL REFERENCES categories(id),
  name         TEXT NOT NULL,
  description  TEXT NOT NULL DEFAULT '',
  brand        TEXT,
  unit         TEXT NOT NULL DEFAULT 'un' CHECK (unit IN ('un', 'kg', 'm', 'm2', 'l', 'saco', 'cx', 'pct')),
  price_cents  INTEGER NOT NULL CHECK (price_cents >= 0),
  stock_qty    INTEGER NOT NULL DEFAULT 0,
  image_key    TEXT,
  is_active    INTEGER NOT NULL DEFAULT 1,
  updated_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
CREATE INDEX products_store_cat ON products(store_id, category_id, is_active);

CREATE TABLE orders (
  id                  TEXT PRIMARY KEY,
  customer_id         TEXT NOT NULL REFERENCES users(id),
  store_id            TEXT NOT NULL REFERENCES stores(id),
  courier_id          TEXT REFERENCES users(id),
  status              TEXT NOT NULL DEFAULT 'placed'
                      CHECK (status IN ('placed', 'accepted', 'preparing', 'out_for_delivery',
                                        'delivered', 'canceled', 'rejected')),
  -- Endereço congelado no momento do pedido
  delivery_address    TEXT NOT NULL, -- JSON
  delivery_lat        REAL NOT NULL,
  delivery_lng        REAL NOT NULL,
  subtotal_cents      INTEGER NOT NULL,
  delivery_fee_cents  INTEGER NOT NULL,
  total_cents         INTEGER NOT NULL,
  payment_method      TEXT NOT NULL CHECK (payment_method IN ('pix_on_delivery', 'cash', 'card_on_delivery')),
  change_for_cents    INTEGER, -- troco para, quando dinheiro
  notes               TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
CREATE INDEX orders_customer ON orders(customer_id, created_at DESC);
CREATE INDEX orders_store_status ON orders(store_id, status, created_at DESC);

CREATE TABLE order_items (
  order_id          TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id        TEXT NOT NULL REFERENCES products(id),
  name_snapshot     TEXT NOT NULL,
  unit              TEXT NOT NULL,
  unit_price_cents  INTEGER NOT NULL,
  qty               INTEGER NOT NULL CHECK (qty > 0),
  PRIMARY KEY (order_id, product_id)
);

CREATE TABLE order_events (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id    TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  status      TEXT NOT NULL,
  actor_id    TEXT REFERENCES users(id),
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
CREATE INDEX order_events_order ON order_events(order_id);
