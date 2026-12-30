import AppKit
import SwiftUI

/// TrashPanda's palette, type and shared controls. The rules behind them live in DESIGN.md.
enum TPTheme {
    private static func adaptive(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? ns(dark, darkAlpha)
                : ns(light, lightAlpha)
        })
    }

    private static func ns(_ hex: UInt32, _ alpha: CGFloat) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    static func fixed(_ hex: UInt32, _ alpha: CGFloat = 1) -> Color {
        Color(nsColor: ns(hex, alpha))
    }

    // MARK: Brand, sampled from the app icon. Same in light and dark.

    static let blaze = fixed(0xFF7A00)
    static let blazeDeep = fixed(0xE85D00)
    static let soot = fixed(0x171314)
    static let bone = fixed(0xFFF8F0)

    // MARK: Safety colors. Fills carry soot text; the *Text versions are for type on a card.

    static let acid = fixed(0x8CF01E)
    static let mustard = fixed(0xFFCB1F)
    static let sky = fixed(0x8FB4FF)

    static let acidText = adaptive(light: 0x2F7A00, dark: 0x8CF01E)
    static let mustardText = adaptive(light: 0x8A5A00, dark: 0xFFCB1F)
    static let skyText = adaptive(light: 0x2B55C4, dark: 0x8FB4FF)
    static let dangerText = adaptive(light: 0xC22412, dark: 0xFF7B66)

    // MARK: Surfaces

    static let canvasBackground = adaptive(light: 0xEFEDEB, dark: 0x141112)
    static let sidebarBackground = adaptive(light: 0xE5E2DF, dark: 0x0E0C0D)
    static let headerBackground = adaptive(light: 0xF8F7F6, dark: 0x1A1718)
    static let cardSurface = adaptive(light: 0xFFFFFF, dark: 0x211D1E)
    static let cardHoverSurface = adaptive(light: 0xFFFFFF, dark: 0x2A2526)
    static let subtleSurface = adaptive(light: 0x171314, dark: 0xFFFFFF, lightAlpha: 0.07, darkAlpha: 0.09)
    static let cardBorder = adaptive(light: 0x171314, dark: 0xFFFFFF, lightAlpha: 0.10, darkAlpha: 0.09)
    static let cardHoverBorder = adaptive(light: 0x171314, dark: 0xFFFFFF, lightAlpha: 0.30, darkAlpha: 0.28)
    static let divider = adaptive(light: 0x171314, dark: 0xFFFFFF, lightAlpha: 0.10, darkAlpha: 0.08)
    /// Soot in light mode, bone in dark.
    static let ink = adaptive(light: 0x171314, dark: 0xF6F1ED)
    static let slateBar = adaptive(light: 0xA39C99, dark: 0x5C5557)

    static let blazeGradient = LinearGradient(colors: [blaze, blazeDeep], startPoint: .top, endPoint: .bottom)

    static let spring = Animation.spring(response: 0.34, dampingFraction: 0.68)
}

enum TPFont {
    /// Fat street-poster type for headlines and big numbers.
    static func poster(_ size: CGFloat) -> Font {
        Font.system(size: size, weight: .black).width(.compressed)
    }

    static func title(_ size: CGFloat) -> Font {
        Font.system(size: size, weight: .heavy).width(.condensed)
    }
}

/// System-level motion preference. Everything that moves checks this first.
enum Motion {
    static var reduced: Bool {
        #if DEBUG
        // GitHub's Macs have Reduce Motion on. The photo tour needs to see the animations too.
        if ProcessInfo.processInfo.environment["TRASHPANDA_MOTION"] != nil { return false }
        #endif
        return NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }
}

func clamp(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
    min(high, max(low, value))
}

/// Runs a main-actor closure after a delay.
@MainActor
func after(_ seconds: Double, _ action: @escaping @MainActor () -> Void) {
    Task { @MainActor in
        try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
        action()
    }
}

// MARK: - Hover

/// Lightweight hover state using ObservableObject (avoids SwiftUIMacros @State plugin requirement in CLT-only builds).
final class HoverState: ObservableObject {
    @Published var isHovered = false
}

struct HoverCardModifier: ViewModifier {
    var accent: Color? = nil
    var cornerRadius: CGFloat = 16
    @StateObject private var hover = HoverState()

    func body(content: Content) -> some View {
        content
            .background(hover.isHovered ? TPTheme.cardHoverSurface : TPTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: hover.isHovered && accent != nil ? 2 : 1)
            )
            .animation(.easeOut(duration: 0.15), value: hover.isHovered)
            .onHover { hover.isHovered = $0 }
    }

    private var borderColor: Color {
        guard hover.isHovered else { return TPTheme.cardBorder }
        return accent ?? TPTheme.cardHoverBorder
    }
}

struct HoverRowModifier: ViewModifier {
    var isSelected: Bool = false
    var accent: Color = TPTheme.acid
    var cornerRadius: CGFloat = 11
    @StateObject private var hover = HoverState()

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(isSelected ? accent : Color.clear, lineWidth: 2)
            )
            .animation(.easeOut(duration: 0.12), value: hover.isHovered)
            .animation(.easeOut(duration: 0.12), value: isSelected)
            .onHover { hover.isHovered = $0 }
    }

    private var backgroundColor: Color {
        if isSelected { return TPTheme.cardSurface }
        return hover.isHovered ? TPTheme.subtleSurface : Color.clear
    }
}

extension View {
    func tpHoverCard(accent: Color? = nil, cornerRadius: CGFloat = 16) -> some View {
        modifier(HoverCardModifier(accent: accent, cornerRadius: cornerRadius))
    }

    func tpHoverRow(isSelected: Bool = false, accent: Color = TPTheme.acid, cornerRadius: CGFloat = 11) -> some View {
        modifier(HoverRowModifier(isSelected: isSelected, accent: accent, cornerRadius: cornerRadius))
    }
}

// MARK: - Buttons

/// A chunky key with a solid lower edge. It physically drops when pressed.
struct ChunkyButtonStyle: ButtonStyle {
    enum Kind {
        case soot, acid, card, onBlaze
    }

    var kind: Kind = .card
    var large = false
    /// Custom styles don't dim themselves, so callers pass the disabled state in.
    var dimmed = false

    func makeBody(configuration: Configuration) -> some View {
        ChunkyButtonBody(label: configuration.label, pressed: configuration.isPressed, kind: kind, large: large, dimmed: dimmed)
    }
}

private struct ChunkyButtonBody<Label: View>: View {
    let label: Label
    let pressed: Bool
    let kind: ChunkyButtonStyle.Kind
    let large: Bool
    let dimmed: Bool
    @StateObject private var hover = HoverState()

    private var edge: CGFloat { large ? 4 : 3 }

    private var face: Color {
        switch kind {
        case .soot: return TPTheme.soot
        case .acid: return TPTheme.acid
        case .card: return TPTheme.cardSurface
        case .onBlaze: return TPTheme.bone
        }
    }

    private var side: Color {
        switch kind {
        case .soot: return .black.opacity(0.5)
        case .acid: return TPTheme.fixed(0x4C8F05)
        case .card: return TPTheme.cardHoverBorder
        case .onBlaze: return TPTheme.fixed(0xBFAFA2)
        }
    }

    private var ink: Color {
        switch kind {
        case .soot: return TPTheme.bone
        case .acid, .onBlaze: return TPTheme.soot
        case .card: return Color.primary
        }
    }

    private var drop: CGFloat {
        if pressed { return edge }
        return hover.isHovered && !dimmed ? -1 : 0
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        label
            .font(.system(size: large ? 15 : 13, weight: .bold))
            .foregroundStyle(ink)
            .lineLimit(1)
            .padding(.horizontal, large ? 20 : 13)
            .padding(.vertical, large ? 12 : 7)
            .background(shape.fill(face))
            .overlay(shape.stroke(kind == .card ? TPTheme.cardBorder : Color.clear, lineWidth: 1))
            .offset(y: drop)
            .background(shape.fill(side).offset(y: edge))
            .padding(.bottom, edge)
            .compositingGroup()
            .opacity(dimmed ? 0.42 : 1)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
            .animation(.easeOut(duration: 0.12), value: hover.isHovered)
            .onHover { hover.isHovered = $0 }
    }
}

// MARK: - Small shared pieces

/// Solid safety label. Color is never the only signal: the words are always there.
struct SafetyPill: View {
    let safety: SafetyLevel

    var body: some View {
        Text(safety.label)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(TPTheme.soot)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(safety.color)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// Item icon on a solid safety-colored tile.
struct ItemTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 32

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .bold))
            .foregroundStyle(TPTheme.soot)
            .frame(width: size, height: size)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// How big an item is next to the biggest one in view.
struct ProportionalSizeBar: View {
    let bytes: Int64
    let maxBytes: Int64
    let color: Color
    var width: CGFloat = 64
    var height: CGFloat = 5

    private var fraction: Double {
        guard maxBytes > 0, bytes > 0 else { return 0 }
        return min(1.0, max(0.06, Double(bytes) / Double(maxBytes)))
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(TPTheme.subtleSurface)
            Capsule().fill(color).frame(width: width * fraction)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}
