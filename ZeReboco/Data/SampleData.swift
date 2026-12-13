import Foundation

/// Catálogo de TESTE copiado do site da Center Okinalar Kodama (okinalarkodama.com.br)
/// em 12/12/2026, a pedido do Gustavo: mesmos nomes e preços (preço cheio, não o do Pix).
/// As imagens NÃO estão no repositório: são carregadas por URL da CDN da loja.
/// SUPOSIÇÃO: só para testes internos; o catálogo de verdade virá do backend (lote 7).
enum SampleData {
    static let storeName = "Center Okinalar Kodama (catálogo de teste)"
    static let deliveryETA = "20–35 min"
    static let deliveryFeeCents = 699
    static let freeDeliveryFromCents = 15000

    /// Base das imagens dos produtos na CDN da loja (400×400).
    static let imageBaseURL = URL(string: "https://cdn.awsli.com.br/400x400/2772/2772457/produto/")!

    static let categories: [Category] = [
        Category(id: "ferramentas", name: "Ferramentas", symbol: "hammer.fill"),
        Category(id: "eletrica", name: "Elétrica", symbol: "bolt.fill"),
        Category(id: "hidraulica", name: "Hidráulica", symbol: "drop.fill"),
        Category(id: "tintas", name: "Tintas", symbol: "paintbrush.fill"),
        Category(id: "ferragens", name: "Ferragens", symbol: "screwdriver.fill"),
        Category(id: "iluminacao", name: "Iluminação", symbol: "lightbulb.fill"),
        Category(id: "casa", name: "Casa e Construção", symbol: "house.fill"),
        Category(id: "utilidades", name: "Utilidades", symbol: "sparkles"),
        // Jardim (pedido do Gustavo, 13/12/2026): público é o dono de casa que faz por conta própria.
        Category(id: "jardim", name: "Jardim", symbol: "leaf.fill"),
    ]

    static let products: [Product] = [
        Product(id: "okl1", name: "PULVERIZADOR FERJÁ MULTI SPRAY 1L 190210", detail: "", unit: "un", priceCents: 1890, categoryID: "ferramentas", symbol: "hammer.fill", imagePath: "405176027/1-euw9ssecif.jpg", isFeatured: true),
        Product(id: "okl2", name: "PULVERIZADOR FERJÁ COSTAL 12L VM C/ALAVA", detail: "", unit: "un", priceCents: 36990, categoryID: "ferramentas", symbol: "hammer.fill", imagePath: "405176025/1-wych4xhmt2.jpg"),
        Product(id: "okl3", name: "PULVERIZADOR FERJÁ COMPRESSAO PREVIA 2L", detail: "", unit: "un", priceCents: 7990, categoryID: "ferramentas", symbol: "hammer.fill", imagePath: "405176024/1-j6vli56zyk.jpg"),
        Product(id: "okl4", name: "PRUMO FERJÁ PAREDE ACO MACICO 900G", detail: "", unit: "un", priceCents: 5490, categoryID: "ferramentas", symbol: "hammer.fill", imagePath: "405176019/1-4hgemtrogo.jpg"),
        Product(id: "okl5", name: "PONTEIRA CANHAO FERJÁ 8MM C/5 845", detail: "", unit: "un", priceCents: 3538, categoryID: "ferramentas", symbol: "hammer.fill", imagePath: "405176006/1-wyfg51k0ii.jpg"),
        Product(id: "okl6", name: "PONTEIRA CANHAO FERJÁ 7/16 C/5 71645", detail: "", unit: "un", priceCents: 2990, categoryID: "ferramentas", symbol: "hammer.fill", imagePath: "405176004/1-3j5smuld6c.jpg"),
        Product(id: "okl7", name: "CONTROLE REMOTO UNIVERSAL LE-7740 LELONG 855677 7908044605225", detail: "", unit: "un", priceCents: 1790, categoryID: "eletrica", symbol: "bolt.fill", imagePath: "379585672/855677-1-sk6ivkk00b.jpg", isFeatured: true),
        Product(id: "okl8", name: "FILTRO DE LINHA UPSAI 7TOMADAS METAL 5 METROS CABO 61502117 528650 7898172116451", detail: "", unit: "un", priceCents: 9990, categoryID: "eletrica", symbol: "bolt.fill", imagePath: "331893039/filtro_linha_7t_5m_upsai_2661_1_d79d802ffa0d578dc442d2a0b0e28cd5-0sma4rbn81.jpg"),
        Product(id: "okl9", name: "FIO CABO FLEXÍVEL SIL 1,5MM AMARELO ROLO 100 METROS 321982 7897381601543", detail: "", unit: "un", priceCents: 21990, categoryID: "eletrica", symbol: "bolt.fill", imagePath: "318560154/cabo_flexivel_750v_1-5mm_amarelo_sil_86886352_e326_1800x1800-y550q8cm4v.jpg"),
        Product(id: "okl10", name: "LUVA PRETO 4 33072066 TIGRE 204374 7897613333617", detail: "", unit: "un", priceCents: 5250, categoryID: "eletrica", symbol: "bolt.fill", imagePath: "405035592/1-kk29vadzmz.jpg"),
        Product(id: "okl11", name: "LUVA PRETO 3 33072015 TIGRE 204366 7897613333600", detail: "", unit: "un", priceCents: 2800, categoryID: "eletrica", symbol: "bolt.fill", imagePath: "405035588/1-epf9vml402.jpg"),
        Product(id: "okl12", name: "LUVA PRETO 21/2 33071990 TIGRE 204340 7897613333594", detail: "", unit: "un", priceCents: 1456, categoryID: "eletrica", symbol: "bolt.fill", imagePath: "405035585/1-4svrojfiat.jpg"),
        Product(id: "okl13", name: "VEDA ROSCA 18MM X 10 METROS 54501854 TIGRE 75566 7897613336946", detail: "", unit: "un", priceCents: 590, categoryID: "hidraulica", symbol: "drop.fill", imagePath: "400832805/b00677fb0b0261cdcaf2869d675ae109-lk5nvvkhch.jpeg", isFeatured: true),
        Product(id: "okl14", name: "ASSENTO DUDA OVAL FLEX BEGE 159200 COMUM 550221 7898525684859", detail: "", unit: "un", priceCents: 4490, categoryID: "hidraulica", symbol: "drop.fill", imagePath: "400467091/550221-ehb1h23lau.jpg"),
        Product(id: "okl15", name: "TORNEIRA PARA FILTRO BARRO SALUS 406/E ALAVANCA BRANCO 755001 7898221381830", detail: "", unit: "un", priceCents: 1090, categoryID: "hidraulica", symbol: "drop.fill", imagePath: "382110095/torneira_alavanca_branca_ref_406_e_53_1_5f65864fea9960de6b132de2bd60d8f7-ndkb8ltulq.png"),
        Product(id: "okl16", name: "VALVULA AMERICANA FERJÁ INOX 41/21100856", detail: "", unit: "un", priceCents: 3690, categoryID: "hidraulica", symbol: "drop.fill", imagePath: "405176059/1-o6685rz85u.jpg"),
        Product(id: "okl17", name: "VALVULA AMERICANA FERJÁ INOX 31/21100516", detail: "", unit: "un", priceCents: 1990, categoryID: "hidraulica", symbol: "drop.fill", imagePath: "405176058/1-zqygggoo9y.jpg"),
        Product(id: "okl18", name: "VALVULA AMERICANA FERJÁ INOX 2.1/2", detail: "", unit: "un", priceCents: 1990, categoryID: "hidraulica", symbol: "drop.fill", imagePath: "405176057/1-odep5ftvqy.jpg"),
        Product(id: "okl19", name: "COLA BOND INSTANTÂNEO 193 20G TAIYO 875678 7898977736199", detail: "", unit: "un", priceCents: 999, categoryID: "tintas", symbol: "paintbrush.fill", imagePath: "400103672/875678-5h86jcngun.png", isFeatured: true),
        Product(id: "okl20", name: "MASSA PARA MADEIRA F12 VIAPOL IMBUIA 1,65KG 260819 7898055524649", detail: "", unit: "un", priceCents: 4390, categoryID: "tintas", symbol: "paintbrush.fill", imagePath: "373266371/20230208172626_9622990378_d-pcu53utjl4.png"),
        Product(id: "okl21", name: "VASELINA PASTA FERJÁ SOLIDA 400G", detail: "", unit: "un", priceCents: 2590, categoryID: "tintas", symbol: "paintbrush.fill", imagePath: "405176062/1-h7vgm2kdqd.jpg"),
        Product(id: "okl22", name: "VASELINA PASTA FERJÁ SOLIDA 100G 007309", detail: "", unit: "un", priceCents: 1090, categoryID: "tintas", symbol: "paintbrush.fill", imagePath: "405176061/1-sup9dby5i9.jpg"),
        Product(id: "okl23", name: "OLEO LUBRIFICANTE FERJA 300ML/180G 11634", detail: "", unit: "un", priceCents: 1290, categoryID: "tintas", symbol: "paintbrush.fill", imagePath: "405175955/1-g6hdy6aa27.jpg"),
        Product(id: "okl24", name: "MISTURADOR TINTA FERJA 80X400MM 5/16", detail: "", unit: "un", priceCents: 2290, categoryID: "tintas", symbol: "paintbrush.fill", imagePath: "405175951/1-0yf6q0yxxy.jpg"),
        Product(id: "okl25", name: "SUPORTE TV BRASFORMA BRA4.0 10-56 559105 7896689115189", detail: "", unit: "un", priceCents: 9999, categoryID: "ferragens", symbol: "screwdriver.fill", imagePath: "328188340/bra4-0-bm75eyg0e0.jpg", isFeatured: true),
        Product(id: "okl26", name: "SUPORTE TV BRASFORMA BRA3.0 10-60 559091 7896689115851", detail: "", unit: "un", priceCents: 7999, categoryID: "ferragens", symbol: "screwdriver.fill", imagePath: "328188335/a0db896778fb66b38000219f3786e6b3-qp7hgn7wmm.jpeg"),
        Product(id: "okl27", name: "SUPORTE TV BRASFORMA SBRUP951 10-90 825794 7896689119422", detail: "", unit: "un", priceCents: 999, categoryID: "ferragens", symbol: "screwdriver.fill", imagePath: "380932300/sbru951-produto-1-scaled-u1gvbrf20s.jpg"),
        Product(id: "okl28", name: "PUXADOR P&J SÃO FRANCISCO 192/224 1005700017 407798 7899817026449", detail: "", unit: "un", priceCents: 2199, categoryID: "ferragens", symbol: "screwdriver.fill", imagePath: "340977485/0001005700017-hsxouq7giy.jpg"),
        Product(id: "okl29", name: "PUXADOR P&J URANO 64/96/128 ALUF COM 2 557773 7899817025282", detail: "", unit: "un", priceCents: 1090, categoryID: "ferragens", symbol: "screwdriver.fill", imagePath: "340977430/0001004900003-o9ucp9wunc.jpg"),
        Product(id: "okl30", name: "PUXADOR P&J BARILOCHE 128 AC/CROMADO 7342P COM 2 438880 7899817026869", detail: "", unit: "un", priceCents: 1590, categoryID: "ferragens", symbol: "screwdriver.fill", imagePath: "340977336/0001006600003-uyxy02k1mo.jpg"),
        Product(id: "okl31", name: "LÂMPADA COMPACTA OUROLUX TRIPLA 3U LUZ NEGRA 20W 127V 403598 7898324235641", detail: "", unit: "un", priceCents: 3999, categoryID: "iluminacao", symbol: "lightbulb.fill", imagePath: "402180390/403598-atba6zwy5z.png", isFeatured: true),
        Product(id: "okl32", name: "LÂMPADA LED OUROLUX 7W LUZ NEGRA ULTRA VIOLETA BIVOLT E27 885282 7899771507831", detail: "", unit: "un", priceCents: 3950, categoryID: "iluminacao", symbol: "lightbulb.fill", imagePath: "401441527/378227-jufe25rr5a.jpg"),
        Product(id: "okl33", name: "REFLETOR LED BLUMENAU 100W 6500K SOLAR IP66 LED TECH 71100600 880043 7892379015906", detail: "", unit: "un", priceCents: 69999, categoryID: "iluminacao", symbol: "lightbulb.fill", imagePath: "400425731/880043-4iw96tp02y.png"),
        Product(id: "okl34", name: "UMIDIFICADOR COM LUMINÁRIA LUNAR LEHMOX LEY-1763 15 CENTÍMETRO 841684 6920230315696", detail: "", unit: "un", priceCents: 4599, categoryID: "iluminacao", symbol: "lightbulb.fill", imagePath: "368089553/1761960167449-841684-5rjm4y2xhjjpg_1761960167716-3wzwt9i9j8.jpg"),
        Product(id: "okl35", name: "FITA DE LED BLUMENAU 12V 8W RGB COLORIDO COM 5 METROS EM NEON E COM CONTROLE 795739 7892379011175", detail: "", unit: "un", priceCents: 18999, categoryID: "iluminacao", symbol: "lightbulb.fill", imagePath: "321737999/fita_de_led_blumenau_neon_slim_rgb_com_5_metros_ip65_96_leds__1571974619_32bc_60-iyf64j2fpg.jpg"),
        Product(id: "okl36", name: "LÂMPADA LED LORENZETTI BULBO 12W 3000K BIVOLT E27 7415205 613592 7896451868770", detail: "", unit: "un", priceCents: 999, categoryID: "iluminacao", symbol: "lightbulb.fill", imagePath: "400614914/lampada_led_amarela_bulbo_12w_1018_lumens_bivolt_lorenzetti_5163_1_f7a4acbe2c39c-rg6yt7whme.jpg"),
        Product(id: "okl37", name: "PIA GRANITADA 1,20M CUBA INOX TRAVERTINO 562214 AJ RORATO 731331 7898501188227", detail: "", unit: "un", priceCents: 42490, categoryID: "casa", symbol: "house.fill", imagePath: "404290504/1-323p1s8pq4.jpg", isFeatured: true),
        Product(id: "okl38", name: "BACIA COM CAIXA ACOPLADA, ASSENTO, ENGATE, PARAFUSO E ANEL BRANCO STILLUS HOME 902500 7908939701261", detail: "", unit: "un", priceCents: 84999, categoryID: "casa", symbol: "house.fill", imagePath: "404440734/1-028li3oji8.jpg"),
        Product(id: "okl39", name: "TANQUE SIMPLES N2 62X62 PRETO 507908 AJ RORATO 197270 7898501188319", detail: "", unit: "un", priceCents: 35990, categoryID: "casa", symbol: "house.fill", imagePath: "404290573/1-k6u6f20eum.jpg"),
        Product(id: "okl40", name: "TANQUE SIMPLES PC N2 62X62 CINZA CLARO 507907 AJ RORATO 55700", detail: "", unit: "un", priceCents: 35990, categoryID: "casa", symbol: "house.fill", imagePath: "404290572/1-3uvycfjbjm.jpg"),
        Product(id: "okl41", name: "TANQUE SIMPLES N1 60X60 PRETO 500308 AJ RORATO 781223 7899523200058", detail: "", unit: "un", priceCents: 19990, categoryID: "casa", symbol: "house.fill", imagePath: "404290570/1-x7u65z46sd.jpg"),
        Product(id: "okl42", name: "TANQUE DUPLO 100X51 N1 TRAVERTINO 500114 AJ RORATO 140759 7898501189965", detail: "", unit: "un", priceCents: 27990, categoryID: "casa", symbol: "house.fill", imagePath: "404290567/1-srimsjlrnu.jpg"),
        Product(id: "okl43", name: "AROMATIZANTE DIFUSORES DE AMBIENTE YANTRA ROSAS 120ML 681539 7896232720792", detail: "", unit: "un", priceCents: 1190, categoryID: "utilidades", symbol: "sparkles", imagePath: "319407816/681539-oglh86gzyi.png", isFeatured: true),
        Product(id: "okl44", name: "LIMPA REJUNTES ENCARDIDOS 500ML 19260 DURATTO 583898 7898942316609", detail: "", unit: "un", priceCents: 2290, categoryID: "utilidades", symbol: "sparkles", imagePath: "380972965/583898-tucssoizgl.jpg"),
        Product(id: "okl45", name: "ESCORREDOR DE INOX MAKINOX 60 PRATOS INDUSTRIAL 0811 304441 7896284208118", detail: "", unit: "un", priceCents: 49990, categoryID: "utilidades", symbol: "sparkles", imagePath: "329549777/d_nq_np_2x_706848-mlb77678136422_072024-f-vqfrjb55kh.webp"),
        Product(id: "okl46", name: "LIMPA GRILL FERJA 500ML", detail: "", unit: "un", priceCents: 2263, categoryID: "utilidades", symbol: "sparkles", imagePath: "405175896/1-970ynmxtq6.jpg"),
        Product(id: "okl47", name: "ROLO ADESIVO 3M SCOTH-BRITE 100MMX3,1M 340430 7891040102518", detail: "", unit: "un", priceCents: 1890, categoryID: "utilidades", symbol: "sparkles", imagePath: "404899480/1-b4a6j850v8.jpg"),
        Product(id: "okl48", name: "FOLHA 3M 134X240 ULT.FINO MULTI-FLEX SUF 612081 7891040089635", detail: "", unit: "un", priceCents: 990, categoryID: "utilidades", symbol: "sparkles", imagePath: "404899433/1-7tufhjloy3.jpg"),
        // Jardim: itens de EXEMPLO (nomes e preços inventados, sem foto) até a loja ter a categoria.
        Product(id: "jd01", name: "Mangueira de jardim 15 m com esguicho", detail: "Exemplo para teste", unit: "un", priceCents: 7990, categoryID: "jardim", symbol: "leaf.fill"),
        Product(id: "jd02", name: "Terra vegetal adubada 20 kg", detail: "Exemplo para teste", unit: "saco", priceCents: 1990, categoryID: "jardim", symbol: "leaf.fill"),
        Product(id: "jd03", name: "Luva de jardinagem", detail: "Exemplo para teste", unit: "par", priceCents: 1490, categoryID: "jardim", symbol: "leaf.fill"),
        Product(id: "jd04", name: "Tesoura de poda", detail: "Exemplo para teste", unit: "un", priceCents: 3990, categoryID: "jardim", symbol: "leaf.fill"),
    ]

    static func products(in category: Category) -> [Product] {
        products.filter { $0.categoryID == category.id }
    }

    static func category(for product: Product) -> Category? {
        categories.first { $0.id == product.categoryID }
    }

    static var featured: [Product] { products.filter(\.isFeatured) }
}

extension SampleData {
    /// Sugestões mostradas na busca antes de digitar.
    static let searchSuggestions = ["lâmpada", "tanque", "veda rosca", "pulverizador", "puxador", "fita de led"]
}
