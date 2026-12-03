import Foundation

/// Tipos de ajuste. O registro original nunca é alterado: o ajuste é um novo
/// registro vinculado a ele, com justificativa obrigatória.
public enum AdjustmentKind: String, Codable, CaseIterable, Sendable {
    /// Inclui uma marcação esquecida.
    case inclusao
    /// Corrige o horário (ou o tipo) de uma marcação.
    case correcao
    /// Desconsidera uma marcação feita por engano (ex.: botão errado).
    case desconsiderar

    public var label: String {
        switch self {
        case .inclusao: return "Inclusão de marcação"
        case .correcao: return "Correção de horário"
        case .desconsiderar: return "Marcação desconsiderada"
        }
    }
}

/// Ciência da empregada sobre um ajuste.
public enum AcknowledgementStatus: String, Codable, CaseIterable, Sendable {
    case pendente
    case ciente
    case discorda

    public var label: String {
        switch self {
        case .pendente: return "Aguardando ciência da empregada"
        case .ciente: return "Empregada ciente"
        case .discorda: return "Empregada discorda"
        }
    }
}

public struct OriginalPunch: Equatable, Sendable {
    public var id: UUID
    public var type: PunchType
    public var date: Date

    public init(id: UUID, type: PunchType, date: Date) {
        self.id = id
        self.type = type
        self.date = date
    }
}

public struct AdjustmentInput: Equatable, Sendable {
    public var id: UUID
    public var kind: AdjustmentKind
    /// Marcação (original ou incluída) a que o ajuste se refere. Nil para inclusão.
    public var targetID: UUID?
    public var type: PunchType
    /// Novo horário (inclusão ou correção).
    public var date: Date?
    public var createdAt: Date

    public init(id: UUID, kind: AdjustmentKind, targetID: UUID?, type: PunchType, date: Date?, createdAt: Date) {
        self.id = id
        self.kind = kind
        self.targetID = targetID
        self.type = type
        self.date = date
        self.createdAt = createdAt
    }
}

public enum PunchAdjuster {
    /// Aplica os ajustes sobre as marcações originais e devolve as marcações
    /// válidas para o cálculo. Inclusões também podem ser corrigidas ou
    /// desconsideradas por um ajuste posterior; para a mesma marcação, vale
    /// o ajuste mais recente.
    public static func effectiveEvents(originals: [OriginalPunch], adjustments: [AdjustmentInput]) -> [PunchEvent] {
        struct Item {
            var id: UUID
            var type: PunchType
            var date: Date
            var adjusted: Bool
        }
        var items: [Item] = originals.map { Item(id: $0.id, type: $0.type, date: $0.date, adjusted: false) }
        for inclusion in adjustments where inclusion.kind == .inclusao {
            if let date = inclusion.date {
                items.append(Item(id: inclusion.id, type: inclusion.type, date: date, adjusted: true))
            }
        }

        var latestByTarget: [UUID: AdjustmentInput] = [:]
        for adjustment in adjustments where adjustment.kind != .inclusao {
            guard let target = adjustment.targetID else { continue }
            if let existing = latestByTarget[target], existing.createdAt > adjustment.createdAt { continue }
            latestByTarget[target] = adjustment
        }

        var result: [PunchEvent] = []
        for item in items {
            guard let adjustment = latestByTarget[item.id] else {
                result.append(PunchEvent(type: item.type, date: item.date, isAdjusted: item.adjusted))
                continue
            }
            switch adjustment.kind {
            case .desconsiderar:
                continue
            case .correcao:
                result.append(PunchEvent(type: adjustment.type, date: adjustment.date ?? item.date, isAdjusted: true))
            case .inclusao:
                result.append(PunchEvent(type: item.type, date: item.date, isAdjusted: item.adjusted))
            }
        }
        return result.sorted { $0.date < $1.date }
    }
}
