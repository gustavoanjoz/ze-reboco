-- Dados de exemplo para desenvolvimento local (wrangler d1 execute --local).
INSERT INTO categories (id, name, icon, sort) VALUES
  ('hidraulica', 'Hidráulica', 'drop', 1),
  ('eletrica', 'Elétrica', 'bolt', 2),
  ('fixacao', 'Fixação', 'wrench.and.screwdriver', 3),
  ('tintas', 'Tintas', 'paintbrush', 4),
  ('ferramentas', 'Ferramentas', 'hammer', 5),
  ('cimento', 'Cimento e argamassa', 'shippingbox', 6);

INSERT INTO users (id, name, email, role) VALUES
  ('u_lojista', 'Lojista Exemplo', 'lojista@example.com', 'merchant');

INSERT INTO stores (id, owner_id, name, street, number, district, city, state, cep, lat, lng,
                    delivery_radius_km, min_order_cents, delivery_fee_cents, eta_minutes, is_open)
VALUES ('s_exemplo', 'u_lojista', 'Casa do Construtor Exemplo', 'Rua Exemplo', '100', 'Centro',
        'São Paulo', 'SP', '01000-000', -23.5505, -46.6333, 6, 2000, 790, 35, 1);

INSERT INTO products (id, store_id, category_id, name, unit, price_cents, stock_qty) VALUES
  ('p_veda', 's_exemplo', 'hidraulica', 'Fita veda-rosca 18 mm x 25 m', 'un', 690, 120),
  ('p_joelho', 's_exemplo', 'hidraulica', 'Joelho PVC soldável 25 mm', 'un', 190, 300),
  ('p_fio', 's_exemplo', 'eletrica', 'Fio flexível 2,5 mm² (metro)', 'm', 290, 1000),
  ('p_tomada', 's_exemplo', 'eletrica', 'Tomada 2P+T 10 A', 'un', 1490, 80),
  ('p_bucha', 's_exemplo', 'fixacao', 'Bucha 8 mm com parafuso (pacote 10)', 'pct', 590, 200),
  ('p_rolo', 's_exemplo', 'tintas', 'Rolo de lã 23 cm', 'un', 2490, 40),
  ('p_argamassa', 's_exemplo', 'cimento', 'Argamassa AC-I 20 kg', 'saco', 2190, 60);
