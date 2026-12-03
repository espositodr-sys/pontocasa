import SwiftUI
import SwiftData
import Observation
import LocalAuthentication
import Security
import UIKit

// Cada teste mostra ✅ (funcionou) ou ❌ (não funcionou) com o detalhe.

@Model
final class Registro {
    var data: Date
    var nota: String

    init(data: Date, nota: String) {
        self.data = data
        self.nota = nota
    }
}

@Observable
final class Contador {
    var valor = 0
}

@main
struct TesteApp: App {
    var body: some Scene {
        WindowGroup {
            TesteView()
        }
        .modelContainer(for: Registro.self)
    }
}

struct Resultado: Identifiable {
    let id = UUID()
    let nome: String
    let ok: Bool
    let detalhe: String
}

struct TesteView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Registro.data) private var registros: [Registro]
    @State private var contador = Contador()
    @State private var resultados: [Resultado] = []
    @State private var pdfURL: URL?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Toque nos botões na ordem. Depois feche o Playgrounds, abra de novo e rode o teste outra vez: o número de registros salvos deve aumentar.")
                        .font(.callout)
                }
                Section("Banco de dados (SwiftData)") {
                    Text("Registros salvos: \(registros.count)")
                        .font(.title3.bold())
                    if let ultimo = registros.last {
                        Text("Último: \(ultimo.data.formatted(date: .abbreviated, time: .standard))")
                            .font(.caption)
                    }
                }
                Section("Testes") {
                    Button("1. Gravar um registro (SwiftData)") { testarBanco() }
                    Button("2. Contador (@Observable): \(contador.valor)") {
                        contador.valor += 1
                        registrar("@Observable", contador.valor > 0, "contador = \(contador.valor)")
                    }
                    Button("3. Guardar e ler no Keychain") { testarKeychain() }
                    Button("4. Face ID / código do iPad") { testarFaceID() }
                    Button("5. Gerar PDF") { testarPDF() }
                    if let pdfURL {
                        ShareLink(item: pdfURL) {
                            Label("6. Compartilhar o PDF (imprimir, Arquivos)", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button("7. Gravar arquivo em Documentos") { testarArquivo() }
                }
                Section("Resultados") {
                    if resultados.isEmpty {
                        Text("Nenhum teste ainda.").foregroundStyle(.secondary)
                    }
                    ForEach(resultados) { r in
                        VStack(alignment: .leading) {
                            Text("\(r.ok ? "✅" : "❌") \(r.nome)").font(.headline)
                            Text(r.detalhe).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Aparelho") {
                    Text("\(UIDevice.current.model) · iOS \(UIDevice.current.systemVersion)")
                    Text("Bundle: \(Bundle.main.bundleIdentifier ?? "?")").font(.caption)
                }
            }
            .navigationTitle("Teste PontoCasa")
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
    }

    private func registrar(_ nome: String, _ ok: Bool, _ detalhe: String) {
        resultados.insert(Resultado(nome: nome, ok: ok, detalhe: detalhe), at: 0)
    }

    private func testarBanco() {
        context.insert(Registro(data: .now, nota: "teste"))
        do {
            try context.save()
            let predicate = #Predicate<Registro> { $0.nota == "teste" }
            let total = try context.fetchCount(FetchDescriptor<Registro>(predicate: predicate))
            registrar("SwiftData", true, "\(total) registros no banco")
        } catch {
            registrar("SwiftData", false, error.localizedDescription)
        }
    }

    private func testarKeychain() {
        let conta = "teste.pontocasa"
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "PontoCasaTeste",
            kSecAttrAccount as String: conta,
        ]
        var leitura = base
        leitura[kSecReturnData as String] = true
        var existente: AnyObject?
        let antes = SecItemCopyMatching(leitura as CFDictionary, &existente) == errSecSuccess

        SecItemDelete(base as CFDictionary)
        var item = base
        item[kSecValueData as String] = Data("1234".utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let gravar = SecItemAdd(item as CFDictionary, nil)
        var resultado: AnyObject?
        let ler = SecItemCopyMatching(leitura as CFDictionary, &resultado)
        let ok = gravar == errSecSuccess && ler == errSecSuccess && (resultado as? Data) == Data("1234".utf8)
        registrar("Keychain", ok, "gravar \(gravar), ler \(ler); já existia antes desta abertura: \(antes ? "sim" : "não")")
    }

    private func testarFaceID() {
        let contexto = LAContext()
        var erro: NSError?
        guard contexto.canEvaluatePolicy(.deviceOwnerAuthentication, error: &erro) else {
            registrar("Face ID / código", false, erro?.localizedDescription ?? "indisponível")
            return
        }
        contexto.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Teste da área administrativa") { sucesso, erro in
            DispatchQueue.main.async {
                registrar("Face ID / código", sucesso, sucesso ? "autenticado" : (erro?.localizedDescription ?? "cancelado"))
            }
        }
    }

    private func testarPDF() {
        let tamanho = CGRect(x: 0, y: 0, width: 841.89, height: 595.28)
        let dados = UIGraphicsPDFRenderer(bounds: tamanho).pdfData { ctx in
            ctx.beginPage()
            let texto = "PontoCasa: teste de PDF A4 paisagem\n\(Date.now.formatted())"
            (texto as NSString).draw(in: CGRect(x: 40, y: 40, width: 700, height: 100),
                                     withAttributes: [.font: UIFont.boldSystemFont(ofSize: 20)])
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Teste_PontoCasa.pdf")
        do {
            try dados.write(to: url)
            pdfURL = url
            registrar("PDF", true, "\(dados.count) bytes")
        } catch {
            registrar("PDF", false, error.localizedDescription)
        }
    }

    private func testarArquivo() {
        guard let pasta = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            registrar("Arquivo", false, "sem pasta Documentos")
            return
        }
        let url = pasta.appendingPathComponent("teste.json")
        do {
            try Data("{\"ok\":true}".utf8).write(to: url, options: .atomic)
            registrar("Arquivo", true, url.path)
        } catch {
            registrar("Arquivo", false, error.localizedDescription)
        }
    }
}
