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
    static let ink = Color(hex: 0x3A3A2B)         // Texto principal (oliva escuro)
    static let inkSoft = Color(hex: 0x6E6655)     // Texto secundário
    static let tileBlue = Color(hex: 0x9DB0C0)    // Piso (azul)
    static let tileDeep = Color(hex: 0x8A9FB2)    // Piso (azul escuro)
    static let tileCream = Color(hex: 0xF3E6CC)   // Piso (creme)
    static let online = Color(hex: 0x3E9A4A)       // "Conectado"
    static let lanternLight = Color(hex: 0xF59A4A)
    static let lanternDark = Color(hex: 0xC85A25)

    /// Quem fez o app (rodapé do menu, como no modelo).
    static let authors = "Emanuel &\nMaria Clara\nEsposito"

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

/// Luminária japonesa de tecido da sala (símbolo do app).
/// A imagem é gerada por scripts/arte/lantern.py.
struct LanternView: View {
    var size: CGFloat = 44

    var body: some View {
        Image("Lantern")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size)
            .shadow(color: Casa.lanternLight.opacity(0.35), radius: size * 0.18, y: size * 0.06)
            .accessibilityHidden(true)
    }
}

/// Piso hidráulico da casa: ladrilho azul com losango creme no centro,
/// diagonais finas e quadradinhos creme no encontro dos ladrilhos.
struct TilePattern: View {
    var tileSize: CGFloat = 56

    var body: some View {
        Canvas { ctx, canvas in
            let s = tileSize
            ctx.fill(Path(CGRect(origin: .zero, size: canvas)), with: .color(Casa.tileBlue))
            let cols = Int(canvas.width / s) + 2
            let rows = Int(canvas.height / s) + 2
            let line = GraphicsContext.Shading.color(Casa.tileCream.opacity(0.85))
            for row in -1..<rows {
                for col in -1..<cols {
                    let x = CGFloat(col) * s
                    let y = CGFloat(row) * s
                    let c = CGPoint(x: x + s / 2, y: y + s / 2)
                    // Gomos de cima e de baixo num azul um pouco mais fundo.
                    var deep = Path()
                    deep.move(to: CGPoint(x: x, y: y))
                    deep.addLine(to: CGPoint(x: x + s, y: y))
                    deep.addLine(to: c)
                    deep.closeSubpath()
                    deep.move(to: CGPoint(x: x, y: y + s))
                    deep.addLine(to: CGPoint(x: x + s, y: y + s))
                    deep.addLine(to: c)
                    deep.closeSubpath()
                    ctx.fill(deep, with: .color(Casa.tileDeep))
                    // Diagonais finas.
                    var diagonals = Path()
                    diagonals.move(to: CGPoint(x: x, y: y))
                    diagonals.addLine(to: CGPoint(x: x + s, y: y + s))
                    diagonals.move(to: CGPoint(x: x + s, y: y))
                    diagonals.addLine(to: CGPoint(x: x, y: y + s))
                    ctx.stroke(diagonals, with: line, lineWidth: max(0.6, s * 0.016))
                    // Losango creme.
                    let r = s * 0.30
                    var diamond = Path()
                    diamond.move(to: CGPoint(x: c.x, y: c.y - r))
                    diamond.addLine(to: CGPoint(x: c.x + r, y: c.y))
                    diamond.addLine(to: CGPoint(x: c.x, y: c.y + r))
                    diamond.addLine(to: CGPoint(x: c.x - r, y: c.y))
                    diamond.closeSubpath()
                    ctx.fill(diamond, with: .color(Casa.tileCream))
                    // Quadradinho creme no encontro de quatro ladrilhos.
                    let q = s * 0.09
                    var corner = Path()
                    corner.move(to: CGPoint(x: x, y: y - q))
                    corner.addLine(to: CGPoint(x: x + q, y: y))
                    corner.addLine(to: CGPoint(x: x, y: y + q))
                    corner.addLine(to: CGPoint(x: x - q, y: y))
                    corner.closeSubpath()
                    ctx.fill(corner, with: .color(Casa.tileCream))
                    // Rejunte.
                    ctx.stroke(Path(CGRect(x: x, y: y, width: s, height: s)), with: line, lineWidth: max(0.8, s * 0.02))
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

/// Canto de piso em diagonal, que se desfaz no creme (como no modelo).
struct TileCorner: View {
    var leading = false
    var tileSize: CGFloat = 52

    var body: some View {
        TilePattern(tileSize: tileSize)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.42),
                        .init(color: .black.opacity(0.45), location: 0.62),
                        .init(color: .black.opacity(0.75), location: 1),
                    ],
                    startPoint: leading ? .topTrailing : .topLeading,
                    endPoint: leading ? .bottomLeading : .bottomTrailing
                )
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Logotipo: luminária + "PontoCasa".
struct BrandMark: View {
    var compact = false
    var showsTagline = true
    /// Luminária em cima e nome embaixo, centralizados (menu lateral do iPad).
    var stacked = false

    var body: some View {
        if stacked {
            VStack(spacing: 6) {
                LanternView(size: 76)
                Text("PontoCasa")
                    .font(Casa.title(30, weight: .bold))
                    .foregroundStyle(Casa.ink)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("PontoCasa")
        } else {
            inline
        }
    }

    private var inline: some View {
        HStack(spacing: 10) {
            LanternView(size: compact ? 40 : 54)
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
