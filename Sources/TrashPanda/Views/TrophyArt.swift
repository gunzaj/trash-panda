import SwiftUI

/// The six things he drags home, one per rank. Drawn in a 100 × 96 box, standing on its bottom edge.
struct TrophyArt: View {
    let rank: Int
    let locked: Bool
    @StateObject private var hover = HoverState()

    var body: some View {
        Canvas { context, size in
            var g = context
            let scale = min(size.width / 100, size.height / 96)
            g.translateBy(x: (size.width - 100 * scale) / 2, y: size.height - 96 * scale)
            g.scaleBy(x: scale, y: scale)
            Self.draw(g, rank: rank, locked: locked)
        }
        .rotationEffect(.degrees(hover.isHovered ? -5 : 0), anchor: .bottom)
        .scaleEffect(hover.isHovered ? 1.06 : 1, anchor: .bottom)
        .animation(.spring(response: 0.3, dampingFraction: 0.45), value: hover.isHovered)
        .onHover { hover.isHovered = $0 }
    }

    nonisolated private static func draw(_ g: GraphicsContext, rank: Int, locked: Bool) {
        func fill(_ path: Path, _ hex: UInt32) {
            g.fill(path, with: .color(TPTheme.fixed(locked ? 0xA34900 : hex)))
        }
        func line(_ path: Path, _ hex: UInt32, _ width: CGFloat) {
            g.stroke(path, with: .color(TPTheme.fixed(locked ? 0xA34900 : hex)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
        }
        func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ry: CGFloat? = nil) -> Path {
            let v = ry ?? r
            return Path(ellipseIn: CGRect(x: x - r, y: y - v, width: r * 2, height: v * 2))
        }
        func shape(_ points: [(CGFloat, CGFloat)]) -> Path {
            Path { p in
                p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
                p.closeSubpath()
            }
        }
        /// Points alternating between two radii: a crimped cap or a star.
        func burst(_ x: CGFloat, _ y: CGFloat, _ count: Int, _ outer: CGFloat, _ inner: CGFloat) -> Path {
            shape((0..<count * 2).map { index in
                let angle = Double(index) * .pi / Double(count) - .pi / 2
                let r = index.isMultiple(of: 2) ? outer : inner
                return (x + r * CGFloat(cos(angle)), y + r * CGFloat(sin(angle)))
            })
        }

        switch rank {
        case 0: // Tin can
            fill(box(28, 30, 44, 66, 5), 0xCFD3D6)
            fill(box(28, 46, 44, 32), 0xE23B2E)
            fill(dot(50, 62, 9), 0xFFF8F0)
            fill(dot(50, 30, 22, 6), 0x8C9296)
            fill(shape([(34, 28), (60, 8), (74, 20)]), 0xE6E9EB)
        case 1: // Bottle cap
            fill(burst(50, 64, 18, 32, 27.5), 0xD8302A)
            fill(dot(50, 64, 20), 0xFFF8F0)
            fill(burst(50, 64, 5, 14, 6), 0xD8302A)
        case 2: // Bin lid
            line(Path { p in
                p.move(to: CGPoint(x: 38, y: 56))
                p.addLine(to: CGPoint(x: 38, y: 47))
                p.addQuadCurve(to: CGPoint(x: 44, y: 41), control: CGPoint(x: 38, y: 41))
                p.addLine(to: CGPoint(x: 56, y: 41))
                p.addQuadCurve(to: CGPoint(x: 62, y: 47), control: CGPoint(x: 62, y: 41))
                p.addLine(to: CGPoint(x: 62, y: 56))
            }, 0x2C2A2E, 7)
            fill(Path { p in
                p.move(to: CGPoint(x: 8, y: 88))
                p.addCurve(to: CGPoint(x: 92, y: 88), control1: CGPoint(x: 14, y: 43), control2: CGPoint(x: 86, y: 43))
                p.closeSubpath()
            }, 0x4C4A4F)
            line(Path { p in
                p.move(to: CGPoint(x: 21, y: 80))
                p.addQuadCurve(to: CGPoint(x: 43, y: 63), control: CGPoint(x: 27, y: 66))
            }, 0x8D8A92, 5)
            fill(box(4, 86, 92, 10, 5), 0x2C2A2E)
        case 3: // Traffic cone
            fill(shape([(44, 12), (56, 12), (76, 88), (24, 88)]), 0xFF4A1C)
            fill(shape([(38.5, 33), (61.5, 33), (66, 50), (34, 50)]), 0xFFF8F0)
            fill(shape([(30, 65), (70, 65), (73.5, 78), (26.5, 78)]), 0xFFF8F0)
            fill(box(12, 86, 76, 10, 4), 0xC42F0A)
        case 4: // Street lamp
            fill(box(46, 28, 8, 64), 0x2C2A2E)
            fill(box(34, 88, 32, 8, 3), 0x2C2A2E)
            fill(shape([(34, 10), (66, 10), (60, 36), (40, 36)]), 0xFFCB1F)
            fill(shape([(30, 10), (50, 1), (70, 10)]), 0x2C2A2E)
            fill(box(38, 35, 24, 5, 2), 0x2C2A2E)
        default: // Crown
            fill(shape([(12, 38), (31, 55), (50, 24), (69, 55), (88, 38), (80, 84), (20, 84)]), 0xFFCB1F)
            fill(box(18, 82, 64, 14, 4), 0xD99A00)
            fill(dot(12, 36, 6), 0x8CF01E)
            fill(dot(50, 22, 7), 0x8CF01E)
            fill(dot(88, 36, 6), 0x8CF01E)
            fill(dot(50, 89, 4), 0xFFF8F0)
        }
    }
}
