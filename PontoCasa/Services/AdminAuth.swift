import Foundation
import LocalAuthentication

/// Acesso administrativo com Face ID, Touch ID ou o código do aparelho.
enum AdminAuth {
    enum Outcome {
        case granted
        case denied(String)
    }

    @MainActor
    static func authenticate(reason: String = "Acessar a área administrativa do PontoCasa") async -> Outcome {
        #if targetEnvironment(simulator)
        return .granted
        #else
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return .denied(
                "Este aparelho não tem código de acesso configurado. Para proteger a área administrativa, " +
                "ative um código em Ajustes > Face ID e Código (ou Touch ID e Código)."
            )
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return ok ? .granted : .denied("Autenticação não confirmada.")
        } catch {
            return .denied("Autenticação cancelada.")
        }
        #endif
    }
}
