# Limitações técnicas e jurídicas

Documento vivo: será completado a cada passo do projeto.

## Técnicas (iOS/iPadOS)

| Limitação | Como o PontoCasa lida com ela |
| --- | --- |
| **Instalação sem App Store.** Com Apple ID gratuito, o app expira em 7 dias. iCloud e TestFlight exigem a conta paga (US$ 99/ano). | Reinstalar pelo Xcode a cada 7 dias (os dados permanecem). Sem iCloud no MVP: backup manual pelo app Arquivos (passo 4). |
| **Nome da rede Wi-Fi (SSID).** O iOS só informa com permissão de localização e a capacidade "Access WiFi Information", que pode não estar disponível na conta gratuita, e às vezes devolve vazio. | O app registra apenas o *tipo* de conexão (Wi-Fi, dados móveis, sem conexão). É um dado complementar: nunca bloqueia a marcação nem prova presença. |
| **Alteração do relógio do aparelho.** O app não consegue impedir. | Compara o relógio do aparelho com um relógio interno que não pode ser ajustado e com a hora de um servidor na internet. Diferenças acima de 2 minutos geram alerta e ficam marcadas no registro. O horário registrado nunca é corrigido em silêncio. Com o app fechado, só a conferência com a internet detecta a diferença. |
| **Imutabilidade total.** Quem tem o aparelho pode apagar o app e os dados. | Nenhuma tela altera ou apaga marcações. Cada registro é encadeado por hash SHA-256 ao anterior, então alterações, exclusões ou inserções por fora do app ficam evidentes na verificação de integridade. A prova principal continua sendo a folha impressa e assinada. |
| **Execução em segundo plano.** O iOS não garante que um app rode sozinho em data marcada. | A folha preliminar do mês anterior é gerada quando o app é aberto (ou volta a ser exibido) depois da virada do mês. Se o app ficar aberto direto, ela é gerada na próxima vez que a tela inicial for montada; também é possível gerar a prévia a qualquer momento em *Fechamento e folha de ponto*. |
| **Assinatura eletrônica.** A ciência da empregada nos ajustes é confirmada com o PIN dela, o que não equivale a uma assinatura digital certificada. | A folha impressa e assinada à mão continua sendo o documento principal. |
| **Modo quiosque.** Travar o iPad em um único app por programação exige gerenciamento corporativo (MDM). | Usar o Acesso Guiado do próprio iPad. |
| **PIN.** Um PIN de 4 a 6 números pode ser observado por outra pessoa. | Guardado apenas como hash com sal no Keychain; bloqueio de 1 minuto após 5 erros; PINs óbvios são recusados. |

## Jurídicas

- A Lei Complementar 150/2015 (art. 12) exige o registro do horário de trabalho "por qualquer meio manual, mecânico ou eletrônico, desde que idôneo". O PontoCasa busca esse registro idôneo, mas **não é um REP certificado** e não declara conformidade absoluta.
- Os avisos de jornada (8h/44h, intervalo, descanso semanal) são orientativos. Acordos de compensação, banco de horas e redução de intervalo dependem de acordo escrito e devem ser validados pela contabilidade.
- A assinatura da folha mensal não representa renúncia a direitos trabalhistas.
