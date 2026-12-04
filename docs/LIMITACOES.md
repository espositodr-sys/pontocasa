# Limitações técnicas e jurídicas

Versão final do MVP (passo 4). Um resumo também aparece no app, em **Configurações > Limitações e cuidados**.

O PontoCasa **não declara conformidade jurídica absoluta**. Ele ajuda a manter um registro idôneo e organizado,
mas a validação final é da contabilidade ou de um advogado trabalhista.

## Técnicas (iOS/iPadOS)

| Limitação | Como o PontoCasa lida com ela |
| --- | --- |
| **Instalação sem App Store.** Com Apple ID gratuito, o app expira em 7 dias. iCloud e TestFlight exigem a conta paga (US$ 99/ano). | Reinstalar pelo Sideloadly ou pelo Xcode a cada 7 dias (os dados permanecem). Sem iCloud: backup manual para fora do aparelho (veja abaixo). |
| **Nome da rede Wi-Fi (SSID).** O iOS só informa com permissão de localização e a capacidade "Access WiFi Information", que pode não estar disponível na conta gratuita, e às vezes devolve vazio. | O app registra apenas o *tipo* de conexão (Wi-Fi, dados móveis, sem conexão). É um dado complementar: nunca bloqueia a marcação nem prova presença. |
| **Alteração do relógio do aparelho.** O app não consegue impedir. | Compara o relógio do aparelho com um relógio interno que não pode ser ajustado e com a hora de um servidor na internet. Diferenças acima de 2 minutos geram alerta e ficam marcadas no registro. O horário registrado nunca é corrigido em silêncio. Com o app fechado, só a conferência com a internet detecta a diferença. |
| **Imutabilidade total.** Quem tem o aparelho pode apagar o app e os dados. | Nenhuma tela altera ou apaga marcações. Cada registro é encadeado por hash SHA-256 ao anterior, então alterações, exclusões ou inserções por fora do app ficam evidentes na verificação de integridade. A prova principal continua sendo a folha impressa e assinada. |
| **Execução em segundo plano.** O iOS não garante que um app rode sozinho em data marcada. | A folha preliminar do mês anterior é gerada quando o app é aberto ou volta ao primeiro plano depois da virada do mês, ou na primeira marcação do novo mês. A prévia também pode ser gerada a qualquer momento em *Fechamento e folha de ponto*. |
| **Assinatura eletrônica.** A ciência da empregada nos ajustes é confirmada com o PIN dela, o que não equivale a uma assinatura digital certificada. | A folha impressa e assinada à mão continua sendo o documento principal. |
| **Modo quiosque.** Travar o iPad em um único app por programação exige gerenciamento corporativo (MDM). | Usar o Acesso Guiado do próprio iPad. |
| **Dados só no aparelho.** Sem iCloud, nada sai do iPad sozinho. Se o iPad for perdido, roubado, quebrar ou o app for apagado, os dados se perdem. | Backup completo em um arquivo, enviado pelo empregador para fora do aparelho (Arquivos, iCloud Drive, Google Drive, pendrive, AirDrop ou e-mail). O app lembra quando o último backup externo tem mais de 7 dias. Também grava uma cópia automática por dia dentro do aparelho (guarda as 14 últimas), que protege contra erros no app mas não contra a perda do aparelho. |
| **Backup automático para fora do aparelho.** Sem iCloud e sem servidor, o iOS não permite que o app envie arquivos sozinho para outro lugar. | O envio é sempre feito pelo empregador, pela folha de compartilhamento do iOS. |
| **Proteção do arquivo de backup.** O arquivo não é criptografado: tem nomes, CPF, endereço e horários. | Guardar em local protegido (conta com senha, pendrive guardado). Dentro do aparelho, o arquivo usa a proteção de dados do iOS (só pode ser lido depois do primeiro desbloqueio). |
| **Autenticidade do backup.** O código de conferência (SHA-256) detecta arquivo corrompido ou alterado por engano, mas não é assinatura digital: alguém com conhecimento técnico pode alterar o arquivo e recalcular o código. | Na restauração, todas as marcações são conferidas pela cadeia de hashes; inconsistências ficam registradas como alerta na auditoria. A folha assinada continua sendo a prova principal. |
| **Restauração.** Restaurar por cima de dados existentes poderia apagar ou misturar registros. | A restauração só é aceita num app sem dados (recém-instalado). Os registros mantêm identificadores e hashes originais, e a restauração fica anotada na auditoria. |
| **Apagar tudo e recomeçar.** Existe uma opção para apagar todos os dados depois de testes, o que contraria a ideia de nunca apagar registros. | Fica protegida por Face ID/código e pela digitação de APAGAR, e o app grava um backup completo antes de apagar. Use só antes de o controle de ponto começar a valer. |
| **PIN e Keychain.** O PIN fica no Keychain do aparelho, que não é copiado no backup. | Depois de restaurar, o empregador cadastra um PIN novo para a empregada (com Face ID, Touch ID ou código). |
| **PIN.** Um PIN de 4 a 6 números pode ser observado por outra pessoa. | Guardado apenas como hash com sal no Keychain; bloqueio de 1 minuto após 5 erros; PINs óbvios são recusados. |

## Jurídicas

- A Lei Complementar 150/2015 (art. 12) exige o registro do horário de trabalho "por qualquer meio manual, mecânico ou eletrônico, desde que idôneo". O PontoCasa busca esse registro idôneo, mas **não é um REP certificado** e não declara conformidade absoluta.
- Os avisos de jornada (8h/44h, intervalo, descanso semanal) são orientativos. Acordos de compensação, banco de horas e redução de intervalo dependem de acordo escrito e devem ser validados pela contabilidade.
- A assinatura da folha mensal não representa renúncia a direitos trabalhistas.
- Os cálculos (horas extras, adicional noturno, banco de horas, compensação, DSR) são **estimativas** baseadas nas
  regras descritas em [REGRAS_DE_CALCULO.md](REGRAS_DE_CALCULO.md). O app não calcula valores em dinheiro nem
  substitui a folha de pagamento ou o eSocial.
- A ciência por PIN nos ajustes registra que a empregada viu o ajuste; não equivale a assinatura eletrônica
  qualificada (ICP-Brasil).
- Guarde as folhas assinadas e os backups por pelo menos **5 anos** (prazo de prescrição trabalhista) e, após o fim
  do contrato, por pelo menos 2 anos adicionais.
- O app trata dados pessoais da empregada (nome, CPF, horários). Use-os só para o controle de jornada, informe a
  empregada sobre o registro e guarde os backups com cuidado (LGPD).

## O que ficou fora do MVP

- Sincronização com iCloud ou com outro aparelho (exige a conta paga da Apple).
- Mais de uma empregada no mesmo aparelho (os dados já guardam a empregada de cada registro, mas as telas mostram uma só).
- Integração com eSocial ou com a folha de pagamento.
- Assinatura digital certificada da folha.
