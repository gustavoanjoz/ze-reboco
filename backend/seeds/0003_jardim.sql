-- Categoria Jardim (pedido do Gustavo, 13/12/2026): foco no dono de casa que faz por conta própria.
-- Itens de EXEMPLO, iguais aos do app (ids jd01..jd04, nomes e preços inventados, sem foto).
-- Só INSERT OR IGNORE: pode rodar de novo sem duplicar.
INSERT OR IGNORE INTO categories (id, name, icon, sort) VALUES ('jardim', 'Jardim', 'leaf', 7);

INSERT OR IGNORE INTO products (id, store_id, category_id, name, description, unit, price_cents, stock_qty,
                                weight_g, length_cm, width_cm, height_cm, attributes) VALUES
  ('jd01', 's_exemplo', 'jardim', 'Mangueira de jardim 15 m com esguicho', 'Exemplo para teste', 'un', 7990, 30,
   1500, 35, 35, 10, '{"comprimento_m":15,"esguicho":true}'),
  ('jd02', 's_exemplo', 'jardim', 'Terra vegetal adubada 20 kg', 'Exemplo para teste', 'saco', 1990, 50,
   20000, 55, 35, 10, '{"peso_kg":20}'),
  -- O app usa a unidade "par", que o banco ainda não aceita: aqui fica "un".
  ('jd03', 's_exemplo', 'jardim', 'Luva de jardinagem', 'Exemplo para teste', 'un', 1490, 80,
   100, 25, 12, 2, '{"vendido_em":"par"}'),
  ('jd04', 's_exemplo', 'jardim', 'Tesoura de poda', 'Exemplo para teste', 'un', 3990, 25,
   250, 22, 8, 3, '{}');

INSERT OR IGNORE INTO search_synonyms (term, synonym) VALUES
  ('esguicho', 'mangueira'),
  ('substrato', 'terra'), ('adubo', 'terra'),
  ('podao', 'poda'), ('tesourao', 'poda'),
  ('jardinagem', 'jardim'), ('jardim', 'jardinagem');
