-- Catálogo de TESTE igual ao do app (pedido do Gustavo, 13/12/2026): as 9 categorias do app e os 48 produtos
-- copiados do site da Center Okinalar Kodama, com foto pela URL da CDN da loja (image_url). Só para testes internos.
-- Idempotente: pode rodar de novo.

-- 1. Categorias: as 9 do app, na mesma ordem e com os mesmos ícones (SF Symbols).
INSERT INTO categories (id, name, icon, sort) VALUES
  ('ferramentas', 'Ferramentas', 'hammer.fill', 1),
  ('eletrica', 'Elétrica', 'bolt.fill', 2),
  ('hidraulica', 'Hidráulica', 'drop.fill', 3),
  ('tintas', 'Tintas', 'paintbrush.fill', 4),
  ('ferragens', 'Ferragens', 'screwdriver.fill', 5),
  ('iluminacao', 'Iluminação', 'lightbulb.fill', 6),
  ('casa', 'Casa e Construção', 'house.fill', 7),
  ('utilidades', 'Utilidades', 'sparkles', 8),
  ('jardim', 'Jardim', 'leaf.fill', 9)
ON CONFLICT(id) DO UPDATE SET name = excluded.name, icon = excluded.icon, sort = excluded.sort;

-- 2. As categorias que só a API tinha somem: Fixação vira Ferragens, Cimento e argamassa vira Casa e Construção.
UPDATE products SET category_id = 'ferragens' WHERE category_id = 'fixacao';
UPDATE products SET category_id = 'casa' WHERE category_id = 'cimento';
DELETE FROM categories WHERE id IN ('fixacao', 'cimento');

-- 3. Os 48 produtos na loja de exemplo e em todas as lojas de teste (id = okl<n> na loja de exemplo, okl<n>_<loja> nas outras).
WITH okl (id, name, unit, price_cents, category_id, ean, image_url) AS (VALUES
  ('okl1', 'PULVERIZADOR FERJÁ MULTI SPRAY 1L 190210', 'un', 1890, 'ferramentas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176027/1-euw9ssecif.jpg'),
  ('okl2', 'PULVERIZADOR FERJÁ COSTAL 12L VM C/ALAVA', 'un', 36990, 'ferramentas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176025/1-wych4xhmt2.jpg'),
  ('okl3', 'PULVERIZADOR FERJÁ COMPRESSAO PREVIA 2L', 'un', 7990, 'ferramentas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176024/1-j6vli56zyk.jpg'),
  ('okl4', 'PRUMO FERJÁ PAREDE ACO MACICO 900G', 'un', 5490, 'ferramentas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176019/1-4hgemtrogo.jpg'),
  ('okl5', 'PONTEIRA CANHAO FERJÁ 8MM C/5 845', 'un', 3538, 'ferramentas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176006/1-wyfg51k0ii.jpg'),
  ('okl6', 'PONTEIRA CANHAO FERJÁ 7/16 C/5 71645', 'un', 2990, 'ferramentas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176004/1-3j5smuld6c.jpg'),
  ('okl7', 'CONTROLE REMOTO UNIVERSAL LE-7740 LELONG 855677 7908044605225', 'un', 1790, 'eletrica', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/379585672/855677-1-sk6ivkk00b.jpg'),
  ('okl8', 'FILTRO DE LINHA UPSAI 7TOMADAS METAL 5 METROS CABO 61502117 528650 7898172116451', 'un', 9990, 'eletrica', '7898172116451', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/331893039/filtro_linha_7t_5m_upsai_2661_1_d79d802ffa0d578dc442d2a0b0e28cd5-0sma4rbn81.jpg'),
  ('okl9', 'FIO CABO FLEXÍVEL SIL 1,5MM AMARELO ROLO 100 METROS 321982 7897381601543', 'un', 21990, 'eletrica', '7897381601543', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/318560154/cabo_flexivel_750v_1-5mm_amarelo_sil_86886352_e326_1800x1800-y550q8cm4v.jpg'),
  ('okl10', 'LUVA PRETO 4 33072066 TIGRE 204374 7897613333617', 'un', 5250, 'eletrica', '7897613333617', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405035592/1-kk29vadzmz.jpg'),
  ('okl11', 'LUVA PRETO 3 33072015 TIGRE 204366 7897613333600', 'un', 2800, 'eletrica', '7897613333600', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405035588/1-epf9vml402.jpg'),
  ('okl12', 'LUVA PRETO 21/2 33071990 TIGRE 204340 7897613333594', 'un', 1456, 'eletrica', '7897613333594', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405035585/1-4svrojfiat.jpg'),
  ('okl13', 'VEDA ROSCA 18MM X 10 METROS 54501854 TIGRE 75566 7897613336946', 'un', 590, 'hidraulica', '7897613336946', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/400832805/b00677fb0b0261cdcaf2869d675ae109-lk5nvvkhch.jpeg'),
  ('okl14', 'ASSENTO DUDA OVAL FLEX BEGE 159200 COMUM 550221 7898525684859', 'un', 4490, 'hidraulica', '7898525684859', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/400467091/550221-ehb1h23lau.jpg'),
  ('okl15', 'TORNEIRA PARA FILTRO BARRO SALUS 406/E ALAVANCA BRANCO 755001 7898221381830', 'un', 1090, 'hidraulica', '7898221381830', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/382110095/torneira_alavanca_branca_ref_406_e_53_1_5f65864fea9960de6b132de2bd60d8f7-ndkb8ltulq.png'),
  ('okl16', 'VALVULA AMERICANA FERJÁ INOX 41/21100856', 'un', 3690, 'hidraulica', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176059/1-o6685rz85u.jpg'),
  ('okl17', 'VALVULA AMERICANA FERJÁ INOX 31/21100516', 'un', 1990, 'hidraulica', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176058/1-zqygggoo9y.jpg'),
  ('okl18', 'VALVULA AMERICANA FERJÁ INOX 2.1/2', 'un', 1990, 'hidraulica', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176057/1-odep5ftvqy.jpg'),
  ('okl19', 'COLA BOND INSTANTÂNEO 193 20G TAIYO 875678 7898977736199', 'un', 999, 'tintas', '7898977736199', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/400103672/875678-5h86jcngun.png'),
  ('okl20', 'MASSA PARA MADEIRA F12 VIAPOL IMBUIA 1,65KG 260819 7898055524649', 'un', 4390, 'tintas', '7898055524649', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/373266371/20230208172626_9622990378_d-pcu53utjl4.png'),
  ('okl21', 'VASELINA PASTA FERJÁ SOLIDA 400G', 'un', 2590, 'tintas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176062/1-h7vgm2kdqd.jpg'),
  ('okl22', 'VASELINA PASTA FERJÁ SOLIDA 100G 007309', 'un', 1090, 'tintas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405176061/1-sup9dby5i9.jpg'),
  ('okl23', 'OLEO LUBRIFICANTE FERJA 300ML/180G 11634', 'un', 1290, 'tintas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405175955/1-g6hdy6aa27.jpg'),
  ('okl24', 'MISTURADOR TINTA FERJA 80X400MM 5/16', 'un', 2290, 'tintas', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405175951/1-0yf6q0yxxy.jpg'),
  ('okl25', 'SUPORTE TV BRASFORMA BRA4.0 10-56 559105 7896689115189', 'un', 9999, 'ferragens', '7896689115189', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/328188340/bra4-0-bm75eyg0e0.jpg'),
  ('okl26', 'SUPORTE TV BRASFORMA BRA3.0 10-60 559091 7896689115851', 'un', 7999, 'ferragens', '7896689115851', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/328188335/a0db896778fb66b38000219f3786e6b3-qp7hgn7wmm.jpeg'),
  ('okl27', 'SUPORTE TV BRASFORMA SBRUP951 10-90 825794 7896689119422', 'un', 999, 'ferragens', '7896689119422', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/380932300/sbru951-produto-1-scaled-u1gvbrf20s.jpg'),
  ('okl28', 'PUXADOR P&J SÃO FRANCISCO 192/224 1005700017 407798 7899817026449', 'un', 2199, 'ferragens', '7899817026449', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/340977485/0001005700017-hsxouq7giy.jpg'),
  ('okl29', 'PUXADOR P&J URANO 64/96/128 ALUF COM 2 557773 7899817025282', 'un', 1090, 'ferragens', '7899817025282', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/340977430/0001004900003-o9ucp9wunc.jpg'),
  ('okl30', 'PUXADOR P&J BARILOCHE 128 AC/CROMADO 7342P COM 2 438880 7899817026869', 'un', 1590, 'ferragens', '7899817026869', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/340977336/0001006600003-uyxy02k1mo.jpg'),
  ('okl31', 'LÂMPADA COMPACTA OUROLUX TRIPLA 3U LUZ NEGRA 20W 127V 403598 7898324235641', 'un', 3999, 'iluminacao', '7898324235641', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/402180390/403598-atba6zwy5z.png'),
  ('okl32', 'LÂMPADA LED OUROLUX 7W LUZ NEGRA ULTRA VIOLETA BIVOLT E27 885282 7899771507831', 'un', 3950, 'iluminacao', '7899771507831', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/401441527/378227-jufe25rr5a.jpg'),
  ('okl33', 'REFLETOR LED BLUMENAU 100W 6500K SOLAR IP66 LED TECH 71100600 880043 7892379015906', 'un', 69999, 'iluminacao', '7892379015906', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/400425731/880043-4iw96tp02y.png'),
  ('okl34', 'UMIDIFICADOR COM LUMINÁRIA LUNAR LEHMOX LEY-1763 15 CENTÍMETRO 841684 6920230315696', 'un', 4599, 'iluminacao', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/368089553/1761960167449-841684-5rjm4y2xhjjpg_1761960167716-3wzwt9i9j8.jpg'),
  ('okl35', 'FITA DE LED BLUMENAU 12V 8W RGB COLORIDO COM 5 METROS EM NEON E COM CONTROLE 795739 7892379011175', 'un', 18999, 'iluminacao', '7892379011175', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/321737999/fita_de_led_blumenau_neon_slim_rgb_com_5_metros_ip65_96_leds__1571974619_32bc_60-iyf64j2fpg.jpg'),
  ('okl36', 'LÂMPADA LED LORENZETTI BULBO 12W 3000K BIVOLT E27 7415205 613592 7896451868770', 'un', 999, 'iluminacao', '7896451868770', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/400614914/lampada_led_amarela_bulbo_12w_1018_lumens_bivolt_lorenzetti_5163_1_f7a4acbe2c39c-rg6yt7whme.jpg'),
  ('okl37', 'PIA GRANITADA 1,20M CUBA INOX TRAVERTINO 562214 AJ RORATO 731331 7898501188227', 'un', 42490, 'casa', '7898501188227', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404290504/1-323p1s8pq4.jpg'),
  ('okl38', 'BACIA COM CAIXA ACOPLADA, ASSENTO, ENGATE, PARAFUSO E ANEL BRANCO STILLUS HOME 902500 7908939701261', 'un', 84999, 'casa', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404440734/1-028li3oji8.jpg'),
  ('okl39', 'TANQUE SIMPLES N2 62X62 PRETO 507908 AJ RORATO 197270 7898501188319', 'un', 35990, 'casa', '7898501188319', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404290573/1-k6u6f20eum.jpg'),
  ('okl40', 'TANQUE SIMPLES PC N2 62X62 CINZA CLARO 507907 AJ RORATO 55700', 'un', 35990, 'casa', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404290572/1-3uvycfjbjm.jpg'),
  ('okl41', 'TANQUE SIMPLES N1 60X60 PRETO 500308 AJ RORATO 781223 7899523200058', 'un', 19990, 'casa', '7899523200058', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404290570/1-x7u65z46sd.jpg'),
  ('okl42', 'TANQUE DUPLO 100X51 N1 TRAVERTINO 500114 AJ RORATO 140759 7898501189965', 'un', 27990, 'casa', '7898501189965', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404290567/1-srimsjlrnu.jpg'),
  ('okl43', 'AROMATIZANTE DIFUSORES DE AMBIENTE YANTRA ROSAS 120ML 681539 7896232720792', 'un', 1190, 'utilidades', '7896232720792', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/319407816/681539-oglh86gzyi.png'),
  ('okl44', 'LIMPA REJUNTES ENCARDIDOS 500ML 19260 DURATTO 583898 7898942316609', 'un', 2290, 'utilidades', '7898942316609', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/380972965/583898-tucssoizgl.jpg'),
  ('okl45', 'ESCORREDOR DE INOX MAKINOX 60 PRATOS INDUSTRIAL 0811 304441 7896284208118', 'un', 49990, 'utilidades', '7896284208118', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/329549777/d_nq_np_2x_706848-mlb77678136422_072024-f-vqfrjb55kh.webp'),
  ('okl46', 'LIMPA GRILL FERJA 500ML', 'un', 2263, 'utilidades', NULL, 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/405175896/1-970ynmxtq6.jpg'),
  ('okl47', 'ROLO ADESIVO 3M SCOTH-BRITE 100MMX3,1M 340430 7891040102518', 'un', 1890, 'utilidades', '7891040102518', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404899480/1-b4a6j850v8.jpg'),
  ('okl48', 'FOLHA 3M 134X240 ULT.FINO MULTI-FLEX SUF 612081 7891040089635', 'un', 990, 'utilidades', '7891040089635', 'https://cdn.awsli.com.br/400x400/2772/2772457/produto/404899433/1-7tufhjloy3.jpg'))
INSERT OR IGNORE INTO products (id, store_id, category_id, name, description, unit, price_cents, stock_qty, ean, image_url)
SELECT CASE WHEN s.id = 's_exemplo' THEN okl.id ELSE okl.id || '_' || s.id END,
       s.id, okl.category_id, okl.name, '', okl.unit, okl.price_cents, 50, okl.ean, okl.image_url
FROM okl CROSS JOIN stores s
WHERE s.id = 's_exemplo' OR s.owner_id = 'u_lojista_teste';
