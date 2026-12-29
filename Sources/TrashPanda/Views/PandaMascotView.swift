import AppKit
import SwiftUI

/// Visual mood for the TrashPanda raccoon mascot.
enum PandaMood: Equatable {
    case ready
    case sniffing
    case jackpot
    case hungry
    case nom
    case cancelled

    var ringColor: Color {
        switch self {
        case .ready: return TPTheme.slateBar
        case .sniffing: return TPTheme.amber
        case .jackpot: return TPTheme.emerald
        case .hungry: return TPTheme.indigo
        case .nom: return TPTheme.electricLime
        case .cancelled: return TPTheme.slateBar
        }
    }

    var badgeIcon: String? {
        switch self {
        case .ready: return nil
        case .sniffing: return "magnifyingglass"
        case .jackpot: return "sparkles"
        case .hungry: return "checkmark"
        case .nom: return "checkmark.circle.fill"
        case .cancelled: return "pause.fill"
        }
    }
}

/// Loads the bundled TrashPanda artwork once and caches it.
private enum MascotArtwork {
    static let image: NSImage? = {
        if let url = Bundle.main.url(forResource: "TrashPandaMascot", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }()
}

/// Renders the TrashPanda icon inside a sleek macOS squircle with mood-reactive rim glow.
struct PandaMascotView: View {
    var size: CGFloat = 56
    var mood: PandaMood = .ready
    var showBadge: Bool = true

    private var cornerRadius: CGFloat {
        size * 0.24
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let nsImage = MascotArtwork.image {
                    Image(nsImage: nsImage)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        Color(red: 0.08, green: 0.10, blue: 0.13)
                        Image(systemName: "trash.circle.fill")
                            .font(.system(size: size * 0.5, weight: .semibold))
                            .foregroundStyle(TPTheme.electricLime)
                    }
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(mood.ringColor.opacity(mood == .ready ? 0.25 : 0.72), lineWidth: 1.5)
            )
            .shadow(color: mood.ringColor.opacity(mood == .ready ? 0.08 : 0.26), radius: 8, x: 0, y: 2)

            if showBadge, let icon = mood.badgeIcon {
                ZStack {
                    Circle()
                        .fill(TPTheme.headerBackground)
                        .frame(width: max(18, size * 0.34), height: max(18, size * 0.34))
                    Circle()
                        .fill(mood.ringColor)
                        .frame(width: max(14, size * 0.27), height: max(14, size * 0.27))
                    Image(systemName: icon)
                        .font(.system(size: max(8, size * 0.14), weight: .bold))
                        .foregroundStyle(.white)
                }
                .offset(x: 4, y: 4)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("TrashPanda mascot")
    }
}
