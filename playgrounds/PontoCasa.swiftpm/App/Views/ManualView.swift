import SwiftUI

/// Um tópico do manual: título, ícone e parágrafos (aceitam **negrito** em Markdown).
struct ManualTopic: Identifiable {
    let title: String
    let icon: String
    let paragraphs: [String]
    var id: String { title }
}

enum ManualContent {
    static let employee: [ManualTopic] = [
        ManualTopic(title: "Marcar o ponto", icon: "hand.tap", paragraphs: [
            "Toque no botão: **Entrada** ao chegar, **Saída para intervalo** ao sair para o almoço, **Retorno do intervalo** ao voltar e **Saída** ao ir embora.",
            "Digite o seu **PIN** e toque em **Confirmar**. Confira a tela verde com o horário.",
            "O botão destacado é a próxima marcação esperada, mas você pode tocar em outro se precisar. O horário registrado é sempre o do momento do toque.",
        ]),
        ManualTopic(title: "Se algo der errado", icon: "questionmark.circle", paragraphs: [
            "Tocou no botão errado ou esqueceu de marcar: avise o empregador, que fará um ajuste com justificativa. A marcação original nunca é apagada.",
            "Errou o PIN 5 vezes: espere 1 minuto. Esqueceu o PIN: o empregador cadastra um novo.",
            "Apareceu um aviso laranja na tela: avise o empregador.",
        ]),
        ManualTopic(title: "Meus registros e ciência dos ajustes", icon: "person.text.rectangle", paragraphs: [
            "Em **Meus registros e folhas de ponto**, com o seu PIN, você vê as suas marcações, as horas do mês, os ajustes e as folhas.",
            "Em **Ajustes para eu conferir**, leia cada ajuste e escolha **Estou ciente** ou **Discordo** (com comentário, se quiser).",
        ]),
        ManualTopic(title: "Folha do mês", icon: "signature", paragraphs: [
            "No começo de cada mês o empregador imprime a folha do mês anterior. Confira os horários e assine. Se discordar de algo, escreva em **Ressalvas** antes de assinar.",
            "Assinar a folha não significa abrir mão de nenhum direito.",
        ]),
    ]

    static let employer: [ManualTopic] = [
        ManualTopic(title: "As quatro seções", icon: "square.grid.2x2", paragraphs: [
            "**Ponto** é a tela da empregada e fica sempre livre. **Relatórios**, **Histórico** e **Configurações** (no iPhone, **Ajustes**) são do empregador e pedem Face ID, Touch ID ou o código do aparelho.",
            "Ao voltar para **Ponto**, as seções do empregador se bloqueiam de novo. Elas também se bloqueiam sozinhas depois de 15 minutos ou quando o app sai da tela.",
        ]),
        ManualTopic(title: "Preparar o iPad", icon: "ipad", paragraphs: [
            "Configure um **código de acesso** (e Face ID ou Touch ID, se tiver): ele protege as seções do empregador.",
            "Deixe ativado **Ajustes > Geral > Data e Hora > Definir Automaticamente**.",
            "Deixe o iPad na tomada, num lugar fixo. Para que ele fique só no PontoCasa, use **Ajustes > Acessibilidade > Acesso Guiado** e toque três vezes no botão lateral com o app aberto.",
        ]),
        ManualTopic(title: "Ajustar uma marcação", icon: "pencil.circle", paragraphs: [
            "Em **Histórico > Calendário e ajustes**, toque no dia e escolha **Incluir marcação esquecida**, **Corrigir** ou **Desconsiderar**. A justificativa é obrigatória e aparece na folha.",
            "Depois, peça para a empregada dar ciência em **Relatórios > Ciência da empregada**.",
            "O registro original nunca é alterado. Na folha, o horário ajustado aparece com *.",
        ]),
        ManualTopic(title: "Fechar o mês", icon: "lock.doc", paragraphs: [
            "No começo do mês o app gera a **folha preliminar** do mês anterior.",
            "Em **Relatórios > Fechamento e folha de ponto**, resolva as pendências. Dias sem registro **não viram falta sozinhos**: lance a ocorrência certa (folga, falta, atestado...).",
            "Toque em **Fechar mês e gerar a folha**, imprima por AirPrint ou envie o PDF, e colha as assinaturas.",
            "Para corrigir um mês fechado, use **Abrir retificação**: a versão anterior fica guardada e o novo fechamento gera a versão seguinte.",
            "Guarde as folhas assinadas por pelo menos **5 anos**.",
        ]),
        ManualTopic(title: "Backup", icon: "externaldrive", paragraphs: [
            "Os dados ficam **só neste iPad**. Toda semana e depois de fechar o mês, use **Configurações > Backup e restauração > Fazer backup e guardar fora do aparelho** e salve no iCloud Drive, Google Drive, pendrive, AirDrop para o Mac ou no seu e-mail.",
            "Um bom momento é quando reinstalar o app, a cada 7 dias.",
            "Para restaurar num iPad novo: instale o app, toque em **Restaurar de um backup** na tela inicial, antes de qualquer cadastro, e depois cadastre um PIN novo para a empregada.",
        ]),
        ManualTopic(title: "A cada 7 dias", icon: "arrow.clockwise", paragraphs: [
            "Com a conta gratuita da Apple, o app deixa de abrir depois de 7 dias. Ligue o iPad no Mac e instale de novo pelo Sideloadly (sempre com o mesmo Apple ID) ou pelo Xcode. Os dados continuam no iPad.",
            "**Nunca apague o app** sem ter um backup recente guardado fora do iPad.",
        ]),
        ManualTopic(title: "Problemas comuns", icon: "wrench.and.screwdriver", paragraphs: [
            "**Aviso de relógio alterado:** confira Data e Hora em Ajustes e, depois, toque em \"Já conferi o relógio\" em **Configurações**.",
            "**Verificação de integridade com problema:** não apague nada; faça um backup e anote o que apareceu. O problema fica registrado na auditoria.",
            "**Jornada que passou da meia-noite:** ela pertence ao dia da entrada.",
        ]),
    ]
}

struct ManualView: View {
    var body: some View {
        List {
            Section("Para a empregada") {
                ForEach(ManualContent.employee) { ManualTopicRow(topic: $0) }
            }
            Section("Para o empregador") {
                ForEach(ManualContent.employer) { ManualTopicRow(topic: $0) }
            }
            Section {
                Text("O manual completo, para imprimir, está em docs/MANUAL.md no projeto do GitHub.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Manual de uso")
    }
}

struct ManualTopicRow: View {
    let topic: ManualTopic

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(topic.paragraphs, id: \.self) { paragraph in
                    Text(LocalizedStringKey(paragraph))
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 6)
        } label: {
            Label(topic.title, systemImage: topic.icon)
                .font(.headline)
        }
    }
}

/// Resumo das limitações (o documento completo está em docs/LIMITACOES.md).
struct LimitationsView: View {
    private let items: [(icon: String, title: String, text: String)] = [
        ("doc.badge.gearshape", "Não é um REP certificado",
         "O PontoCasa busca um registro idôneo (LC 150/2015, art. 12), mas não garante conformidade jurídica. Valide a folha e as regras de cálculo com a contabilidade ou um advogado trabalhista."),
        ("signature", "A folha assinada é o documento principal",
         "A ciência por PIN não equivale a assinatura digital certificada. Imprima, colha as assinaturas e guarde por 5 anos."),
        ("internaldrive", "Dados só neste aparelho",
         "Sem iCloud (exige conta paga da Apple). Se o iPad for perdido ou o app apagado, só o backup guardado fora recupera os dados."),
        ("arrow.clockwise", "Reinstalar a cada 7 dias",
         "Limitação da conta gratuita da Apple. Os dados não se perdem ao reinstalar com o mesmo Apple ID."),
        ("clock.badge.exclamationmark", "Relógio do aparelho",
         "O app não impede a mudança da hora, mas detecta e registra alertas. Mantenha a hora automática."),
        ("lock.shield", "Imutabilidade",
         "O app não apaga nem altera marcações, e a cadeia de hashes revela alterações feitas por fora. Ainda assim, quem tem o aparelho pode apagar o app inteiro."),
        ("doc.zipper", "Backup",
         "O código de conferência do backup detecta arquivo corrompido, mas não é assinatura digital. As marcações são conferidas pela cadeia de hashes ao restaurar. O PIN não vai no backup."),
        ("wifi", "Rede Wi-Fi",
         "O app registra só o tipo de conexão, como informação complementar. Não prova presença e nunca bloqueia a marcação."),
        ("person.badge.key", "PIN",
         "Um PIN pode ser visto por outra pessoa. Oriente a empregada a não compartilhar."),
        ("function", "Cálculos são estimativas",
         "Horas extras, adicional noturno, banco de horas e avisos são orientativos e dependem dos acordos escritos."),
    ]

    var body: some View {
        List {
            ForEach(items, id: \.title) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Label(item.title, systemImage: item.icon)
                        .font(.headline)
                    Text(item.text)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("Limitações e cuidados")
    }
}
