# PontoCasa

Controle eletrônico de jornada do trabalho doméstico para iPhone e iPad, feito em Swift e SwiftUI.
Funciona offline, sem anúncios e sem serviços pagos. Os dados ficam só no aparelho.

> **Estado atual: MVP completo (passo 4).** Já funciona: cadastro, tela de ponto com PIN,
> registros encadeados por hash (não podem ser apagados nem alterados pelo app), alertas de relógio, resumo de horas
> do mês (regras em [docs/REGRAS_DE_CALCULO.md](docs/REGRAS_DE_CALCULO.md)), ocorrências, feriados,
> **calendário com ajustes justificados** (inclusão, correção e desconsideração, sempre vinculados ao original e com
> ciência da empregada por PIN), **folha mensal em PDF** (A4 paisagem, assinatura diária, resumo, declaração,
> número de relatório e versão) e **CSV**, compartilháveis por AirPrint, Arquivos, WhatsApp ou e-mail,
> **fechamento do mês** com retificação em nova versão, **folha preliminar automática** e **consulta da empregada**.
> **backup** completo para fora do aparelho, **restauração** num iPad novo e **manual de uso**
> ([docs/MANUAL.md](docs/MANUAL.md), também dentro do app).

## Como usar no iPad pelo Swift Playgrounds (sem Mac)

O app gratuito **Swift Playground** da Apple roda o PontoCasa direto no iPad, sem Mac, sem Xcode e sem
reinstalar a cada 7 dias. O PontoCasa abre de dentro do Playgrounds.

1. No iPad, instale o **Swift Playground** pela App Store.
2. Baixe `PontoCasa.swiftpm` (a pasta `playgrounds/PontoCasa.swiftpm` deste repositório, ou o arquivo
   `PontoCasa.zip` que o Claude enviou) e salve no app **Arquivos**. Toque no .zip para descompactar.
3. Toque em **PontoCasa**: ele abre no Playgrounds. Toque em ▶︎ para executar.
4. Para deixar o iPad só no PontoCasa, use o **Acesso Guiado** com o app aberto em tela cheia.

Cuidados: **não apague o projeto PontoCasa no Playgrounds**, porque os dados do app podem ir junto, e não
altere o código. Faça o backup toda semana (Administração > Backup e restauração).

## Como instalar no iPad com o Sideloadly (sem Xcode)

Você precisa de um Mac (ou PC com Windows), de um cabo para ligar o iPad e de um Apple ID gratuito.
Não precisa do Xcode.

1. **Baixe o app pronto.** Nesta página do GitHub, abra **Releases > PontoCasa (mais recente)** e baixe
   `PontoCasa.ipa`. Ele é gerado automaticamente a cada nova versão.
2. **Instale o Sideloadly** (gratuito) a partir do site oficial, [sideloadly.io](https://sideloadly.io).
3. **Prepare o iPad.** Ligue-o ao Mac pelo cabo, desbloqueie e toque em **Confiar**.
4. **Instale.** Abra o Sideloadly, arraste `PontoCasa.ipa` para a janela, escolha o iPad, digite o Apple ID e
   clique em **Start**. Ele pede a senha do Apple ID e o código de verificação de dois fatores.
5. **No iPad, na primeira vez:** ative **Ajustes > Privacidade e Segurança > Modo de Desenvolvedor** (o iPad reinicia)
   e autorize o seu Apple ID em **Ajustes > Geral > VPN e Gerenciamento de Dispositivos > Confiar**.

**A cada 7 dias**, repita o passo 4 com o mesmo arquivo (ou com a versão mais nova). Os dados continuam no iPad.
Use **sempre o mesmo Apple ID** e não marque a opção de trocar o *bundle ID*: senão o Sideloadly instala uma
segunda cópia do app, vazia. Aproveite para fazer o backup (Administração > Backup e restauração).

> O Sideloadly é um programa de terceiros e recebe a senha do Apple ID para assinar o app. Por segurança,
> você pode criar um Apple ID gratuito só para isso.

## Como instalar pelo Xcode (alternativa)

Você precisa de um Mac com o **Xcode** (gratuito na App Store do Mac) e de um cabo para ligar o iPad ao Mac.

1. **Baixe o código.** Nesta página do GitHub, clique em **Code > Download ZIP** e descompacte a pasta.
   (Se preferir, use o GitHub Desktop para clonar o repositório e receber as atualizações com um clique.)
2. **Abra o projeto.** Dê dois cliques em `PontoCasa.xcodeproj`. Na primeira vez, o Xcode pode pedir para instalar
   componentes adicionais: aceite.
3. **Entre com seu Apple ID no Xcode.** Menu **Xcode > Settings > Accounts**, botão **+**, **Apple ID**.
4. **Escolha a equipe de assinatura.** Na barra lateral, clique no projeto **PontoCasa**, depois no alvo
   **PontoCasa**, aba **Signing & Capabilities**. Em **Team**, escolha *"Seu Nome (Personal Team)"*.
   Se aparecer erro de *bundle identifier*, troque o final de `io.github.espositodr-sys.pontocasa` por algo só seu
   (por exemplo `...pontocasa2`).
5. **Prepare o iPad.** Ligue-o ao Mac pelo cabo, desbloqueie e toque em **Confiar**. No iPad, ative
   **Ajustes > Privacidade e Segurança > Modo de Desenvolvedor** (o iPad reinicia).
6. **Instale.** No topo do Xcode, escolha o seu iPad como destino e clique no botão ▶︎ (Run).
7. **Autorize o desenvolvedor no iPad.** Na primeira vez: **Ajustes > Geral > VPN e Gerenciamento de Dispositivos**,
   toque no seu Apple ID e em **Confiar**. Depois abra o PontoCasa.

### A cada 7 dias

Com a conta gratuita da Apple, o app instalado deixa de abrir depois de 7 dias. **Os dados não se perdem**:
basta ligar o iPad no Mac, abrir o projeto no Xcode e clicar em ▶︎ de novo. Não apague o app do iPad,
porque isso apaga os registros. Aproveite e faça o **backup** (Administração > Backup e restauração).

## Uso mensal

1. Durante o mês, a empregada marca o ponto no iPad com o PIN.
2. Se faltar ou houver marcação errada: **Administração > Calendário e ajustes**, toque no dia e inclua, corrija ou
   desconsidere a marcação, sempre com justificativa. Depois, entregue o iPad para a empregada em
   **Ciência da empregada nos ajustes**.
3. Na primeira abertura do mês seguinte, o app gera a **folha preliminar** do mês anterior.
4. Em **Fechamento e folha de ponto**, confira as pendências, veja a prévia e toque em **Fechar mês**.
5. Imprima (AirPrint) e colha as assinaturas, ou envie o PDF e o CSV para a contabilidade.
6. Faça o **backup** e guarde fora do iPad (Administração > Backup e restauração).
7. Precisa corrigir um mês fechado? Use **Abrir retificação**: a versão anterior é mantida e o novo fechamento gera a versão seguinte.

## Recomendações de uso

- Mantenha **Ajustes > Geral > Data e Hora > Definir Automaticamente** ativado.
- Configure um **código de acesso** no iPad: ele protege a área administrativa (Face ID, Touch ID ou código).
- Para deixar o iPad só no PontoCasa, use o **Acesso Guiado** (Ajustes > Acessibilidade > Acesso Guiado).
- Deixe o iPad na tomada. A tela fica sempre acesa com o app aberto.

## Estrutura

| Pasta | O que tem |
| --- | --- |
| `PontoCasa/` | App SwiftUI (telas, banco local SwiftData, Keychain, monitores de rede e relógio) |
| `PontoCasaCore/` | Regras em Swift puro, com testes automatizados (cálculo da jornada, feriados, hash, PIN, CPF, relógio, contrato) |
| `docs/MANUAL.md` | Manual de uso (empregada e empregador) |
| `docs/LIMITACOES.md` | Limitações técnicas e jurídicas |
| `docs/REGRAS_DE_CALCULO.md` | Como as horas são apuradas |
| `.github/workflows/ci.yml` | Testes no Linux e compilação do app no macOS a cada envio |

Rodar os testes do núcleo no Mac: `swift test --package-path PontoCasaCore`.

## Aviso

Este app ajuda a registrar e organizar a jornada, mas **não garante conformidade jurídica**.
Valide a folha de ponto e as regras de cálculo com a sua contabilidade ou com um advogado trabalhista.
