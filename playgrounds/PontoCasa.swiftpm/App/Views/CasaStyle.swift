import SwiftUI

/// Visual "da casa": cores e motivos inspirados no piso hidráulico azul e
/// creme, na luminária laranja, na madeira e nas cadeiras verde-sálvia.
enum Casa {
    static let sage = Color(hex: 0x8FA684)        // Verde sálvia
    static let serene = Color(hex: 0x6F8F9C)      // Azul sereno
    static let terracotta = Color(hex: 0xD37242)  // Terracota quente
    static let cream = Color(hex: 0xF7EBDC)       // Creme suave
    static let honey = Color(hex: 0xB77A4A)       // Madeira mel
    static let butter = Color(hex: 0xF3D49B)      // Amarelo manteiga (intervalo)
    static let paper = Color(hex: 0xFFFAF3)       // Cartões
    static let ink = Color(hex: 0x3E3128)         // Texto principal
    static let inkSoft = Color(hex: 0x7A6656)     // Texto secundário
    static let tileBlue = Color(hex: 0x8EA3B2)    // Piso (azul)
    static let tileDeep = Color(hex: 0x748C9C)    // Piso (azul escuro)
    static let tileCream = Color(hex: 0xF4E6CF)   // Piso (creme)
    static let lanternLight = Color(hex: 0xF59A4A)
    static let lanternDark = Color(hex: 0xC85A25)

    /// Título com serifa, como na identidade visual.
    static func title(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Cartão claro com cantos arredondados e sombra suave.
struct CasaCard: ViewModifier {
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Casa.paper)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Casa.honey.opacity(0.14), radius: 12, x: 0, y: 6)
    }
}

extension View {
    func casaCard(padding: CGFloat = 18) -> some View {
        modifier(CasaCard(padding: padding))
    }
}

/// Luminária laranja (símbolo do app).
struct LanternView: View {
    var size: CGFloat = 44
    var showsCord = true

    var body: some View {
        Canvas { ctx, canvas in
            let w = canvas.width
            let h = canvas.height
            let bodyTop = showsCord ? h * 0.18 : h * 0.04
            let rect = CGRect(x: w * 0.06, y: bodyTop, width: w * 0.88, height: h - bodyTop - h * 0.06)

            if showsCord {
                var cord = Path()
                cord.move(to: CGPoint(x: w / 2, y: 0))
                cord.addLine(to: CGPoint(x: w / 2, y: bodyTop + 1))
                ctx.stroke(cord, with: .color(Casa.ink.opacity(0.7)), lineWidth: max(1, w * 0.03))
            }

            // Brilho por baixo.
            let glow = CGRect(x: rect.midX - rect.width * 0.28, y: rect.maxY - rect.height * 0.12,
                              width: rect.width * 0.56, height: rect.height * 0.2)
            ctx.fill(Path(ellipseIn: glow), with: .color(Color(hex: 0xFFE2A8).opacity(0.9)))

            let body = Path(ellipseIn: rect)
            ctx.fill(body, with: .linearGradient(
                Gradient(colors: [Casa.lanternLight, Casa.lanternDark]),
                startPoint: CGPoint(x: rect.minX, y: rect.minY),
                endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
            ))

            // Gomos verticais.
            ctx.clip(to: body)
            for fraction in [0.22, 0.4, 0.6, 0.78] as [CGFloat] {
                let x = rect.minX + rect.width * fraction
                var rib = Path()
                rib.move(to: CGPoint(x: rect.midX, y: rect.minY))
                rib.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.maxY),
                                 control: CGPoint(x: x + (x - rect.midX) * 0.9, y: rect.midY))
                ctx.stroke(rib, with: .color(Casa.lanternDark.opacity(0.55)), lineWidth: max(0.8, w * 0.022))
            }
            // Reflexo.
            let shine = CGRect(x: rect.minX + rect.width * 0.18, y: rect.minY + rect.height * 0.14,
                               width: rect.width * 0.18, height: rect.height * 0.36)
            ctx.fill(Path(ellipseIn: shine), with: .color(.white.opacity(0.18)))
        }
        .frame(width: size, height: size * 1.05)
        .accessibilityHidden(true)
    }
}

/// Piso hidráulico azul e creme, desenhado em mosaico.
struct TilePattern: View {
    var tileSize: CGFloat = 56

    var body: some View {
        Canvas { ctx, canvas in
            let s = tileSize
            ctx.fill(Path(CGRect(origin: .zero, size: canvas)), with: .color(Casa.tileBlue))
            let cols = Int(canvas.width / s) + 2
            let rows = Int(canvas.height / s) + 2
            for row in -1..<rows {
                for col in -1..<cols {
                    let x = CGFloat(col) * s
                    let y = CGFloat(row) * s
                    let c = CGPoint(x: x + s / 2, y: y + s / 2)
                    // Triângulos mais escuros em cima e embaixo, como no piso.
                    var dark = Path()
                    dark.move(to: CGPoint(x: x, y: y))
                    dark.addLine(to: CGPoint(x: x + s, y: y))
                    dark.addLine(to: c)
                    dark.closeSubpath()
                    dark.move(to: CGPoint(x: x, y: y + s))
                    dark.addLine(to: CGPoint(x: x + s, y: y + s))
                    dark.addLine(to: c)
                    dark.closeSubpath()
                    ctx.fill(dark, with: .color(Casa.tileDeep.opacity(0.55)))
                    // Losango creme no centro.
                    let r = s * 0.27
                    var diamond = Path()
                    diamond.move(to: CGPoint(x: c.x, y: c.y - r))
                    diamond.addLine(to: CGPoint(x: c.x + r, y: c.y))
                    diamond.addLine(to: CGPoint(x: c.x, y: c.y + r))
                    diamond.addLine(to: CGPoint(x: c.x - r, y: c.y))
                    diamond.closeSubpath()
                    ctx.fill(diamond, with: .color(Casa.tileCream))
                    // Quadradinho creme no encontro dos pisos.
                    let q = s * 0.07
                    ctx.fill(Path(CGRect(x: x - q, y: y - q, width: 2 * q, height: 2 * q)), with: .color(Casa.tileCream))
                    // Rejunte.
                    var grout = Path()
                    grout.addRect(CGRect(x: x, y: y, width: s, height: s))
                    ctx.stroke(grout, with: .color(Casa.tileCream.opacity(0.6)), lineWidth: 1)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Faixa de piso que "some" no fundo creme (rodapé das telas).
struct TileFooter: View {
    var height: CGFloat = 90

    var body: some View {
        TilePattern(tileSize: 46)
            .frame(height: height)
            .mask(LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom))
    }
}

/// Logotipo: luminária + "PontoCasa".
struct BrandMark: View {
    var compact = false
    var showsTagline = true

    var body: some View {
        HStack(spacing: 10) {
            LanternView(size: compact ? 36 : 50)
            VStack(alignment: .leading, spacing: 0) {
                Text("PontoCasa")
                    .font(Casa.title(compact ? 24 : 30, weight: .bold))
                    .foregroundStyle(Casa.ink)
                    .lineLimit(1)
                    .fixedSize()
                if !compact && showsTagline {
                    Text("Controle de jornada doméstica")
                        .font(.footnote)
                        .foregroundStyle(Casa.inkSoft)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("PontoCasa")
    }
}
