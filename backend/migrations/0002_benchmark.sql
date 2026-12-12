-- Zé Reboco: campos do benchmark (prazo, confiança, porte, busca).

-- Produto: marca/código/EAN separados do nome, peso e medidas para o porte, atributos técnicos.
ALTER TABLE products ADD COLUMN sku TEXT;          -- código interno da loja
ALTER TABLE products ADD COLUMN ean TEXT;          -- código de barras
ALTER TABLE products ADD COLUMN weight_g INTEGER;  -- peso por unidade vendida
ALTER TABLE products ADD COLUMN length_cm REAL;    -- maior medida da embalagem
ALTER TABLE products ADD COLUMN width_cm REAL;
ALTER TABLE products ADD COLUMN height_cm REAL;
ALTER TABLE products ADD COLUMN attributes TEXT NOT NULL DEFAULT '{}'; -- JSON: {"bitola_mm":25,"voltagem":"127V","rosca":"1/2","cor":"branco"}
CREATE INDEX products_ean ON products(ean);

-- Loja: tempo de separação e limites/taxa por veículo.
ALTER TABLE stores ADD COLUMN prep_minutes INTEGER NOT NULL DEFAULT 15;
ALTER TABLE stores ADD COLUMN moto_max_weight_g INTEGER NOT NULL DEFAULT 20000;
ALTER TABLE stores ADD COLUMN moto_max_length_cm REAL NOT NULL DEFAULT 60;
ALTER TABLE stores ADD COLUMN car_delivery_fee_cents INTEGER; -- NULL = loja não entrega de carro
ALTER TABLE stores ADD COLUMN free_delivery_over_cents INTEGER; -- NULL = sem frete grátis

-- Endereço: quem recebe, referência e tipo de local.
ALTER TABLE addresses ADD COLUMN recipient_name TEXT;
ALTER TABLE addresses ADD COLUMN recipient_phone TEXT;
ALTER TABLE addresses ADD COLUMN reference TEXT;
ALTER TABLE addresses ADD COLUMN place_type TEXT NOT NULL DEFAULT 'casa'
  CHECK (place_type IN ('casa', 'obra', 'loja', 'outro'));

-- Pedido: prazo prometido, veículo, regra de substituição, entrega efetiva.
ALTER TABLE orders ADD COLUMN promised_at TEXT;
ALTER TABLE orders ADD COLUMN delivered_at TEXT;
ALTER TABLE orders ADD COLUMN vehicle TEXT NOT NULL DEFAULT 'moto' CHECK (vehicle IN ('moto', 'carro'));
ALTER TABLE orders ADD COLUMN substitution_policy TEXT NOT NULL DEFAULT 'call'
  CHECK (substitution_policy IN ('similar', 'call', 'remove'));
ALTER TABLE orders ADD COLUMN total_weight_g INTEGER;

-- Avaliação de 1 toque (uma por pedido).
CREATE TABLE order_reviews (
  order_id    TEXT PRIMARY KEY REFERENCES orders(id) ON DELETE CASCADE,
  rating      INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment     TEXT,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- "Reportar problema".
CREATE TABLE order_issues (
  id           TEXT PRIMARY KEY,
  order_id     TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  reporter_id  TEXT NOT NULL REFERENCES users(id),
  kind         TEXT NOT NULL CHECK (kind IN ('missing_item', 'wrong_item', 'damaged', 'late', 'other')),
  product_id   TEXT REFERENCES products(id),
  description  TEXT NOT NULL DEFAULT '',
  photo_key    TEXT, -- foto no R2, quando o R2 estiver ligado
  status       TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved')),
  resolution   TEXT,
  created_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
CREATE INDEX order_issues_order ON order_issues(order_id);

-- Métricas: entregas e recompra.
CREATE INDEX orders_delivered ON orders(store_id, delivered_at);

-- Busca: FTS5 sobre nome, marca, descrição e atributos, sem acento.
CREATE VIRTUAL TABLE products_fts USING fts5(
  name, brand, description, attrs,
  content = '',
  tokenize = 'unicode61 remove_diacritics 2'
);

CREATE TRIGGER products_fts_ai AFTER INSERT ON products BEGIN
  INSERT INTO products_fts (rowid, name, brand, description, attrs)
  VALUES (new.rowid, new.name, coalesce(new.brand, ''), new.description, new.attributes);
END;
CREATE TRIGGER products_fts_ad AFTER DELETE ON products BEGIN
  INSERT INTO products_fts (products_fts, rowid, name, brand, description, attrs)
  VALUES ('delete', old.rowid, old.name, coalesce(old.brand, ''), old.description, old.attributes);
END;
CREATE TRIGGER products_fts_au AFTER UPDATE OF name, brand, description, attributes ON products BEGIN
  INSERT INTO products_fts (products_fts, rowid, name, brand, description, attrs)
  VALUES ('delete', old.rowid, old.name, coalesce(old.brand, ''), old.description, old.attributes);
  INSERT INTO products_fts (rowid, name, brand, description, attrs)
  VALUES (new.rowid, new.name, coalesce(new.brand, ''), new.description, new.attributes);
END;

INSERT INTO products_fts (rowid, name, brand, description, attrs)
  SELECT rowid, name, coalesce(brand, ''), description, attributes FROM products;

-- Sinônimos do balcão: o termo buscado também procura os sinônimos.
CREATE TABLE search_synonyms (
  term     TEXT NOT NULL,  -- minúsculo, sem acento
  synonym  TEXT NOT NULL,
  PRIMARY KEY (term, synonym)
);

INSERT INTO search_synonyms (term, synonym) VALUES
  ('teflon', 'veda'), ('veda', 'teflon'),
  ('cabo', 'fio'), ('fio', 'cabo'),
  ('cimento cola', 'argamassa'), ('argamassa', 'cimento cola'),
  ('cano', 'tubo'), ('tubo', 'cano'),
  ('cotovelo', 'joelho'), ('joelho', 'cotovelo'),
  ('chumbador', 'bucha'), ('bucha', 'chumbador'),
  ('fita isolante', 'isolante'),
  ('disjuntor', 'breaker'),
  ('lixa', 'abrasivo'),
  ('massa corrida', 'massa'),
  ('rejunte', 'rejuntamento');
