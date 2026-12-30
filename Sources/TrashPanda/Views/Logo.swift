import AppKit
import SwiftUI

/// The logo artwork, straight from Resources/AppIcon.png.
/// It is never redrawn, recolored, distorted or dressed up. Things may fly past it; nothing sits on it.
@MainActor
enum Logo {
    static let image: NSImage? = {
        for (name, kind) in [("TrashPandaMascot", "png"), ("AppIcon", "icns")] {
            if let url = Bundle.main.url(forResource: name, withExtension: kind), let image = NSImage(contentsOf: url) {
                return image
            }
        }
        return nil
    }()

    static let edges = LogoEdges(image)

    /// Where food disappears, just behind the rim, as a fraction of the artwork.
    nonisolated static func mouth(in art: CGRect) -> CGPoint {
        CGPoint(x: art.midX, y: art.minY + art.height * 0.478)
    }

    /// Left and right sides of the can.
    nonisolated static func canEdges(_ art: CGRect) -> ClosedRange<CGFloat> {
        (art.minX + art.width * 0.21)...(art.minX + art.width * 0.79)
    }

    /// The can and the raccoon, without the empty backdrop around them.
    nonisolated static func body(in art: CGRect) -> CGRect {
        CGRect(x: art.minX + art.width * 0.2, y: art.minY + art.height * 0.2, width: art.width * 0.6, height: art.height * 0.72)
    }
}

/// Colors along the artwork's outer edge, so a scene can carry on its backdrop without touching the image.
struct LogoEdges {
    private(set) var top: [Color] = [TPTheme.blaze, TPTheme.blaze]
    private(set) var bottom: [Color] = [TPTheme.blazeDeep, TPTheme.blazeDeep]
    private(set) var left: [Color] = [TPTheme.blaze, TPTheme.blazeDeep]
    private(set) var right: [Color] = [TPTheme.blaze, TPTheme.blazeDeep]

    init(_ image: NSImage?) {
        let n = 64
        guard let cg = image?.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return }
        context.interpolationQuality = .high
        context.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
        guard let data = context.data else { return }
        let bytes = data.bindMemory(to: UInt8.self, capacity: n * n * 4)
        func color(_ x: Int, _ y: Int) -> Color {
            let i = (y * n + x) * 4
            return Color(.sRGB, red: Double(bytes[i]) / 255, green: Double(bytes[i + 1]) / 255, blue: Double(bytes[i + 2]) / 255)
        }
        // Every fourth sample is plenty, and it hides the grain. Both corners are always in.
        let steps = Array(stride(from: 0, to: n - 1, by: 4)) + [n - 1]
        top = steps.map { color($0, 0) }
        bottom = steps.map { color($0, n - 1) }
        left = steps.map { color(0, $0) }
        right = steps.map { color(n - 1, $0) }
    }
}

/// The whole artwork at `art`, uncropped, with its backdrop continued out to the edges of the scene.
struct LogoScene: View {
    let size: CGSize
    let art: CGRect

    var body: some View {
        let edges = Logo.edges
        let height = max(1, size.height)
        let start = UnitPoint(x: 0.5, y: art.minY / height)
        let end = UnitPoint(x: 0.5, y: art.maxY / height)
        ZStack(alignment: .topLeading) {
            strip(edges.left, start, end, CGRect(x: 0, y: 0, width: art.midX, height: size.height))
            strip(edges.right, start, end, CGRect(x: art.midX, y: 0, width: size.width - art.midX, height: size.height))
            strip(edges.top, .leading, .trailing, CGRect(x: art.minX, y: 0, width: art.width, height: art.midY))
            strip(edges.bottom, .leading, .trailing, CGRect(x: art.minX, y: art.midY, width: art.width, height: size.height - art.midY))
            if let image = Logo.image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: art.width, height: art.height)
                    .offset(x: art.minX, y: art.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel("The TrashPanda raccoon, glaring over the rim of a trash can")
    }

    private func strip(_ colors: [Color], _ start: UnitPoint, _ end: UnitPoint, _ rect: CGRect) -> some View {
        LinearGradient(colors: colors, startPoint: start, endPoint: end)
            .frame(width: max(0, rect.width), height: max(0, rect.height))
            .offset(x: rect.minX, y: rect.minY)
    }
}

/// The logo as an app icon tile.
struct LogoTile: View {
    var size: CGFloat = 46

    var body: some View {
        Group {
            if let image = Logo.image {
                Image(nsImage: image).resizable().interpolation(.high)
            } else {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: size * 0.6))
                    .foregroundStyle(TPTheme.soot)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(TPTheme.blaze)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// What he's saying. Sits in the empty backdrop above his ears, tail pointing down at him.
struct SpeechBubble: View {
    let text: String
    let art: CGRect

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(TPTheme.soot)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 17)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(TPTheme.bone))
            .overlay(alignment: .bottom) {
                Path { p in
                    p.move(to: .zero)
                    p.addLine(to: CGPoint(x: 18, y: 0))
                    p.addLine(to: CGPoint(x: 9, y: 10))
                    p.closeSubpath()
                }
                .fill(TPTheme.bone)
                .frame(width: 18, height: 10)
                .offset(y: 9)
            }
            .id(text)
            .transition(Motion.reduced ? .opacity : .scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
            .frame(width: art.width * 0.78, height: max(40, art.height * 0.2 - 14), alignment: .bottom)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: text)
            .offset(x: art.midX - art.width * 0.39, y: art.minY)
            .allowsHitTesting(false)
            .accessibilityAddTraits(.updatesFrequently)
    }
}
