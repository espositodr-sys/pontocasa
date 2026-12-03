# PontoCasa

Controle eletrônico de jornada do trabalho doméstico para iPhone e iPad, feito em Swift e SwiftUI.
Funciona offline, sem anúncios e sem serviços pagos. Os dados ficam só no aparelho.

> **Estado atual: passo 2 (cálculos).** Já funciona: cadastro do empregador, da empregada e da jornada contratual
> (com versões e data de vigência), tela de ponto com relógio, 4 botões e PIN, registros encadeados por hash
> (não podem ser apagados nem alterados pelo app), alertas de alteração de relógio e fuso, histórico,
> verificação de integridade, auditoria, **resumo de horas do mês** (extras diárias e semanais, atrasos, noturno,
> domingos e feriados, intervalo, compensação), **ocorrências** (férias, folgas, faltas, atestados) e **feriados**.
> Regras em [docs/REGRAS_DE_CALCULO.md](docs/REGRAS_DE_CALCULO.md).
> **Ainda não:** ajustes justificados de marcação, calendário visual, fechamento do mês e folha em PDF (passo 3).

## Como instalar no iPad ou iPhone (conta Apple gratuita)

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
porque isso apaga os registros.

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
| `docs/LIMITACOES.md` | Limitações técnicas e jurídicas |
| `docs/REGRAS_DE_CALCULO.md` | Como as horas são apuradas |
| `.github/workflows/ci.yml` | Testes no Linux e compilação do app no macOS a cada envio |

Rodar os testes do núcleo no Mac: `swift test --package-path PontoCasaCore`.

## Aviso

Este app ajuda a registrar e organizar a jornada, mas **não garante conformidade jurídica**.
Valide a folha de ponto e as regras de cálculo com a sua contabilidade ou com um advogado trabalhista.
