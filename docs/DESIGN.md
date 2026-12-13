# Design do Zé Reboco

Referência: skill [ui-ux-pro-max](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill), adaptada ao iOS.
Onde a skill fala de web (hover, cursor, breakpoints, Google Fonts), valem as diretrizes da Apple.

## Direção visual
- Estilo **minimalista/funcional**: fundo do sistema, muito espaço em branco, hierarquia por tipografia.
- Paleta "cinza industrial + laranja de segurança": tons neutros do sistema e o laranja da marca como destaque.
- Tipografia (pedido do Gustavo, 12/12/2026), sempre com Dynamic Type (`relativeTo:`), nada de tamanho fixo em texto:
  - **Bricolage Grotesque** (`Font.brand`): marca e destaques. Títulos da barra de navegação, títulos de seção, nome do produto na tela de detalhe, faixa de entrega.
  - **Inter** (`Font.inter`): texto normal. Nome do item no card, preços, listas, formulários, botões. É a fonte padrão do app (aplicada na raiz).
  - Arquivos em `ZeReboco/Fonts`: instâncias estáticas (Inter 400/500/600/700, Bricolage 600/700/800) das fontes variáveis do Google Fonts, só com caracteres latinos. Licença OFL em `docs/licencas/`.
  - Registradas em tempo de execução (`AppFonts.register()`), sem precisar de `UIAppFonts` no Info.plist.
  - Ícones (SF Symbols) continuam com a fonte do sistema.
- Ícones: SF Symbols na interface (variante `.fill` para produtos e abas; contorno para metadados).
- Categorias: ilustração 3D (`categoria-<id>` no Assets.xcassets, PNG com transparência, 120 px @2x e 180 px @3x, Render As: Original) sobre quadrado laranja a 10%, desenhada por `CategoryIcon`. Sem o asset, volta o SF Symbol. Os PNGs atuais são provisórios (Microsoft Fluent Emoji 3D, MIT, `docs/licencas/FluentEmoji-MIT.txt`); os definitivos virão do Nano Banana com o mesmo nome de arquivo. Nunca sobre vidro.

## Tema
- Por decisão do Gustavo (12/12/2026), o app fica **sempre claro**: `INFOPLIST_KEY_UIUserInterfaceStyle = Light` nas configurações do target.
- O modo escuro continua pronto (cores do catálogo de assets têm variante escura). Para ativar, basta remover essa linha do `project.pbxproj` (Debug e Release).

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
