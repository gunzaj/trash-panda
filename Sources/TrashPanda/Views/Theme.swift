import AppKit
import SwiftUI

/// Cohesive indie-Mac palette & tactile UI modifiers (adaptive Light & Dark mode).
enum TPTheme {
    // MARK: - Accent Palette

    /// Electric Emerald — Safe Snacks
    static let emerald = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.10, green: 0.80, blue: 0.52, alpha: 1.0)
            : NSColor(srgbRed: 0.04, green: 0.60, blue: 0.40, alpha: 1.0)
    })

    /// Electric Lime — Raccoon Eye Glow
    static let electricLime = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.55, green: 0.90, blue: 0.18, alpha: 1.0)
            : NSColor(srgbRed: 0.36, green: 0.66, blue: 0.08, alpha: 1.0)
    })

    /// Vivid Caution Amber — Chewy / Sniff First
    static let amber = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.98, green: 0.68, blue: 0.16, alpha: 1.0)
            : NSColor(srgbRed: 0.83, green: 0.48, blue: 0.04, alpha: 1.0)
    })

    /// Crisp Cobalt-Indigo — Not Food (Personal Files)
    static let indigo = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.45, green: 0.54, blue: 0.98, alpha: 1.0)
            : NSColor(srgbRed: 0.28, green: 0.35, blue: 0.85, alpha: 1.0)
    })

    /// Neutral Slate — Used (Other) disk segment
    static let slateBar = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.38, green: 0.43, blue: 0.52, alpha: 1.0)
            : NSColor(srgbRed: 0.56, green: 0.61, blue: 0.69, alpha: 1.0)
    })

    // MARK: - Adaptive Surfaces

    static let canvasBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.085, green: 0.095, blue: 0.115, alpha: 1.0)
            : NSColor(srgbRed: 0.960, green: 0.966, blue: 0.976, alpha: 1.0)
    })

    static let sidebarBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.068, green: 0.076, blue: 0.094, alpha: 1.0)
            : NSColor(srgbRed: 0.928, green: 0.937, blue: 0.952, alpha: 1.0)
    })

    static let headerBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.100, green: 0.112, blue: 0.136, alpha: 1.0)
            : NSColor(srgbRed: 0.985, green: 0.988, blue: 0.994, alpha: 1.0)
    })

    static let cardSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.125, green: 0.140, blue: 0.170, alpha: 1.0)
            : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
    })

    static let cardHoverSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.150, green: 0.168, blue: 0.204, alpha: 1.0)
            : NSColor(srgbRed: 0.990, green: 0.994, blue: 1.0, alpha: 1.0)
    })

    static let subtleSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.16, green: 0.18, blue: 0.22, alpha: 0.72)
            : NSColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 0.90)
    })

    static let cardBorder = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.085)
            : NSColor(srgbRed: 0.08, green: 0.12, blue: 0.20, alpha: 0.085)
    })

    static let cardHoverBorder = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.18)
            : NSColor(srgbRed: 0.08, green: 0.12, blue: 0.20, alpha: 0.18)
    })

    static let divider = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.08)
            : NSColor(srgbRed: 0.08, green: 0.12, blue: 0.20, alpha: 0.09)
    })

    /// Rich midnight-graphite hero card (works cleanly in both Light & Dark mode).
    static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.085, green: 0.105, blue: 0.135),
            Color(red: 0.115, green: 0.145, blue: 0.185)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let heroEmerald = Color(red: 0.16, green: 0.86, blue: 0.56)
    static let heroLime = Color(red: 0.62, green: 0.94, blue: 0.24)
}

// MARK: - Tactile Hover Modifiers

/// Lightweight hover state using ObservableObject (avoids SwiftUIMacros @State plugin requirement in CLT-only builds).
final class HoverState: ObservableObject {
    @Published var isHovered = false
}

struct HoverCardModifier: ViewModifier {
    var accent: Color? = nil
    var cornerRadius: CGFloat = 14
    @StateObject private var hover = HoverState()

    func body(content: Content) -> some View {
        content
            .background(hover.isHovered ? TPTheme.cardHoverSurface : TPTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        hover.isHovered
                            ? (accent?.opacity(0.45) ?? TPTheme.cardHoverBorder)
                            : (accent?.opacity(0.20) ?? TPTheme.cardBorder),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: Color.black.opacity(hover.isHovered ? 0.12 : 0.05),
                radius: hover.isHovered ? 10 : 4,
                x: 0,
                y: hover.isHovered ? 4 : 1
            )
            .animation(.easeOut(duration: 0.15), value: hover.isHovered)
            .onHover { hovering in
                hover.isHovered = hovering
            }
    }
}

struct HoverRowModifier: ViewModifier {
    var isSelected: Bool = false
    var accent: Color = TPTheme.emerald
    var cornerRadius: CGFloat = 10
    @StateObject private var hover = HoverState()

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
            .animation(.easeOut(duration: 0.12), value: hover.isHovered)
            .animation(.easeOut(duration: 0.12), value: isSelected)
            .onHover { hovering in
                hover.isHovered = hovering
            }
    }

    private var backgroundColor: Color {
        if isSelected {
            return accent.opacity(0.13)
        }
        if hover.isHovered {
            return TPTheme.subtleSurface
        }
        return Color.clear
    }

    private var borderColor: Color {
        if isSelected {
            return accent.opacity(0.32)
        }
        if hover.isHovered {
            return TPTheme.cardBorder
        }
        return Color.clear
    }
}

extension View {
    func tpHoverCard(accent: Color? = nil, cornerRadius: CGFloat = 14) -> some View {
        modifier(HoverCardModifier(accent: accent, cornerRadius: cornerRadius))
    }

    func tpHoverRow(isSelected: Bool = false, accent: Color = TPTheme.emerald, cornerRadius: CGFloat = 10) -> some View {
        modifier(HoverRowModifier(isSelected: isSelected, accent: accent, cornerRadius: cornerRadius))
    }
}

// MARK: - Reusable Micro-Components

/// Teenage Engineering-inspired angled caution-stripe accent bar.
struct CautionStripeBar: View {
    let color: Color
    var width: CGFloat = 6

    var body: some View {
        Canvas { context, size in
            let stripeWidth: CGFloat = 6
            let spacing: CGFloat = 12
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color.opacity(0.24)))

            var y: CGFloat = -size.width
            while y < size.height + size.width {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y + size.width))
                path.addLine(to: CGPoint(x: size.width, y: y + size.width + stripeWidth))
                path.addLine(to: CGPoint(x: 0, y: y + stripeWidth))
                path.closeSubpath()
                context.fill(path, with: .color(color))
                y += spacing
            }
        }
        .frame(width: width)
    }
}

/// Crisp capsule safety badge shared across Overview, Lists, Inspector, and Confirmation sheet.
struct SafetyPill: View {
    let safety: SafetyLevel

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(safety.color)
                .frame(width: 6, height: 6)
            Text(safety.label)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(safety.badgeBackground)
        .foregroundStyle(safety.color)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(safety.color.opacity(0.25), lineWidth: 0.75)
        )
    }
}

/// Subtle proportional horizontal bar showing how big an item is compared to the biggest item in view.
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
            Capsule()
                .fill(color.opacity(0.14))
            Capsule()
                .fill(color.opacity(0.85))
                .frame(width: width * fraction)
        }
        .frame(width: width, height: height)
    }
}
