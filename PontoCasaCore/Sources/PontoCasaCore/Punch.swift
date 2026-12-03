import Foundation

/// Tipos de marcação de ponto.
public enum PunchType: String, Codable, CaseIterable, Identifiable, Sendable {
    public var id: String { rawValue }

    case entrada
    case inicioIntervalo
    case fimIntervalo
    case saida

    /// Texto do botão na tela principal.
    public var buttonTitle: String {
        switch self {
        case .entrada: return "Registrar entrada"
        case .inicioIntervalo: return "Iniciar intervalo"
        case .fimIntervalo: return "Finalizar intervalo"
        case .saida: return "Registrar saída"
        }
    }

    /// Texto curto para listas e relatórios.
    public var label: String {
        switch self {
        case .entrada: return "Entrada"
        case .inicioIntervalo: return "Início do intervalo"
        case .fimIntervalo: return "Fim do intervalo"
        case .saida: return "Saída"
        }
    }

    /// Texto usado na confirmação ("Entrada registrada às ...").
    public var confirmationTitle: String {
        switch self {
        case .entrada: return "Entrada registrada"
        case .inicioIntervalo: return "Início do intervalo registrado"
        case .fimIntervalo: return "Fim do intervalo registrado"
        case .saida: return "Saída registrada"
        }
    }
}

/// Situação da jornada no momento.
public enum JourneyStatus: String, Sendable {
    case foraDaJornada
    case trabalhando
    case emIntervalo
    case jornadaEncerrada

    public var label: String {
        switch self {
        case .foraDaJornada: return "Fora da jornada"
        case .trabalhando: return "Trabalhando"
        case .emIntervalo: return "Em intervalo"
        case .jornadaEncerrada: return "Jornada encerrada"
        }
    }
}

/// Situação da rede no momento da marcação. A rede é apenas um elemento
/// complementar: nunca impede o registro.
public enum NetworkStatus: String, Codable, CaseIterable, Sendable {
    case wifi
    case cabo
    case celular
    case outra
    case offline
    case desconhecido

    public var label: String {
        switch self {
        case .wifi: return "Wi-Fi conectado"
        case .cabo: return "Rede cabeada"
        case .celular: return "Dados móveis (sem Wi-Fi)"
        case .outra: return "Outra rede"
        case .offline: return "Sem conexão"
        case .desconhecido: return "Rede desconhecida"
        }
    }
}

/// Indicadores de possíveis inconsistências gravados junto com a marcação.
/// Eles não bloqueiam o registro: servem para conferência posterior.
public enum PunchFlag: String, Codable, CaseIterable, Sendable {
    case foraDeSequencia
    case possivelDuplicidade
    case semConexao
    case semWifi
    case relogioDivergenteDaInternet
    case alteracaoDeRelogioDetectada
    case horarioAnteriorAoUltimoRegistro

    public var label: String {
        switch self {
        case .foraDeSequencia: return "Fora da sequência habitual"
        case .possivelDuplicidade: return "Possível marcação duplicada"
        case .semConexao: return "Registrado sem conexão"
        case .semWifi: return "Registrado fora do Wi-Fi"
        case .relogioDivergenteDaInternet: return "Relógio do aparelho diferente da hora da internet"
        case .alteracaoDeRelogioDetectada: return "Alteração do relógio do aparelho detectada"
        case .horarioAnteriorAoUltimoRegistro: return "Horário anterior ao último registro"
        }
    }
}

/// Regras de sequência das marcações. Sugerem a próxima marcação, mas
/// nunca impedem registros fora da ordem habitual.
public enum PunchSequence {
    /// Considera apenas as marcações da jornada em aberto: as posteriores
    /// à última saída, ou todas, se não houver saída.
    public static func openJourney(_ punches: [PunchType]) -> [PunchType] {
        guard let lastExit = punches.lastIndex(of: .saida) else { return punches }
        return Array(punches[punches.index(after: lastExit)...])
    }

    public static func status(after punches: [PunchType]) -> JourneyStatus {
        switch punches.last {
        case nil: return .foraDaJornada
        case .entrada?: return .trabalhando
        case .inicioIntervalo?: return .emIntervalo
        case .fimIntervalo?: return .trabalhando
        case .saida?: return .jornadaEncerrada
        }
    }

    public static func suggestedNext(after punches: [PunchType], expectsBreak: Bool = true) -> PunchType {
        let journey = openJourney(punches)
        switch punches.last {
        case nil, .saida?:
            return .entrada
        case .entrada?:
            let hadBreak = journey.contains(.inicioIntervalo)
            return (expectsBreak && !hadBreak) ? .inicioIntervalo : .saida
        case .inicioIntervalo?:
            return .fimIntervalo
        case .fimIntervalo?:
            return .saida
        }
    }

    /// Indica se a nova marcação foge da sequência esperada a partir do
    /// estado atual (por exemplo, "fim do intervalo" sem intervalo iniciado).
    public static func isOutOfSequence(_ new: PunchType, after punches: [PunchType]) -> Bool {
        switch (punches.last, new) {
        case (nil, .entrada), (.saida?, .entrada):
            return false
        case (.entrada?, .inicioIntervalo), (.entrada?, .saida):
            return false
        case (.inicioIntervalo?, .fimIntervalo):
            return false
        case (.fimIntervalo?, .saida), (.fimIntervalo?, .inicioIntervalo):
            return false
        default:
            return true
        }
    }

    /// Mesma marcação repetida em pouco tempo.
    public static func isPossibleDuplicate(
        _ new: PunchType,
        at date: Date,
        lastType: PunchType?,
        lastDate: Date?,
        window: TimeInterval = 120
    ) -> Bool {
        guard let lastType, let lastDate else { return false }
        return lastType == new && abs(date.timeIntervalSince(lastDate)) <= window
    }
}
