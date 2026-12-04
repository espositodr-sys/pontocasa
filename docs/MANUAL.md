# Manual de uso do PontoCasa

Este manual tem duas partes: o **guia rápido da empregada** (pode ser impresso e deixado perto do iPad) e o
**guia do empregador**. O mesmo conteúdo está no app, em **Configurações > Manual de uso**.

---

## Parte 1: Guia rápido da empregada

### Marcar o ponto

1. Toque no botão da marcação:
   - **Entrada** ao chegar.
   - **Saída para intervalo** ao sair para o almoço ou descanso.
   - **Retorno do intervalo** ao voltar.
   - **Saída** ao ir embora.
2. Digite o seu **PIN** e toque em **Confirmar**.
3. Confira a tela verde com a marcação e o horário. Ela some sozinha em alguns segundos.

O botão destacado é a próxima marcação esperada, mas você pode tocar em qualquer outro se precisar.
O horário registrado é sempre o do momento do toque.

### Avisos na tela

Com o PontoCasa aberto, o iPad toca um som e mostra um aviso:
- **"Hora de iniciar seu intervalo"**, alguns minutos antes do intervalo previsto.
- **"Ainda faltam X min de intervalo"**, se tocar em *Retorno do intervalo* antes de completar o intervalo.
  Você pode continuar no intervalo ou registrar o retorno mesmo assim.
- **"Faltam X minutos para o término da sua jornada"**, antes da saída prevista.
- **"Tenha um bom descanso!"**, ao registrar a saída.

### Se algo der errado

- **Tocou no botão errado ou esqueceu de marcar:** não tem problema. Avise o empregador, que fará um ajuste
  com justificativa. A marcação original nunca é apagada.
- **Errou o PIN 5 vezes:** espere 1 minuto e tente de novo.
- **Esqueceu o PIN:** o empregador cadastra um novo.
- **Apareceu um aviso laranja na tela:** avise o empregador.

### Consultar os seus registros

Toque em **Meus registros e folhas de ponto** e digite o seu PIN. Você vê as suas marcações, os ajustes feitos
pelo empregador e as folhas mensais.

### Ciência dos ajustes

Quando o empregador fizer um ajuste nas suas marcações, você precisa conferir. Abra **Meus registros e folhas de
ponto > Ajustes para eu conferir** (ou o empregador entrega o iPad para você). Leia o ajuste e escolha
**Estou ciente** ou **Discordo** (pode escrever um comentário). Confirme com o seu PIN.

### Folha de ponto do mês

No começo de cada mês o empregador imprime a folha do mês anterior. Confira os horários de cada dia e assine.
Se discordar de algo, escreva em **Ressalvas** antes de assinar. Assinar não significa abrir mão de nenhum direito.

---

## Parte 2: Guia do empregador

### Primeira configuração

1. Instale o app com o Sideloadly ou o Xcode (passo a passo no [README](../README.md)).
2. No iPad, configure um **código de acesso** e, se quiser, Face ID ou Touch ID: eles protegem a área administrativa.
3. Ative **Ajustes > Geral > Data e Hora > Definir Automaticamente**.
4. Abra o PontoCasa e toque em **Começar cadastro**: empregador, empregada, PIN dela e jornada contratual.
5. Deixe o iPad na tomada, num lugar fixo da casa. Para que ele fique só no PontoCasa, use o
   **Acesso Guiado** (Ajustes > Acessibilidade > Acesso Guiado; com o app aberto, toque três vezes no botão lateral).

### Área do empregador

O app tem quatro seções: no iPad, no menu à esquerda; no iPhone, na barra de baixo.

- **Ponto:** a tela da empregada, sempre livre.
- **Relatórios**, **Histórico** e **Configurações** (no iPhone, **Ajustes**): só para o empregador. Ao tocar, o app pede
  Face ID, Touch ID ou o código do iPad. Ao voltar para **Ponto**, elas se bloqueiam de novo (e também sozinhas,
  depois de 15 minutos ou quando o app sai da tela).

| Opção (seção) | Para que serve |
| --- | --- |
| Empregador / Empregada (Configurações) | Corrigir dados cadastrais |
| Alterar PIN da empregada (Configurações) | Quando ela esquecer o PIN |
| Jornada contratual (Configurações) | Mudar a jornada cria uma nova versão com data de início. As anteriores ficam guardadas |
| Calendário e ajustes (Histórico) | Ver o mês, tocar num dia e incluir, corrigir ou desconsiderar marcações |
| Resumo do mês (Relatórios) | Horas trabalhadas, excedentes, faltas, horas noturnas, banco de horas |
| Fechamento e folha de ponto (Relatórios) | Prévia, fechamento, retificação, PDF e CSV |
| Ciência da empregada (Relatórios) | Entregar o iPad para ela confirmar os ajustes |
| Ocorrências (Histórico) | Férias, folgas, faltas, atestados, licenças |
| Feriados estaduais e municipais (Configurações) | Os nacionais já estão no app |
| Marcações, integridade e auditoria (Histórico) | Todas as marcações, a verificação da cadeia de hashes e o registro de tudo o que foi feito |
| Avisos de horário (Configurações) | Ligar ou desligar os avisos e o som, e escolher a antecedência |
| Backup e restauração (Configurações) | Guardar uma cópia dos dados fora do iPad |

### Ajustar uma marcação

1. **Histórico > Calendário e ajustes**, toque no dia.
2. Escolha **Incluir marcação esquecida**, **Corrigir** (horário errado) ou **Desconsiderar** (botão errado).
3. Escreva a justificativa. Ela é obrigatória e aparece na folha.
4. Peça para a empregada dar ciência em **Ciência da empregada nos ajustes**.

O registro original nunca é alterado: o ajuste fica vinculado a ele, e a folha marca o horário ajustado com `*`.

### Fechar o mês

1. No começo do mês, o app gera sozinho a **folha preliminar** do mês anterior.
2. Em **Relatórios > Fechamento e folha de ponto**, resolva as pendências da lista (dias sem registro, marcações faltando,
   ajustes sem ciência). Dias sem registro **não viram falta automaticamente**: lance a ocorrência certa.
3. Veja a prévia e toque em **Fechar mês e gerar a folha**.
4. Imprima por AirPrint ou envie o PDF. Colha a assinatura da empregada em cada dia e no final, e assine também.
5. Envie o PDF e o CSV para a contabilidade, se for o caso.
6. Para corrigir um mês fechado, use **Abrir retificação**: a versão anterior continua guardada e o novo fechamento
   gera a versão seguinte (V2, V3...).

Guarde as folhas assinadas por pelo menos **5 anos**.

### Backup (muito importante)

Os dados ficam **só no iPad**. Se ele quebrar, for perdido ou o app for apagado, os registros só voltam por um backup.

- O app grava sozinho uma cópia por dia **dentro do iPad** (app Arquivos > No meu iPad > PontoCasa > Backups).
  Ela não protege contra perda do aparelho.
- **Toda semana e depois de fechar o mês**, faça o backup para fora: **Configurações > Backup e restauração >
  Fazer backup e guardar fora do aparelho**, e escolha *Salvar em Arquivos* (iCloud Drive, Google Drive, pendrive),
  AirDrop para o Mac ou o seu e-mail. Um bom momento é quando reinstalar o app, a cada 7 dias.
- O arquivo tem dados pessoais: guarde-o em local protegido.

### Restaurar num iPad novo (ou depois de apagar o app)

1. Instale o PontoCasa (Sideloadly ou Xcode).
2. Na tela inicial, **antes de fazer qualquer cadastro**, toque em **Restaurar de um backup** e escolha o arquivo
   `PontoCasa_Backup_AAAA-MM-DD_HHMM.json`.
3. Confira o resumo (empregada, número de marcações, período) e o resultado da conferência, e toque em **Restaurar**.
4. Cadastre um **PIN novo** para a empregada (o PIN não vai no backup).

O app não restaura por cima de dados existentes, para nunca apagar nem misturar registros. A restauração fica
anotada no histórico de auditoria.

### A cada 7 dias: reinstalar o app

Com a conta gratuita da Apple, o app deixa de abrir depois de 7 dias. Ligue o iPad no Mac e instale de novo pelo
Sideloadly (com o mesmo Apple ID) ou pelo Xcode. Os dados continuam lá. **Nunca apague o app do iPad** sem ter um backup recente fora dele.

### Problemas comuns

| Situação | O que fazer |
| --- | --- |
| "Não foi possível abrir o PontoCasa" / app não abre | Passaram 7 dias: reinstale pelo Sideloadly ou Xcode |
| Aviso de relógio alterado | Confira Data e Hora em Ajustes; depois, em Administração, toque em "Já conferi o relógio" |
| Verificação de integridade com problema | Não apague nada. Anote o que apareceu e guarde um backup; o problema fica registrado na auditoria |
| Empregada esqueceu o PIN | Configurações > Alterar PIN da empregada |
| Terminei os testes e quero começar a valer | Configurações > Backup e restauração > Apagar tudo e recomeçar (só antes de o ponto valer; o app guarda um backup antes de apagar) |
| Duas folgas na semana (ex.: quarta e domingo) | Na jornada contratual, desmarque os dois dias e escolha qual é o descanso semanal remunerado (DSR) |
| Marcação no dia errado ou passou da meia-noite | A jornada pertence ao dia da entrada; ajuste pelo calendário se necessário |
