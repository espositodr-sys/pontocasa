import SwiftUI
import PontoCasaCore

// MARK: - Rascunhos editáveis

struct EmployerDraft {
    var fullName = ""
    var cpf = ""
    var address = ""
    var city = ""
    var state = ""

    init() {}

    init(_ employer: Employer) {
        fullName = employer.fullName
        cpf = employer.cpf
        address = employer.address
        city = employer.city
        state = employer.state
    }

    var errors: [String] {
        var e: [String] = []
        if fullName.trimmed.isEmpty { e.append("Informe o nome do empregador.") }
        if !CPF.isValid(cpf) { e.append("CPF do empregador inválido.") }
        if address.trimmed.isEmpty { e.append("Informe o endereço do local de trabalho.") }
        if city.trimmed.isEmpty || state.trimmed.count != 2 { e.append("Informe o município e a UF (2 letras).") }
        return e
    }

    func apply(to employer: Employer) {
        employer.fullName = fullName.trimmed
        employer.cpf = CPF.formatted(cpf)
        employer.address = address.trimmed
        employer.city = city.trimmed
        employer.state = state.trimmed.uppercased()
        employer.updatedAt = .now
    }

    func makeModel() -> Employer {
        Employer(
            fullName: fullName.trimmed,
            cpf: CPF.formatted(cpf),
            address: address.trimmed,
            city: city.trimmed,
            state: state.trimmed.uppercased()
        )
    }
}

struct EmployeeDraft {
    var fullName = ""
    var cpf = ""
    var admissionDate = Date()
    var role = "Empregada doméstica"
    var registration = ""

    init() {}

    init(_ employee: Employee) {
        fullName = employee.fullName
        cpf = employee.cpf
        admissionDate = employee.admissionDate
        role = employee.role
        registration = employee.registration
    }

    var errors: [String] {
        var e: [String] = []
        if fullName.trimmed.isEmpty { e.append("Informe o nome da empregada.") }
        if !CPF.isValid(cpf) { e.append("CPF da empregada inválido.") }
        if role.trimmed.isEmpty { e.append("Informe a função.") }
        return e
    }

    func apply(to employee: Employee) {
        employee.fullName = fullName.trimmed
        employee.cpf = CPF.formatted(cpf)
        employee.admissionDate = admissionDate
        employee.role = role.trimmed
        employee.registration = registration.trimmed
        employee.updatedAt = .now
    }

    func makeModel() -> Employee {
        Employee(
            fullName: fullName.trimmed,
            cpf: CPF.formatted(cpf),
            admissionDate: admissionDate,
            role: role.trimmed,
            registration: registration.trimmed
        )
    }
}

struct ContractDraft {
    var effectiveFrom = Date()
    var workdays: Set<Weekday> = [.segunda, .terca, .quarta, .quinta, .sexta]
    var start = Date.today(atMinute: 8 * 60)
    var end = Date.today(atMinute: 17 * 60)
    var breakStart = Date.today(atMinute: 12 * 60)
    var breakDuration = 60
    var restDay: Weekday = .domingo
    var hasCompensationAgreement = false
    var hasHourBankAgreement = false
    var hasBreakReductionAgreement = false

    init() {}

    init(_ version: ContractVersion) {
        let t = version.terms
        effectiveFrom = Date()
        workdays = t.workdays
        start = .today(atMinute: t.startMinute)
        end = .today(atMinute: t.endMinute)
        breakStart = .today(atMinute: t.breakStartMinute)
        breakDuration = t.breakDurationMinutes
        restDay = t.restDay
        hasCompensationAgreement = t.hasCompensationAgreement
        hasHourBankAgreement = t.hasHourBankAgreement
        hasBreakReductionAgreement = t.hasBreakReductionAgreement
    }

    var terms: ContractTerms {
        ContractTerms(
            workdays: workdays,
            startMinute: start.minuteOfDay,
            endMinute: end.minuteOfDay,
            breakStartMinute: breakStart.minuteOfDay,
            breakDurationMinutes: breakDuration,
            restDay: restDay,
            hasCompensationAgreement: hasCompensationAgreement,
            hasHourBankAgreement: hasHourBankAgreement,
            hasBreakReductionAgreement: hasBreakReductionAgreement
        )
    }

    var errors: [String] {
        var e: [String] = []
        if workdays.isEmpty { e.append("Selecione ao menos um dia de trabalho.") }
        if start.minuteOfDay == end.minuteOfDay { e.append("Entrada e saída previstas não podem ser iguais.") }
        return e
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

// MARK: - Seções de formulário reutilizadas no cadastro inicial e na área administrativa

struct EmployerSection: View {
    @Binding var draft: EmployerDraft

    var body: some View {
        Section("Empregador") {
            TextField("Nome completo", text: $draft.fullName)
                .textContentType(.name)
            TextField("CPF", text: $draft.cpf)
                .keyboardType(.numberPad)
            TextField("Endereço do local de trabalho", text: $draft.address, axis: .vertical)
                .textContentType(.fullStreetAddress)
            TextField("Município", text: $draft.city)
                .textContentType(.addressCity)
            TextField("UF", text: $draft.state)
                .textInputAutocapitalization(.characters)
        }
    }
}

struct EmployeeSection: View {
    @Binding var draft: EmployeeDraft

    var body: some View {
        Section("Empregada") {
            TextField("Nome completo", text: $draft.fullName)
            TextField("CPF", text: $draft.cpf)
                .keyboardType(.numberPad)
            DatePicker("Data de admissão", selection: $draft.admissionDate, displayedComponents: .date)
            TextField("Função", text: $draft.role)
            TextField("Matrícula (opcional)", text: $draft.registration)
        }
    }
}

struct PinSection: View {
    @Binding var pin: String
    @Binding var confirmation: String
    var title = "PIN pessoal da empregada"

    var body: some View {
        Section {
            SecureField("PIN (4 a 6 números)", text: $pin)
                .keyboardType(.numberPad)
            SecureField("Repita o PIN", text: $confirmation)
                .keyboardType(.numberPad)
        } header: {
            Text(title)
        } footer: {
            Text("A própria empregada deve escolher e digitar o PIN. Ele confirma cada marcação e não fica visível para ninguém.")
        }
    }

    static func errors(pin: String, confirmation: String) -> [String] {
        var e: [String] = []
        if !PinHasher.isValid(pin) {
            e.append("O PIN deve ter de 4 a 6 números.")
        } else if PinHasher.isWeak(pin) {
            e.append("Escolha um PIN menos óbvio (evite 1111, 1234 etc.).")
        }
        if pin != confirmation { e.append("Os dois PINs digitados são diferentes.") }
        return e
    }
}

struct ContractSection: View {
    @Binding var draft: ContractDraft
    var showEffectiveDate: Bool

    var body: some View {
        Section {
            if showEffectiveDate {
                DatePicker("Vigência a partir de", selection: $draft.effectiveFrom, displayedComponents: .date)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Dias de trabalho")
                HStack(spacing: 6) {
                    ForEach(Weekday.mondayFirst) { day in
                        let selected = draft.workdays.contains(day)
                        Button {
                            if selected { draft.workdays.remove(day) } else { draft.workdays.insert(day) }
                        } label: {
                            Text(day.shortName)
                                .font(.callout.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .background(selected ? Theme.brand : Color.secondary.opacity(0.15))
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(day.name)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            DatePicker("Entrada prevista", selection: $draft.start, displayedComponents: .hourAndMinute)
            DatePicker("Início do intervalo", selection: $draft.breakStart, displayedComponents: .hourAndMinute)
            Stepper("Intervalo: \(draft.breakDuration) min", value: $draft.breakDuration, in: 0...240, step: 15)
            DatePicker("Saída prevista", selection: $draft.end, displayedComponents: .hourAndMinute)
            let daysOff = Weekday.mondayFirst.filter { !draft.workdays.contains($0) }
            LabeledContent("Folgas na semana", value: daysOff.isEmpty ? "nenhuma" : daysOff.map(\.name).joined(separator: " e "))
            Picker("Descanso semanal remunerado (DSR)", selection: $draft.restDay) {
                ForEach(Weekday.mondayFirst) { day in
                    Text(day.name).tag(day)
                }
            }
            LabeledContent("Carga diária", value: TimeText.duration(minutes: draft.terms.dailyMinutes))
            LabeledContent("Carga semanal", value: TimeText.duration(minutes: draft.terms.weeklyMinutes))
            Toggle("Acordo escrito de compensação de jornada", isOn: $draft.hasCompensationAgreement)
            Toggle("Acordo escrito de banco de horas", isOn: $draft.hasHourBankAgreement)
            Toggle("Acordo escrito de redução do intervalo", isOn: $draft.hasBreakReductionAgreement)
        } header: {
            Text("Jornada contratual")
        } footer: {
            let warnings = draft.terms.warnings
            VStack(alignment: .leading, spacing: 4) {
                Text("Toque nos dias para marcar ou desmarcar. Os dias desmarcados são folga (pode haver mais de uma). Escolha qual deles é o descanso semanal remunerado, de preferência o domingo; trabalho nele conta em dobro, e nas demais folgas conta como hora extra.")
                if !warnings.isEmpty {
                    ForEach(warnings, id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    Text("São apenas avisos. Confirme as regras com a sua contabilidade.")
                }
            }
        }
    }
}

struct ErrorList: View {
    let errors: [String]

    var body: some View {
        if !errors.isEmpty {
            Section {
                ForEach(errors, id: \.self) { error in
                    Label(error, systemImage: "xmark.octagon.fill")
                        .foregroundStyle(.red)
                }
            }
        }
    }
}
