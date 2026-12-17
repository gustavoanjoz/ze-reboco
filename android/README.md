# Zé Reboco para Android (nativo)

App Android nativo em **Kotlin + Jetpack Compose + Material Design 3** (pedido do Gustavo: M3 comum,
M3 Expressive só se algum caso pedir). Mesmo repositório do app iOS (SwiftUI, na raiz) e do backend
(`backend/`). Telas e fluxos seguem o app React Native (`mobile/`, PR 33), que tem paridade com o iOS.

## Público e prioridades

Classes C e D: aparelhos baratos (1 a 3 GB de RAM, Android 7+), internet fraca, cara ou ausente.
Por isso a ordem de prioridade é **desempenho e infraestrutura** antes de detalhe visual:

- **Offline primeiro**: tudo o que já foi baixado abre na hora, sem internet (Room).
- **Pouco dado**: listas paginadas (20 lojas / 30 produtos por vez), cache de respostas e de fotos,
  nada de baixar o catálogo inteiro.
- **Pouca memória**: páginas antigas saem da memória (`PagingConfig.maxSize`), fotos decodificadas no
  tamanho em que aparecem, RGB_565 e cache menor em aparelho de entrada (`DeviceProfile`).
- **Rede ruim tratada como caso normal**: aviso de sem internet/conexão lenta, "Tentar de novo",
  repetição automática de leituras e nova tentativa sozinha quando a internet volta.

## Como compilar

Não precisa de Android Studio para testar: o GitHub Actions gera o APK a cada push
(`.github/workflows/android-native-build.yml`), roda os testes e o lint, e atualiza a pré-release
**android-nativo-teste** (aba Releases). O APK é assinado com a chave de testes (`keystore/`), então
cada build instala por cima do anterior.

No PC (com o Android SDK):

```bash
cd android
./gradlew testDebugUnitTest      # testes de unidade
./gradlew lintRelease            # lint
./gradlew installDebug           # instala no emulador aberto (AVD ZeReboco)
./gradlew assembleRelease        # APK com R8 em app/build/outputs/apk/release
```

Identificador: `com.zereboco.app.nativo` (o `.debug` no build de depuração), para conviver com o APK
do React Native (`com.zereboco.app`) no mesmo aparelho. Trocar para `com.zereboco.app` quando o
nativo substituir o RN.

## Arquitetura

Um módulo (`app`), separado por pacotes. Dá para virar módulos Gradle (`core:*`, `feature:*`) sem
reescrever, quando o tempo de build pedir.

```
core/model        modelos imutáveis (Store, Product, Category, GeoPoint)
core/network      Retrofit + OkHttp (um cliente só), DTOs, erros (AppError), retry, servidor, rede do aparelho
core/database     Room: cache do catálogo por lista (list_key + position) e estado de cada lista
core/data         repositórios: o banco é a fonte única; a rede só preenche o banco (RemoteMediator)
core/session      sessão (token + cópia do perfil) no DataStore "sessao", fora do backup
core/device       perfil do aparelho (pouca RAM)
core/di           Hilt
designsystem      tema M3 (cores, Inter + Bricolage, formas), ícones Phosphor, componentes
ui/*              telas (Compose) e ViewModels
```

Versões em `gradle/libs.versions.toml`: AGP 9.5 (Kotlin embutido), Kotlin 2.4, Compose BOM 2026.12,
Room 2.8, Paging 3.5, Navigation 2.10 (rotas com tipo), Hilt 2.61, OkHttp 5, Retrofit 3, Coil 3,
kotlinx.serialization. minSdk 24, targetSdk 36.

### Cache offline (Room + Paging)

- Cada lista paginada tem uma chave: `nearby:<lat>,<lng>` (lojas perto do ponto, ~110 m de precisão),
  `products:<loja>`, `products:<loja>|c=<categoria>`, `products:<loja>|q=<busca>`.
- `OffsetRemoteMediator` busca as páginas pelo contrato da API (`offset`/`next_offset`) e grava numa
  transação. Atualizar troca a lista só quando a página nova chegou: um erro nunca esvazia a tela.
- Lista atualizada há pouco abre sem ir ao servidor (lojas 10 min, produtos 15 min, busca 5 min);
  puxar para atualizar sempre vai.
- `CacheJanitor` apaga listas sem uso há 7 dias, a cada abertura.
- Esquemas do banco versionados em `app/schemas`. Hoje o banco é só cache (migração destrutiva
  permitida). **Quando carrinho e endereços vierem para o Room, toda mudança precisa de migração.**

### Rede

- Tempos para 3G fraco: conectar 15 s, resposta parada 20 s, pedido inteiro 45 s.
- `RetryInterceptor`: repete só GET/HEAD (falha de rede, 502/503/504), até 2 vezes, espera crescente
  e aleatória. Nunca repete POST (pedido duplicado é pior que erro).
- `AppError` separa **sem internet**, **conexão lenta** e **erro do servidor** (mensagens em português,
  as mesmas do iOS e do RN). Campos novos da API são ignorados e todo opcional tem padrão.
- `ConnectivityMonitor` (sem gastar bateria): online, lenta (< 1,5 Mbps estimados), dados móveis e
  Economia de dados do Android.
- Servidor em Conta > Servidor (Nuvem ou emulador `10.0.2.2:8787`); HTTP só para o servidor local.
  Trocar de servidor apaga o cache e sai da conta.

### Conta e sessão

- `AuthInterceptor` põe o `Bearer` só nos pedidos para a API (host provisório), nunca nas fotos de
  CDN que usam o mesmo cliente. 401 fora de `/auth/` = sessão vencida: o app sai da conta sozinho.
- O token fica em memória depois de entrar, então o pedido seguinte já sai autenticado.
- O perfil fica guardado com a sessão: a Conta abre sem internet e atualiza quando dá.
- Campos booleanos que o D1 devolve como 1/0 passam por `FlexibleBooleanSerializer`.
- Entrar: "Continuar com" (Google e Apple reservados) → e-mail ou celular → senha. Conta que não
  existe (ou sem senha) vai para o cadastro: contato → e-mail → código de 6 caixas no e-mail
  (preenchimento automático do Android, avança sozinho, reenviar após 30 s) → nome → celular/senha.
- Etapas e campos sobrevivem ao Android fechar o app no meio (SavedStateHandle); a senha não.
- Teste: `admin` / `123456` entra em admin@example.com (`Contact.testAdmin`). Apagar antes de clientes.

### Pedidos (regras de segurança)

- O total, a entrega e o prazo vêm sempre da cotação do servidor (`POST /v1/orders/quote`); o
  botão "Fazer pedido" só libera com a cotação em mãos e sem `problems`.
- `POST /v1/orders` nunca é repetido sozinho. Se a conexão cair no meio do envio, o app procura em
  `GET /v1/orders` um pedido da mesma loja, com o mesmo total, criado agora; achou = sucesso. Sem
  conseguir conferir, a tela pede "Conferir se o pedido chegou" em vez de deixar pedir de novo.
- Lista e detalhes ficam em `files/pedidos.json` (some ao sair da conta): Pedidos abre sem internet.
- Ao vivo: WebSocket `/v1/orders/:id/live` (ping a cada 25 s) só com a tela aberta e o pedido em
  andamento; se cair, consulta a cada 15 s e tenta o WebSocket de novo.

### Estados de tela (regra para toda lista)

| Situação | O que aparece |
| --- | --- |
| Primeira carga | esqueletos (pulsam só na camada gráfica, sem recompor) |
| Erro sem nada salvo | mensagem certa (sem internet / lenta / servidor) + Tentar de novo |
| Erro com dados salvos | dados salvos + aviso "Mostrando o que foi salvo" + Tentar de novo |
| Lista vazia | o que aconteceu e o que fazer (ex.: "Nenhuma loja por perto ainda") |
| Carregando mais | rodapé com indicador; erro no rodapé com Tentar de novo |
| Sem internet / lenta | faixa cinza acima da barra de abas (não é culpa da pessoa: sem vermelho) |
| Internet voltou | a tela tenta de novo sozinha |

### Desempenho

- R8 completo + remoção de recursos sem uso; só traduções pt (`localeFilters`).
- Ícones como vetores do Android (só os usados), sem biblioteca de ícones.
- Ícones 3D de categoria em WebP.
- Itens de lista com `key` e `contentType` (reaproveitamento), modelos `@Immutable`.
- Baseline Profile próprio (lote 9) + `profileinstaller`: abertura e rolagem já compiladas na
  instalação, sem depender do Google Play.
- Debug: StrictMode (disco/rede na thread principal) e LeakCanary (vazamento de memória).

## Lotes

1. **Base e infraestrutura** (PR 40): tema, fontes, ícones, rede, cache offline, estados de tela,
   Início (categorias + lojas perto), loja (vitrine paginada), categoria, todas as categorias.
2. **Produto e carrinho** (PR 41): detalhe do produto, carrinho de uma loja por vez no Room
   (`usuario.db`, sem migração destrutiva), vitrines da Início.
3. **Busca** (PR 42): servidor com sinônimos, recentes, populares, reserva sem internet.
4. **Conta** (PR 43): entrar, cadastro, sessão, Seus dados, Conta em menu com subtelas.
5. **Endereço** (PR 44): CEP (ViaCEP), localização do aparelho, mapa (OpenStreetMap); Início usa o endereço.
6. **Checkout e pedidos** (PR 45): cotação do servidor, pagamento na entrega, substituição, envio
   seguro, lista e detalhe guardados no aparelho, acompanhamento ao vivo, cancelar e avaliar.
7. **Minha loja** (PR 46): para contas com papel `merchant`, Conta > Minha loja lista os pedidos da
   loja (atualiza a cada 30 s só com a tela aberta), abre e fecha a loja e dá o próximo passo
   (aceitar, separar, saiu, entregue). Recusar e cancelar pedem confirmação; os botões seguem as
   mesmas regras de `TRANSITIONS` do servidor, que confere de novo (409 vira "Atualize a lista").
   A loja abre o detalhe do pedido sem avaliar nem cancelar como cliente.

8. **Foto de perfil** (PR 47): toque no avatar da Conta abre o seletor de fotos do sistema (sem
   pedir permissão de galeria). A foto é cortada no centro, reduzida para 384 px e girada pelo
   EXIF antes de subir (`PUT /v1/me/avatar`): de 3-12 MB vira ~30-60 KB, sobe rápido em 3G. Fica
   guardada em `files/foto` com a versão (`avatar_updated_at`) no nome: aparece sem internet na
   Conta e na Início, e só é baixada de novo quando muda em outro aparelho. Some ao sair da conta.

9. **Perfil de inicialização** (este): módulo `baselineprofile` abre o app num emulador e percorre
   Início, rolagem, produto e Busca, gravando o código usado. O perfil fica versionado em
   `app/src/release/generated/baselineProfiles/` e vai dentro do APK: o Android compila esse
   código na instalação (sem esperar o aparelho "aprender"), e o R8 põe as classes da abertura
   juntas no dex. Para gerar de novo depois de mudar telas: Actions > Android nativo > Run
   workflow, ou `[perfil]` na mensagem do commit; o job `perfil` imprime os arquivos no log.

Depois: busca por foto.
