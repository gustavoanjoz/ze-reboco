# Design do Zé Reboco

Referência: skill [ui-ux-pro-max](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill), adaptada ao iOS.
Onde a skill fala de web (hover, cursor, breakpoints, Google Fonts), valem as diretrizes da Apple.

## Direção visual
- Estilo **minimalista/funcional**: fundo do sistema, muito espaço em branco, hierarquia por tipografia.
- Paleta "cinza industrial + laranja de segurança": tons neutros do sistema e o laranja da marca só como acento (60-30-10).
- Tipografia (pedido do Gustavo, 12/12/2026), sempre com Dynamic Type (`relativeTo:`), nada de tamanho fixo em texto:
  - **Bricolage Grotesque** (`Font.brand`): marca e destaques. Títulos da barra de navegação, títulos de seção, nome do produto na tela de detalhe, faixa de entrega.
  - **Inter** (`Font.inter`): texto normal. Nome do item no card, preços, listas, formulários, botões. É a fonte padrão do app (aplicada na raiz).
  - Arquivos em `ZeReboco/Fonts`: instâncias estáticas (Inter 400/500/600/700, Bricolage 600/700/800) das fontes variáveis do Google Fonts, só com caracteres latinos. Licença OFL em `docs/licencas/`.
  - Registradas em tempo de execução (`AppFonts.register()`), sem precisar de `UIAppFonts` no Info.plist.
  - Ícones (SF Symbols) continuam com a fonte do sistema.
- Ícones: SF Symbols na interface (variante `.fill` para produtos e abas; contorno para metadados).
- Categorias: ilustração 3D (`categoria-<id>` no Assets.xcassets, PNG com transparência, 132 px @2x e 198 px @3x (na Início o objeto sobe 16% e vaza só pela borda de cima (máscara corta laterais e base), sem sombra: `CategoryIcon(overflows: true)`; na busca fica contido), Render As: Original) sobre quadrado neutro (`Color.surface`), desenhada por `CategoryIcon`. Sem o asset, volta o SF Symbol. Gerados no Nano Banana 2 pelo Figma (arquivo "Zé Reboco", página "artes"); originais de 1024 px no branch `artes-originais`. Estilo 3dicons: argila brilhante, vista 3/4 inclinada ~30°, luz de estúdio do alto à esquerda, coloridos com as cores naturais de cada objeto (pedido do Gustavo, sem o laranja da marca), fundo branco removido. Fundo tirado e PNG otimizado com pngquant + oxipng (~8 KB por arquivo). Nunca sobre vidro.

## Tema
- Modo escuro de volta (13/12/2026): o app segue o iPhone por padrão e a aba Conta tem **Aparência: Automático / Claro / Escuro** (`AppAppearance`, guardado em `@AppStorage("appearance")`).

## Estilo visual (inspirado no Revolut, em laranja)
Pedido do Gustavo em 13/12/2026: mesmo jeito de app de banco moderno, com bem menos laranja.
- **60-30-10**: 60% fundo neutro (`Color.canvas`), 30% superfícies e texto (`Color.surface`, primary/secondary), 10% laranja (`Color.brand`) só como acento: botão principal, item selecionado, um ícone de destaque por bloco.
- O tint global do app é neutro (`.tint(.primary)`). Laranja só onde a tela pede.
- **Estados**: verde (`Color.success`) para sucesso (entregue, frete grátis, etapas concluídas), vermelho (`Color.danger`) para erro e cancelado. Laranja = em andamento.
- **Gradiente sutil** no fundo de poucas telas (Início, entrada, cadastro): `AppBackground`, um brilho laranja leve no topo que some no fundo neutro.
- **Cartões** neutros com cantos de 20 pt (`.card()`); ícones de lista dentro de círculos suaves (`IconBadge`).
- Não copiar marca, ícones ou imagens do Revolut: só o conceito.

### O que vimos nas telas reais (Refero e App Store, 13/12/2026)
- **Abertura**: fundo escuro com imagem/gradiente, frases enormes em maiúsculas, barrinhas de progresso no topo (tipo stories) e dois botões lado a lado embaixo: "Entrar" (pílula escura translúcida) e "Criar conta" (pílula branca). No app: `OnboardingView`.
- **Entrar**: título grande à esquerda ("Que bom ver você"), subtítulo cinza, campos cinza preenchidos sem borda, link de ajuda na cor de acento, botão principal em pílula (apagado quando desabilitado), divisor "ou" e, embaixo, pílulas brancas iguais para os outros jeitos de entrar (Google, Apple). Fundo cinza claro liso, sem gradiente.
- **Início**: o número principal (saldo) enorme e centralizado sobre o fundo com gradiente, centavos menores; pílula translúcida embaixo para trocar de conta; atalhos em círculos; cartões translúcidos e blocos pequenos com ícone em círculo. No app (2026-12-13, pedido do Gustavo): topo `ZB` · pílula do endereço · botão da conta (ícone de usuário até ter foto), sobre o banner laranja que some no fundo; carrossel de 3 banners quase 16:9 (`HomeBannerCarousel`, troca a cada 5 s); sem atalhos; categorias em 2x5 com "Todas" na última casa; `PriceText` com centavos menores.
- **Busca** (estilo Spotify): antes de tocar no campo mostra buscas populares em pílulas, "Em alta" e "Navegar por categorias" em cartões de cor chapada com o ícone 3D grande no centro e o nome centralizado embaixo (`CategoryBrowseCard`, cor em `Category.browseColor`). Nada de nome à esquerda com ícone girado no canto: fica com cara de Spotify. Campo focado e vazio: sugestões em lista; digitando: resultados.
- **Conta**: fora da barra de abas; abre pelo botão de usuário no topo da Início. Tela principal só com perfil e menu (ícone em círculo + título + detalhe à direita); cada opção abre a sua subtela (Seus dados, Endereços, Minha loja, Aparência, Servidor, Sobre). Nada de juntar tudo numa tela só.

## Liquid Glass (iOS 26)
- Compilado com o Xcode 26: barras de navegação, abas, toolbars e sheets já ficam de vidro sozinhos.
- Helpers em `Views/BrandButtonStyle.swift`, com fallback para iOS 18: `brandProminentButton()` (vidro proeminente laranja), `glassCapsule()`, `brandGlassCard()`, `bottomBarBackground()` (sem fundo no iOS 26) e `minimizeTabBarOnScroll()`.
- Aba Busca com `role: .search` (fica separada na barra de vidro).
- Vidro só na camada de navegação e controles; conteúdo (listas, cartões de produto) continua sólido.

## Cores e contraste (WCAG)
| Token | Valor | Uso | Contraste |
|---|---|---|---|
| `Color.brand` | #FF4500 | tint, ícones, botões com texto em negrito | 3,4:1 com branco (só texto grande/negrito) |
| `Color.brandText` | #C73600 / escuro #FF6A33 | texto laranja sobre fundo do sistema | 5,3:1 / 7,4:1 |
| `Color.brandDeep` | #C73600 | faixas com texto branco comum | 5,3:1 |

## Espaçamento
Ritmo de 4/8 pt: `Spacing.xs 4`, `sm 8`, `md 16`, `lg 24`, `xl 32`. Raio de cartão `Radius.card 16`.

## Regras de formulário (Gustavo, 13/12/2026)
Valem para toda tela nova:
1. **Formatação em todos os campos** com formato conhecido, enquanto a pessoa digita: celular `(11) 98765-4321`, CEP `01001-000`, UF em maiúsculas, dinheiro `R$ 200,00` (digitado da direita para a esquerda), CPF e datas quando existirem. Use `.mask(_:_:)` (Views/Masks.swift); campo "e-mail ou celular" usa `.emailOrPhone`.
2. **Conteúdo encostado embaixo**: telas de entrada, cadastro e formulários próprios usam `BottomAnchoredScroll`, com título, campos e botão perto do polegar. Telas em `Form` do sistema (endereço, conta) seguem o padrão do iOS.
3. **Código de verificação em 6 caixinhas** (`OTPField`), com `textContentType(.oneTimeCode)`: o iOS sugere o código do SMS ou do e-mail em cima do teclado e, ao completar os 6 dígitos, a tela avança sozinha.

## Checklist antes de cada lote
- [ ] Texto comum ≥ 4,5:1 em claro e escuro; ícones com significado ≥ 3:1
- [ ] Alvos de toque ≥ 44×44 pt e feedback ao tocar (estilos nativos de botão)
- [ ] Dynamic Type até os tamanhos de acessibilidade sem quebrar layout
- [ ] Ícones decorativos ocultos do VoiceOver; elementos agrupados com rótulo claro
- [ ] Navegação com `NavigationStack` + `navigationDestination`; listas com `List`
- [ ] Respeitar Reduzir Movimento em animações
- [ ] Conteúdo não fica atrás da tab bar ou de barras fixas

## Ícones
- Phosphor Icons (MIT) em `Assets.xcassets/Phosphor`, via `PhIcon` e `Label(_:ph:)` (Views/PhosphorIcon.swift). Ícones 3D das categorias continuam.

## Ajustes de 13/12/2026 (lote A)
- **Aba selecionada** na cor da marca com contraste: `.tint(.brandText)` no TabView (#C73600 no claro, #FF6A33 no escuro); o conteúdo das abas segue com `.tint(.primary)`.
- **Preço** (`PriceText`): "R$" bem menor e cinza, número inteiro em destaque, centavos um pouco menores.
- **Foto de produto** com borda cinza bem fina (`Color(.separator)`, 0,5 pt), para o branco não se misturar com o fundo claro.
- **Card de produto** mostra a loja que vende (avatar com iniciais `StoreAvatar` + nome) abaixo do preço.
- **Login social**: Apple no padrão do botão oficial (preto no claro, branco no escuro); Google no padrão dele (fundo branco, borda cinza, "G" oficial de 4 cores, asset `google-g`).
- **Início**: categorias, "Peça de novo" (após o 1º pedido entregue), "Para o seu projeto" (tarefas de casa que levam à categoria), "Destaques", "Até R$ 20". "Lojas perto de você" entra no fim, com o marketplace.
- **Puxar para atualizar** em toda tela que atualiza (Início, categoria, Pedidos, Minha loja). Na Início o indicador é próprio (branco sobre o laranja), porque o nativo some atrás do banner.
- **Snack bar** (`SnackbarCenter`, `snackbar.show(texto, tone:)`) para avisos curtos: verde sucesso, vermelho erro, com ação opcional ("Ver carrinho").
- **Busca em listas grandes**: toda lista longa tem campo de busca (ex.: dentro de uma categoria).
- **Servidor**: opções prontas para tocar e botão Conectar embaixo; "Outro endereço" só para testes.

## Marketplace (13/12/2026, decisão do Gustavo)
- Várias lojas; **um carrinho é de uma loja só**. Ao adicionar de outra loja, o app pergunta "Começar um carrinho novo?" (limpar e adicionar, ou manter).
- **Lojas perto de você**: última seção da Início, todas as lojas por distância (`GET /v1/stores?scope=all`), 20 por vez, carregando ao chegar no fim. Linha: avatar na cor da loja, nome, bairro · distância, prazo · taxa (ou "Fechada agora"/"Não entrega no seu endereço").
- **Tela de loja** (`StoreView`): capa com gradiente na cor da loja, avatar, prazo, taxa e mínimo, busca e filtros de categoria; produtos carregados aos poucos (30 por página).
- Card e detalhe do produto mostram a loja que vende; no detalhe, tocar na loja abre a tela dela.

## Endereço com mapa (lote B, 13/12/2026)
- Novo endereço = mapa em tela cheia + painel arredondado embaixo (conteúdo ancorado embaixo).
- Começa pelo mínimo: CEP (ViaCEP) ou "Usar minha localização". O endereço só aparece depois disso.
- Pino fixo no centro; a pessoa arrasta o mapa. Quando o mapa para, rua, bairro, cidade e CEP vêm do ponto do pino (busca com atraso de 0,4 s, porque o iPhone limita essas buscas). O número digitado não é sobrescrito.
- Tipo de local em segmentos; "Outro" pede um apelido (vira o rótulo do endereço). Quem recebe: "Eu" ou "Outra pessoa" (nome e celular).

## Internet fraca e sem internet (lote rede, 2026-12-16)

Público C e D: plano de dados pequeno, 3G/4G fraco, Wi-Fi que cai, celular simples.

- `NetworkMonitor` (no ambiente) diz se há internet, se o Modo de Pouco Dados está ligado e se a rede é cara.
- Sem internet: aviso fixo escuro acima da barra de abas ("Sem internet. Mostrando o que já foi carregado."). Quando volta: snackbar verde "Internet de volta" e o que falhou recarrega sozinho.
- `APIClient.session`: tempo de resposta de 15 s (avisar cedo é melhor que travar), cache HTTP de 64 MB.
- Leituras (GET) tentam de novo sozinhas até 2 vezes (0,7 s e 2 s) quando a rede falha ou o servidor responde 408/429/5xx. Escritas nunca repetem sozinhas (sem pedido duplicado).
- Erros com texto claro: sem internet, internet lenta, servidor fora. Tarefa cancelada (saiu da tela) não mostra erro.
- Tela inteira falhou: `ErrorStateView` (ícone, motivo, "Tentar de novo"). Parte da tela falhou: `InlineErrorCard`.
- Lista paginada que falha no meio não tenta sozinha sem parar: mostra "Tentar de novo" no fim e continua da mesma página.

## Fotos (lote imagens, 2026-12-16)

- Toda foto da internet passa pelo `ImagePipeline` (view `RemoteImage`), nunca `AsyncImage`.
- A foto é reduzida ao tamanho em que aparece (pontos × escala da tela) com ImageIO, fora da thread principal.
- Cache em memória (48 MB, fotos já reduzidas) e em disco (original, até 150 MB, apaga as menos usadas).
- Pedidos repetidos da mesma foto viram um só download. Sem internet, o que já foi visto continua aparecendo.
- Foto escolhida da galeria é reduzida para 1600 px antes de processar.

## Catálogo salvo no aparelho (lote catálogo offline, 2026-12-16)

- Cada carga boa do servidor grava o catálogo (loja, categorias, produtos, 20 primeiras lojas perto) em Application Support/catalog-cache.json, por servidor + endereço.
- Ao abrir o app (ou trocar de endereço), o catálogo salvo aparece na hora e o servidor atualiza por trás.
- Se a atualização falhar, o catálogo salvo continua e o cartão diz: "<motivo> Mostrando o catálogo salvo de hoje às 14:05."
- Sem catálogo salvo e sem internet: tela de falha inteira com "Tentar de novo". Com servidor ligado, nunca aparece o catálogo de teste no lugar.
- Lista de lojas perto só é trocada quando a primeira página nova chega.

## Escala (lote escala, 2026-12-16)

- O app nunca baixa o catálogo inteiro. A Início pede só 2 páginas (60 produtos) ao mesmo tempo, para as seções.
- Categoria, busca e loja usam `ProductResultsList`/`StoreCatalogModel`: 30 por página, a próxima é pedida 5 itens antes do fim, busca espera 300 ms depois da última tecla e o filtro é feito no servidor (`q`, `category`).
- Resposta de uma busca antiga que chega atrasada é descartada (contador de geração). Ao atualizar, a lista antiga fica até a nova chegar.
- Busca por foto com servidor: no máximo 14 termos, 4 buscas por vez.
- A grade da Início mostra todas as categorias do app; categoria sem produto mostra tela vazia própria.

## Estados de carregamento e vazios (lote estados, 2026-12-16)

- Primeira carga de lista mostra esqueleto (`ProductRowsSkeleton`, `ProductCardsSkeleton`, `HomeSkeleton`) em vez de spinner solto: a tela não pula quando o conteúdo chega. Brilho para quando "Reduzir movimento" está ligado.
- Spinner pequeno só para "carregando mais" no fim de lista ou dentro de botão.
- Toda tela vazia diz o que aconteceu e o que fazer: carrinho vazio e nenhum pedido têm "Ver produtos"; categoria sem produto diz o nome da loja; sem lojas perto oferece "Trocar endereço".
- Carrossel da Início não troca sozinho com "Reduzir movimento" ou Modo de Pouca Energia.

## Pedido seguro em internet ruim (lote pedido seguro, 2026-12-16)

- Sem internet, o botão do checkout fica desligado com "Sem internet para pedir". Durante o envio, desligado com spinner (sem toque duplo).
- POST /v1/orders nunca é repetido sozinho. Se a conexão cair no envio, o app confere em GET /v1/orders se há pedido novo da mesma loja com os mesmos itens (produto e quantidade): achou, segue como pedido feito; não achou, avisa que o pedido não foi feito e pode tentar de novo.
- Se nem a conferência funcionar, o botão vira "Conferir pedido" e o próximo toque só confere (nunca reenvia às cegas).
- Ideal no futuro (backend): chave de idempotência no POST /v1/orders.

## Tela do produto (lote produto, 2026-12-17)

- Foto em largura total colada no topo (atrás da barra de status), fundo branco e a foto inteira visível (sem cortar o produto). Estica ao puxar para baixo e sobe na metade da velocidade ao rolar.
- O conteúdo vem numa folha que sobe 28 pt por cima da foto, com cantos de cima curvos (raio 28) e sombra leve.
- Barra de navegação transparente sobre a foto (voltar e compartilhar). O nome aparece nela, com fundo, só depois que o título da folha sai da tela.
- Ordem: categoria, nome, preço por unidade com "N no carrinho" em verde, cartão da loja (prazo e frete, abre a loja), "Sobre o produto" com "Ler mais", "Combina com" (mesma categoria e loja, já carregados).
- Barra fixa embaixo: quantidade + "Adicionar · total" (total anima ao mudar).

## Foto da loja (regra do Gustavo, 2026-12-17)

- Toda loja aparece sempre com imagem: listas, tela da loja, cartão da loja no produto, card de produto, carrinho. Sempre por `StoreAvatar(store:size:)`.
- Com foto/logo da API (`logo_url` ou `logo_key` servido em /img/<chave>): a foto em círculo, pelo ImagePipeline.
- Sem foto, carregando ou com falha: logo desenhado com a cor da loja em degradê e as iniciais em Bricolage (com ícone de loja a partir de 44 pt). Sem cor na API, a cor vem do nome, de uma paleta sóbria sem o laranja da marca. Nunca círculo cinza.
