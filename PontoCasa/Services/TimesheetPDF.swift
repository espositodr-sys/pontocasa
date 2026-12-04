import UIKit
import PontoCasaCore

/// Dados para desenhar a folha mensal.
struct TimesheetDocument {
    var monthTitle: String
    var employerName: String
    var employerCPF: String
    var workplace: String
    var employeeName: String
    var employeeCPF: String
    var employeeRole: String
    var employeeRegistration: String
    var contractSummary: String
    var rows: [TimesheetRow]
    var summaryLines: [(String, String)]
    var adjustmentLines: [String]
    var reportID: String
    var versionLabel: String
    var issuedAt: Date
    var isPreliminary: Bool
}

/// Desenha a folha em A4 paisagem: cabeçalho repetido, todos os dias do mês com
/// espaço para assinatura diária, resumo, declaração e assinaturas.
enum TimesheetPDF {
    static let pageSize = CGSize(width: 841.89, height: 595.28)
    static let margin: CGFloat = 28
    static let headerHeight: CGFloat = 66
    static let tableHeaderHeight: CGFloat = 18
    static let rowHeight: CGFloat = 20
    static let pageFooterHeight: CGFloat = 14
    static let summaryBlockHeight: CGFloat = 136
    static let rowsOnFirstPage = 16

    static let columns: [(title: String, width: CGFloat)] = [
        ("Data", 52), ("Dia", 34), ("Entrada", 44), ("Saída int.", 44), ("Retorno", 44),
        ("Saída", 50), ("Total", 40), ("Excedente", 52), ("Observações", 246), ("Assinatura da empregada", 180),
    ]

    static let ink = UIColor.black
    static let muted = UIColor(white: 0.35, alpha: 1)
    static let grid = UIColor(white: 0.7, alpha: 1)
    static let shade = UIColor(white: 0.93, alpha: 1)
    static let brand = UIColor(red: 0.659, green: 0.333, blue: 0.157, alpha: 1)  // terracota escura

    static func font(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        .systemFont(ofSize: size, weight: weight)
    }

    // MARK: - Paginação

    private struct Layout {
        var pages: [[TimesheetRow]]
        var summaryOnNewPage: Bool
        var adjustmentsPage: Bool
        var totalPages: Int { pages.count + (summaryOnNewPage ? 1 : 0) + (adjustmentsPage ? 1 : 0) }
    }

    private static var contentTop: CGFloat { margin + headerHeight + tableHeaderHeight }
    private static var contentBottom: CGFloat { pageSize.height - margin - pageFooterHeight }

    private static func layout(_ doc: TimesheetDocument) -> Layout {
        let perPage = Int((contentBottom - contentTop) / rowHeight)
        var pages: [[TimesheetRow]] = []
        var remaining = doc.rows[...]
        let first = min(rowsOnFirstPage, perPage)
        pages.append(Array(remaining.prefix(first)))
        remaining = remaining.dropFirst(first)
        while !remaining.isEmpty {
            pages.append(Array(remaining.prefix(perPage)))
            remaining = remaining.dropFirst(perPage)
        }
        let used = CGFloat(pages.last?.count ?? 0) * rowHeight
        let spaceLeft = contentBottom - contentTop - used
        return Layout(
            pages: pages,
            summaryOnNewPage: spaceLeft < summaryBlockHeight,
            adjustmentsPage: !doc.adjustmentLines.isEmpty
        )
    }

    // MARK: - Desenho

    static func render(_ doc: TimesheetDocument) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: "Folha de ponto \(doc.monthTitle) - \(doc.employeeName)",
            kCGPDFContextCreator as String: "PontoCasa",
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize), format: format)
        let plan = layout(doc)

        return renderer.pdfData { context in
            var pageNumber = 0
            func newPage() {
                context.beginPage()
                pageNumber += 1
                drawHeader(doc)
                drawPageFooter(doc, page: pageNumber, of: plan.totalPages)
            }

            for (index, rows) in plan.pages.enumerated() {
                newPage()
                drawTableHeader(y: margin + headerHeight)
                var y = contentTop
                for row in rows {
                    drawRow(row, y: y)
                    y += rowHeight
                }
                let isLast = index == plan.pages.count - 1
                if isLast && !plan.summaryOnNewPage {
                    drawSummary(doc, top: y + 8)
                }
            }
            if plan.summaryOnNewPage {
                newPage()
                drawSummary(doc, top: margin + headerHeight + 8)
            }
            if plan.adjustmentsPage {
                newPage()
                drawAdjustments(doc, top: margin + headerHeight + 8)
            }
        }
    }

    private static func text(
        _ string: String, in rect: CGRect, font: UIFont, color: UIColor = ink,
        align: NSTextAlignment = .left, lines: Int = 1
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = lines == 1 ? .byTruncatingTail : .byWordWrapping
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        let attributed = NSAttributedString(string: string, attributes: attributes)
        let height = min(rect.height, font.lineHeight * CGFloat(lines) + 1)
        let drawRect = CGRect(x: rect.minX, y: rect.midY - height / 2, width: rect.width, height: height)
        attributed.draw(with: drawRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
    }

    private static func line(from a: CGPoint, to b: CGPoint, color: UIColor = grid, width: CGFloat = 0.5) {
        let path = UIBezierPath()
        path.move(to: a)
        path.addLine(to: b)
        path.lineWidth = width
        color.setStroke()
        path.stroke()
    }

    private static func drawHeader(_ doc: TimesheetDocument) {
        let width = pageSize.width - 2 * margin
        let x = margin
        var y = margin
        text("FOLHA MENSAL DE CONTROLE DE JORNADA — EMPREGADO DOMÉSTICO",
             in: CGRect(x: x, y: y, width: width * 0.68, height: 16), font: font(12.5, .bold), color: brand)
        text("Referência: \(doc.monthTitle)",
             in: CGRect(x: x + width * 0.6, y: y, width: width * 0.4, height: 16), font: font(11, .semibold), align: .right)
        y += 17
        if doc.isPreliminary {
            text("PRELIMINAR — sujeita a conferência e fechamento",
                 in: CGRect(x: x + width * 0.6, y: y, width: width * 0.4, height: 11), font: font(7.5, .bold), color: .systemRed, align: .right)
        }
        text("Empregador: \(doc.employerName) · CPF \(doc.employerCPF)",
             in: CGRect(x: x, y: y, width: width * 0.6, height: 11), font: font(8))
        y += 11
        var employee = "Empregada: \(doc.employeeName) · CPF \(doc.employeeCPF) · Função: \(doc.employeeRole)"
        if !doc.employeeRegistration.isEmpty { employee += " · Matrícula: \(doc.employeeRegistration)" }
        text(employee, in: CGRect(x: x, y: y, width: width, height: 11), font: font(8))
        y += 11
        text("Jornada contratual: \(doc.contractSummary)", in: CGRect(x: x, y: y, width: width, height: 11), font: font(8))
        y += 11
        text("Local de trabalho: \(doc.workplace)", in: CGRect(x: x, y: y, width: width, height: 11), font: font(8))
        line(from: CGPoint(x: x, y: margin + headerHeight - 3), to: CGPoint(x: x + width, y: margin + headerHeight - 3), color: brand, width: 1)
    }

    private static func drawTableHeader(y: CGFloat) {
        var x = margin
        let rect = CGRect(x: margin, y: y, width: pageSize.width - 2 * margin, height: tableHeaderHeight)
        shade.setFill()
        UIRectFill(rect)
        for column in columns {
            text(column.title, in: CGRect(x: x + 3, y: y, width: column.width - 6, height: tableHeaderHeight),
                 font: font(7.5, .semibold), align: column.title == "Observações" || column.title.hasPrefix("Assinatura") ? .left : .center)
            x += column.width
        }
        line(from: CGPoint(x: margin, y: y + tableHeaderHeight), to: CGPoint(x: pageSize.width - margin, y: y + tableHeaderHeight), color: muted)
    }

    private static func drawRow(_ row: TimesheetRow, y: CGFloat) {
        if row.isNonWorkingDay {
            UIColor(white: 0.965, alpha: 1).setFill()
            UIRectFill(CGRect(x: margin, y: y, width: pageSize.width - 2 * margin, height: rowHeight))
        }
        let values = [
            row.day.description.prefix(5).description, row.weekday.shortName, row.entry, row.breakStart, row.breakEnd,
            row.exit, row.total, row.excess, row.observations, "",
        ]
        var x = margin
        for (index, column) in columns.enumerated() {
            let isObservation = index == 8
            text(values[index],
                 in: CGRect(x: x + 3, y: y, width: column.width - 6, height: rowHeight),
                 font: isObservation ? font(6.5) : font(8, index < 2 ? .medium : .regular),
                 color: isObservation ? muted : ink,
                 align: isObservation ? .left : .center,
                 lines: isObservation ? 2 : 1)
            x += column.width
            line(from: CGPoint(x: x, y: y), to: CGPoint(x: x, y: y + rowHeight))
        }
        line(from: CGPoint(x: margin, y: y), to: CGPoint(x: margin, y: y + rowHeight))
        line(from: CGPoint(x: margin, y: y + rowHeight), to: CGPoint(x: pageSize.width - margin, y: y + rowHeight))
    }

    private static func drawSummary(_ doc: TimesheetDocument, top: CGFloat) {
        let width = pageSize.width - 2 * margin
        var y = top
        text("RESUMO DO MÊS", in: CGRect(x: margin, y: y, width: 200, height: 11), font: font(8.5, .bold), color: brand)
        text("\(Timesheet.adjustmentMark) horário ajustado (detalhes na página de ajustes)",
             in: CGRect(x: margin + width / 2, y: y, width: width / 2, height: 11), font: font(7), color: muted, align: .right)
        y += 13
        let columnsCount = 3
        let columnWidth = width / CGFloat(columnsCount)
        let perColumn = Int((Double(doc.summaryLines.count) / Double(columnsCount)).rounded(.up))
        for (index, item) in doc.summaryLines.enumerated() {
            let col = index / max(perColumn, 1)
            let rowIndex = index % max(perColumn, 1)
            let rect = CGRect(x: margin + CGFloat(col) * columnWidth, y: y + CGFloat(rowIndex) * 10.5, width: columnWidth - 10, height: 10.5)
            text(item.0, in: rect, font: font(7.5), color: muted)
            text(item.1, in: rect, font: font(7.5, .semibold), align: .right)
        }
        y += CGFloat(perColumn) * 10.5 + 6

        text("Declaro que tive acesso aos registros de jornada apresentados neste documento, para conferência, podendo registrar eventuais divergências ou ressalvas. Esta assinatura não representa renúncia a direitos trabalhistas.",
             in: CGRect(x: margin, y: y, width: width, height: 20), font: UIFont.italicSystemFont(ofSize: 7.5), lines: 2)
        y += 22
        text("Ressalvas:", in: CGRect(x: margin, y: y, width: 60, height: 12), font: font(7.5, .semibold))
        line(from: CGPoint(x: margin + 50, y: y + 10), to: CGPoint(x: margin + width, y: y + 10), color: muted)
        y += 22
        let sigWidth = (width - 40) / 3
        let labels = ["Local e data", "Assinatura da empregada", "Assinatura do empregador"]
        for (index, label) in labels.enumerated() {
            let x = margin + CGFloat(index) * (sigWidth + 20)
            line(from: CGPoint(x: x, y: y + 12), to: CGPoint(x: x + sigWidth, y: y + 12), color: ink)
            text(label, in: CGRect(x: x, y: y + 13, width: sigWidth, height: 10), font: font(7), color: muted, align: .center)
        }
    }

    private static func drawAdjustments(_ doc: TimesheetDocument, top: CGFloat) {
        let width = pageSize.width - 2 * margin
        var y = top
        text("AJUSTES DE MARCAÇÃO DO MÊS", in: CGRect(x: margin, y: y, width: width, height: 12), font: font(8.5, .bold), color: brand)
        y += 15
        text("Os registros originais foram preservados. Cada ajuste tem justificativa, responsável e a manifestação da empregada.",
             in: CGRect(x: margin, y: y, width: width, height: 11), font: font(7.5), color: muted)
        y += 16
        for entry in doc.adjustmentLines {
            if y > contentBottom - 22 { break }
            text(entry, in: CGRect(x: margin, y: y, width: width, height: 20), font: font(7.5), lines: 2)
            y += 21
            line(from: CGPoint(x: margin, y: y - 1), to: CGPoint(x: margin + width, y: y - 1))
        }
    }

    private static func drawPageFooter(_ doc: TimesheetDocument, page: Int, of total: Int) {
        let y = pageSize.height - margin - 8
        let width = pageSize.width - 2 * margin
        text("Emitido em \(Formatters.dateTime.string(from: doc.issuedAt)) pelo PontoCasa · Relatório \(doc.reportID) · \(doc.versionLabel)",
             in: CGRect(x: margin, y: y, width: width * 0.8, height: 10), font: font(6.5), color: muted)
        text("Página \(page) de \(total)", in: CGRect(x: margin + width * 0.8, y: y, width: width * 0.2, height: 10),
             font: font(6.5), color: muted, align: .right)
    }
}
