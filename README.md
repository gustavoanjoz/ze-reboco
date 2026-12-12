# Zé Reboco

App de delivery rápido de materiais de construção (itens pequenos), começando pelo iOS nativo em SwiftUI.

- Cor principal: `#FF4500`
- Regra do projeto: 100% gratuito, sem custos (backend futuro na Cloudflare, plano free).

## Roadmap (um PR por lote)

1. Base do projeto Xcode, tema laranja e navegação por abas
2. Catálogo por categoria e tela de produto (dados de exemplo)
3. Busca
4. Carrinho
5. Checkout e acompanhamento do pedido
6. Endereço e conta (endereços salvos com busca de CEP, perfil, dados guardados no aparelho)
7. Integração com o backend na Cloudflare (servidor configurável na aba Conta; sem servidor, modo offline)
8. Tipografia: Bricolage Grotesque (destaques) e Inter (texto)
9. Minha loja: o lojista vê os pedidos e avança o status (aceitar, separar, saiu para entrega, entregue)

## Testar um pedido de ponta a ponta

Com o login em modo de teste no servidor (o código aparece na tela):

1. Aba Conta > Servidor: cole a URL da API (sem `/v1`).
2. Entre com qualquer e-mail, cadastre um endereço até 6 km da Praça da Sé (SP) e faça um pedido de pelo menos R$ 20.
3. Saia e entre com `lojista@example.com` (conta de lojista do seed). Aparece **Minha loja** na aba Conta.
4. Aceite e avance o pedido. Ao entrar de novo com o e-mail do cliente, a aba Pedidos mostra o status novo.

## Testar no iPhone (sem Mac)

Cada PR é compilado no GitHub Actions (Mac grátis em repositório público), que gera um `.ipa` sem assinatura.
Para instalar pelo Windows com o Sideloadly, siga [docs/INSTALAR-NO-IPHONE.md](docs/INSTALAR-NO-IPHONE.md).

## Como rodar no Mac

Requer **Xcode 16 ou mais novo** (o projeto usa pastas sincronizadas) e iOS 18+ no simulador.

1. Abra `ZeReboco.xcodeproj`.
2. Em *Signing & Capabilities*, escolha seu time (uma Apple ID gratuita basta para o simulador).
3. Escolha um simulador de iPhone e rode (⌘R).

Arquivos novos colocados em `ZeReboco/` entram no projeto automaticamente.
