-- 15 lojas de TESTE espalhadas por São Paulo (nomes inventados), para a lista "Lojas perto de você".
-- Todas do lojista de teste e com cópia dos produtos da loja de exemplo. Só INSERT OR IGNORE / UPDATE: pode rodar de novo.
INSERT OR IGNORE INTO users (id, name, email, role) VALUES ('u_lojista_teste', 'Lojista de teste (marketplace)', 'lojas.teste@example.com', 'merchant');

INSERT OR IGNORE INTO stores (id, owner_id, name, street, number, district, city, state, cep, lat, lng, delivery_radius_km,
                              min_order_cents, delivery_fee_cents, car_delivery_fee_cents, free_delivery_over_cents, prep_minutes,
                              is_open, brand_color) VALUES
  ('s_pinheiros', 'u_lojista_teste', 'Depósito Pinheiros', 'Rua de Teste', '100', 'Pinheiros', 'São Paulo', 'SP', '00000-000', -23.567, -46.692, 6, 2000, 990, 2190, 15000, 15, 1, '#2E7D32'),
  ('s_vilamariana', 'u_lojista_teste', 'Casa da Obra Vila Mariana', 'Rua de Teste', '101', 'Vila Mariana', 'São Paulo', 'SP', '00000-000', -23.588, -46.634, 5, 2000, 790, 1990, 15000, 12, 1, '#1565C0'),
  ('s_mooca', 'u_lojista_teste', 'Materiais Mooca', 'Rua de Teste', '102', 'Mooca', 'São Paulo', 'SP', '00000-000', -23.556, -46.599, 7, 2000, 690, 1890, 15000, 20, 1, '#6A1B9A'),
  ('s_santana', 'u_lojista_teste', 'Ferragens Santana', 'Rua de Teste', '103', 'Santana', 'São Paulo', 'SP', '00000-000', -23.502, -46.625, 6, 2000, 890, 2090, 15000, 15, 1, '#C62828'),
  ('s_lapa', 'u_lojista_teste', 'Constrói Lapa', 'Rua de Teste', '104', 'Lapa', 'São Paulo', 'SP', '00000-000', -23.527, -46.704, 5, 2000, 990, 2190, 15000, 18, 0, '#EF6C00'),
  ('s_tatuape', 'u_lojista_teste', 'Tatuapé Material de Construção', 'Rua de Teste', '105', 'Tatuapé', 'São Paulo', 'SP', '00000-000', -23.54, -46.576, 8, 2000, 1190, 2390, 15000, 20, 1, '#00838F'),
  ('s_ipiranga', 'u_lojista_teste', 'Hidráulica Ipiranga', 'Rua de Teste', '106', 'Ipiranga', 'São Paulo', 'SP', '00000-000', -23.587, -46.606, 4, 2000, 590, 1790, 15000, 10, 1, '#283593'),
  ('s_butanta', 'u_lojista_teste', 'Butantã Elétrica e Ferragens', 'Rua de Teste', '107', 'Butantã', 'São Paulo', 'SP', '00000-000', -23.571, -46.708, 6, 2000, 890, 2090, 15000, 15, 1, '#F9A825'),
  ('s_belavista', 'u_lojista_teste', 'Bela Vista Utilidades', 'Rua de Teste', '108', 'Bela Vista', 'São Paulo', 'SP', '00000-000', -23.561, -46.648, 3, 2000, 490, 1690, 15000, 10, 1, '#AD1457'),
  ('s_perdizes', 'u_lojista_teste', 'Perdizes Tintas', 'Rua de Teste', '109', 'Perdizes', 'São Paulo', 'SP', '00000-000', -23.536, -46.677, 5, 2000, 790, 1990, 15000, 15, 0, '#4E342E'),
  ('s_moema', 'u_lojista_teste', 'Moema Casa e Jardim', 'Rua de Teste', '110', 'Moema', 'São Paulo', 'SP', '00000-000', -23.601, -46.664, 6, 2000, 990, 2190, 15000, 12, 1, '#558B2F'),
  ('s_saude', 'u_lojista_teste', 'Depósito Saúde', 'Rua de Teste', '111', 'Saúde', 'São Paulo', 'SP', '00000-000', -23.618, -46.639, 7, 2000, 890, 2090, 15000, 20, 1, '#37474F'),
  ('s_penha', 'u_lojista_teste', 'Penha Materiais', 'Rua de Teste', '112', 'Penha', 'São Paulo', 'SP', '00000-000', -23.526, -46.543, 8, 2000, 1290, 2490, 15000, 25, 1, '#5D4037'),
  ('s_campobelo', 'u_lojista_teste', 'Campo Belo Construção', 'Rua de Teste', '113', 'Campo Belo', 'São Paulo', 'SP', '00000-000', -23.623, -46.668, 5, 2000, 990, 2190, 15000, 15, 1, '#0277BD'),
  ('s_freguesia', 'u_lojista_teste', 'Freguesia Ferramentas', 'Rua de Teste', '114', 'Freguesia do Ó', 'São Paulo', 'SP', '00000-000', -23.5, -46.696, 6, 2000, 890, 2090, 15000, 18, 1, '#E65100');

UPDATE stores SET brand_color = '#FF4500' WHERE id = 's_exemplo' AND brand_color IS NULL;

-- Produtos: cópia do catálogo da loja de exemplo em cada loja de teste (id = <id do produto>_<id da loja>).
INSERT OR IGNORE INTO products (id, store_id, category_id, name, description, brand, sku, ean, unit, price_cents, stock_qty,
                               image_key, is_active, weight_g, length_cm, width_cm, height_cm, attributes)
SELECT p.id || '_' || s.id, s.id, p.category_id, p.name, p.description, p.brand, p.sku, p.ean, p.unit, p.price_cents, p.stock_qty,
       p.image_key, p.is_active, p.weight_g, p.length_cm, p.width_cm, p.height_cm, p.attributes
FROM products p CROSS JOIN stores s
WHERE p.store_id = 's_exemplo' AND s.owner_id = 'u_lojista_teste';
