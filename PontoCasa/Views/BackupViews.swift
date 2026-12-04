import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import PontoCasaCore

/// Folha de compartilhamento do iOS (Salvar em Arquivos, AirDrop, e-mail, WhatsApp...)
/// que avisa se o envio foi concluído.
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    let onComplete: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in onComplete(completed) }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct SharedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

// MARK: - Backup (área administrativa)

struct BackupView: View {
    @Environment(\.modelContext) private var context
    @State private var sharing: SharedFile?
    @State private var lastExport = BackupService.lastExportAt
    @State private var automatic = BackupService.automaticBackups()
    @State private var message: String?
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(statusText, systemImage: BackupService.isExportOverdue ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                        .font(.headline)
                        .foregroundStyle(BackupService.isExportOverdue ? .orange : .green)
                    Text("Os dados do PontoCasa ficam só neste aparelho. Se o iPad for perdido, quebrar, for apagado ou o app for removido, os registros só podem ser recuperados por um backup guardado em outro lugar.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                Button {
                    exportNow()
                } label: {
                    Label("Fazer backup e guardar fora do aparelho", systemImage: "externaldrive.badge.icloud")
                        .font(.headline)
                }
                if let message {
                    Text(message).font(.callout).foregroundStyle(.green)
                }
                if let errorMessage {
                    Text(errorMessage).font(.callout).foregroundStyle(.red)
                }
            } footer: {
                Text("Escolha \"Salvar em Arquivos\" (iCloud Drive, Google Drive ou pendrive), AirDrop para o seu Mac, ou envie para o seu próprio e-mail. Recomendado: toda semana e sempre depois de fechar o mês. O arquivo tem dados pessoais (nomes, CPF, endereço e horários): guarde-o em local protegido.")
            }

            Section {
                if automatic.isEmpty {
                    Text("Nenhum backup automático ainda.").foregroundStyle(.secondary)
                }
                ForEach(automatic.prefix(5), id: \.self) { url in
                    HStack {
                        Image(systemName: "doc.zipper")
                        Text(url.lastPathComponent).font(.callout)
                        Spacer()
                        Button {
                            sharing = SharedFile(url: url)
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Compartilhar este backup")
                    }
                }
            } header: {
                Text("Cópias automáticas neste aparelho")
            } footer: {
                Text("O app grava uma cópia por dia (guarda as \(BackupService.keepAutomaticBackups) últimas) na pasta PontoCasa > Backups, que aparece no app Arquivos em \"No meu iPad\". Elas protegem contra erros no app, mas se perdem junto com o aparelho ou se o app for apagado.")
            }

            Section {
                NavigationLink {
                    ResetView()
                } label: {
                    Label("Apagar tudo e recomeçar", systemImage: "trash")
                        .foregroundStyle(.red)
                }
            } header: {
                Text("Recomeçar do zero")
            } footer: {
                Text("Para usar depois de testar o app, antes de começar a valer. Não use depois que o controle de ponto estiver valendo: os registros devem ser guardados por pelo menos 5 anos.")
            }

            Section("Restaurar") {
                Text("Para restaurar, instale o PontoCasa no aparelho novo (ou reinstale depois de apagado), abra o app e toque em \"Restaurar de um backup\" na tela inicial, antes de fazer qualquer cadastro. Por segurança, o app não restaura por cima de dados existentes: nenhum registro é apagado ou misturado.")
                    .font(.callout)
                Text("O PIN da empregada não vai no backup. Depois de restaurar, o app pede um PIN novo.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Backup e restauração")
        .sheet(item: $sharing) { file in
            ActivityView(items: [file.url]) { completed in
                sharing = nil
                if completed {
                    BackupService.lastExportAt = .now
                    lastExport = .now
                    message = "Backup enviado: \(file.url.lastPathComponent)."
                    context.audit(.backup, "Backup enviado para fora do aparelho: \(file.url.lastPathComponent).")
                }
            }
        }
    }

    private var statusText: String {
        guard let lastExport else { return "Nenhum backup guardado fora do aparelho" }
        let text = "Último backup guardado fora: \(Formatters.dateTime.string(from: lastExport))"
        return BackupService.isExportOverdue ? text + " (há mais de 7 dias)" : text
    }

    private func exportNow() {
        message = nil
        errorMessage = nil
        do {
            let url = try BackupService.writeBackup(context: context)
            context.audit(.backup, "Backup gerado: \(url.lastPathComponent).")
            automatic = BackupService.automaticBackups()
            sharing = SharedFile(url: url)
        } catch {
            errorMessage = "Não foi possível gerar o backup: \(error.localizedDescription)"
        }
    }
}

// MARK: - Restauração (tela inicial)

struct RestoreView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var loaded: (file: BackupFile, problems: [BackupProblem])?
    @State private var errorMessage: String?
    @State private var restoring = false

    init(preloaded: (file: BackupFile, problems: [BackupProblem])? = nil) {
        _loaded = State(initialValue: preloaded)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Escolha o arquivo de backup do PontoCasa (PontoCasa_Backup_...json) salvo no app Arquivos, iCloud Drive, Google Drive, pendrive ou recebido por e-mail ou AirDrop.")
                        .font(.callout)
                    Button {
                        picking = true
                    } label: {
                        Label(loaded == nil ? "Escolher arquivo" : "Escolher outro arquivo", systemImage: "folder")
                    }
                }
                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "xmark.octagon.fill").foregroundStyle(.red)
                    }
                }
                if let loaded {
                    let summary = Backup.summary(loaded.file)
                    Section("Conteúdo do backup") {
                        LabeledContent("Feito em", value: Formatters.dateTime.string(from: summary.createdAt))
                        LabeledContent("Aparelho de origem", value: loaded.file.device)
                        LabeledContent("Empregador", value: summary.employerName ?? "-")
                        LabeledContent("Empregada", value: summary.employeeNames.joined(separator: ", "))
                        LabeledContent("Marcações", value: "\(summary.punchCount)")
                        if let first = summary.firstPunch, let last = summary.lastPunch {
                            LabeledContent("Período", value: "\(Formatters.dayMonth.string(from: first)) a \(Formatters.dayMonth.string(from: last))")
                        }
                        LabeledContent("Ajustes", value: "\(summary.adjustmentCount)")
                        LabeledContent("Folhas geradas", value: "\(summary.reportCount) (\(summary.closedMonths) meses fechados)")
                    }
                    Section("Conferência") {
                        if loaded.problems.isEmpty {
                            Label("Arquivo íntegro e marcações conferidas.", systemImage: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                        }
                        ForEach(Array(loaded.problems.enumerated()), id: \.offset) { item in
                            Label(item.element.description, systemImage: item.element.isBlocking ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(item.element.isBlocking ? .red : .orange)
                        }
                        if loaded.problems.contains(where: { !$0.isBlocking }) && !loaded.problems.contains(where: \.isBlocking) {
                            Text("É possível restaurar, mas o problema fica registrado como alerta no histórico de auditoria.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !loaded.problems.contains(where: \.isBlocking) {
                        Section {
                            Button {
                                restore(loaded.file)
                            } label: {
                                Label("Restaurar estes dados", systemImage: "arrow.counterclockwise.circle.fill")
                                    .font(.headline)
                            }
                            .disabled(restoring)
                        }
                    }
                }
            }
            .navigationTitle("Restaurar backup")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.json]) { result in
                errorMessage = nil
                loaded = nil
                switch result {
                case .success(let url):
                    do {
                        loaded = try BackupService.read(url: url)
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func restore(_ file: BackupFile) {
        restoring = true
        defer { restoring = false }
        do {
            try BackupService.restore(file, context: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Depois de restaurar (ou se o PIN se perdeu), cadastra um PIN novo.
struct NewPinView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @State private var authorized = false
    @State private var authError: String?
    @State private var pin = ""
    @State private var confirmation = ""
    @State private var errors: [String] = []

    var body: some View {
        if authorized {
            NavigationStack {
                Form {
                    Section {
                        Text("Dados de \(employee.fullName) restaurados. Peça para a empregada escolher um PIN novo.")
                    }
                    ErrorList(errors: errors)
                    PinSection(pin: $pin, confirmation: $confirmation, title: "Novo PIN")
                }
                .navigationTitle("Novo PIN")
                .toolbar {
                    Button("Salvar") { save() }.bold()
                }
            }
        } else {
            VStack(spacing: 20) {
                Image(systemName: "key.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(Theme.brand)
                Text("Falta cadastrar o PIN da empregada")
                    .font(.title2.bold())
                Text("Os dados foram restaurados, mas o PIN não vai no backup. O empregador precisa autorizar o cadastro de um PIN novo.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 520)
                Button("Cadastrar PIN") {
                    Task {
                        switch await AdminAuth.authenticate(reason: "Cadastrar o PIN da empregada") {
                        case .granted: authorized = true
                        case .denied(let message): authError = message
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                if let authError {
                    Text(authError).font(.callout).foregroundStyle(.red)
                }
            }
            .padding()
        }
    }

    private func save() {
        errors = PinSection.errors(pin: pin, confirmation: confirmation)
        guard errors.isEmpty else { return }
        do {
            try PinStore.save(pin: pin, for: employee.id)
            context.audit(.pin, "PIN da empregada cadastrado após restauração.")
            // Força o RootView a reavaliar (o PIN fica no Keychain, fora do SwiftData).
            employee.updatedAt = .now
            try? context.save()
        } catch {
            errors = ["Não foi possível salvar o PIN: \(error.localizedDescription)"]
        }
    }
}

/// Apaga todos os dados para recomeçar (uso após testes). Grava antes um
/// backup completo na pasta Backups.
struct ResetView: View {
    @AppStorage(BackupService.resetRequestedKey) private var resetRequested = false
    @State private var confirmation = ""
    @State private var authError: String?

    private let word = "APAGAR"

    var body: some View {
        Form {
            Section {
                Label("Isto apaga o cadastro, as marcações, os ajustes, as ocorrências, as folhas geradas, o histórico e o PIN. O app volta para a tela de cadastro inicial.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text("Antes de apagar, o app grava um backup completo em PontoCasa > Backups (app Arquivos). Se apagar por engano, use \"Restaurar de um backup\" na tela inicial.")
                    .font(.callout)
            }
            Section {
                TextField("Digite \(word) para confirmar", text: $confirmation)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                Button(role: .destructive) {
                    Task {
                        switch await AdminAuth.authenticate(reason: "Apagar todos os dados do PontoCasa") {
                        case .granted: resetRequested = true
                        case .denied(let message): authError = message
                        }
                    }
                } label: {
                    Label("Apagar tudo e recomeçar", systemImage: "trash.fill")
                }
                .disabled(confirmation.trimmingCharacters(in: .whitespaces).uppercased() != word)
                if let authError {
                    Text(authError).font(.callout).foregroundStyle(.red)
                }
            } footer: {
                Text("Use só para recomeçar depois de testes, antes de o controle de ponto começar a valer.")
            }
        }
        .navigationTitle("Recomeçar do zero")
    }
}
