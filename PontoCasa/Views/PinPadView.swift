import SwiftUI
import PontoCasaCore

/// Teclado numérico para a empregada confirmar a marcação com o PIN pessoal.
struct PinPadView: View {
    let employee: Employee
    let type: PunchType
    /// Título alternativo (ex.: confirmação de ciência em vez de marcação de ponto).
    var title: String? = nil
    let onSuccess: () -> Void
    let onCancel: () -> Void

    @State private var digits = ""
    @State private var message: String?
    @State private var failedAttempts = 0
    @State private var lockedUntil: Date?
    @State private var shake = 0

    private let maxLength = PinHasher.allowedLengths.upperBound

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Button("Cancelar", action: onCancel)
            }
            Label(title ?? type.buttonTitle, systemImage: title == nil ? Theme.icon(for: type) : "checkmark.seal.fill")
                .font(.title2.bold())
                .foregroundStyle(title == nil ? Theme.accent(for: type) : Theme.brand)
            Text("\(employee.firstName), digite seu PIN")
                .font(Casa.title(24))
                .foregroundStyle(Casa.ink)

            HStack(spacing: 16) {
                ForEach(0..<maxLength, id: \.self) { index in
                    Circle()
                        .fill(index < digits.count ? Casa.ink : Casa.inkSoft.opacity(0.2))
                        .frame(width: 18, height: 18)
                }
            }
            .modifier(ShakeEffect(animatableData: CGFloat(shake)))
            .accessibilityLabel("\(digits.count) números digitados")

            Text(message ?? " ")
                .foregroundStyle(.red)
                .font(.callout)

            keypad

            Button {
                confirm()
            } label: {
                Text("Confirmar")
                    .font(.title3.bold())
                    .frame(maxWidth: 300, minHeight: 54)
            }
            .buttonStyle(.borderedProminent)
            .tint(title == nil ? Theme.accent(for: type) : Theme.brand)
            .disabled(!PinHasher.allowedLengths.contains(digits.count) || isLocked)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Casa.cream.ignoresSafeArea())
        .presentationDetents([.large])
    }

    private var isLocked: Bool {
        if let lockedUntil, lockedUntil > .now { return true }
        return false
    }

    private var keypad: some View {
        let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", "⌫"]]
        return VStack(spacing: 14) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 14) {
                    ForEach(row, id: \.self) { key in
                        keyButton(key)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func keyButton(_ key: String) -> some View {
        if key.isEmpty {
            Color.clear.frame(width: 84, height: 84)
        } else {
            Button {
                tap(key)
            } label: {
                Text(key)
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .foregroundStyle(Casa.ink)
                    .frame(width: 84, height: 84)
                    .background(Casa.paper)
                    .clipShape(Circle())
                    .shadow(color: Casa.honey.opacity(0.15), radius: 6, y: 3)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(key == "⌫" ? "Apagar" : key)
        }
    }

    private func tap(_ key: String) {
        guard !isLocked else {
            message = "Muitas tentativas. Aguarde um minuto."
            return
        }
        message = nil
        if key == "⌫" {
            if !digits.isEmpty { digits.removeLast() }
        } else if digits.count < maxLength {
            digits.append(key)
        }
    }

    private func confirm() {
        guard !isLocked else { return }
        if PinStore.verify(pin: digits, for: employee.id) {
            onSuccess()
            return
        }
        failedAttempts += 1
        digits = ""
        withAnimation(.default) { shake += 1 }
        if failedAttempts >= 5 {
            lockedUntil = Date().addingTimeInterval(60)
            failedAttempts = 0
            message = "PIN incorreto 5 vezes. Aguarde um minuto."
        } else {
            message = "PIN incorreto. Tente novamente."
        }
    }
}

struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatableData * .pi * 4), y: 0))
    }
}
