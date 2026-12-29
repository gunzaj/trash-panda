import SwiftUI

/// What the raccoon is feeling. Set from the app's state, turned into muscles by `RaccoonRig`.
enum PandaMood: Equatable {
    case ready, sniffing, jackpot, hungry, nom, cancelled

    /// A flattering still for small sizes, where nothing animates.
    var portrait: RaccoonPose {
        switch self {
        case .ready: return RaccoonPose(rise: 0.3, angry: 0.7)
        case .sniffing: return RaccoonPose(rise: 0.7, lookX: 0.6, lookY: 0.3, angry: 0, tilt: 0.08)
        case .jackpot: return RaccoonPose(rise: 0.65, angry: 0.1, mouth: 0.35, pupil: 1.15)
        case .hungry: return RaccoonPose(rise: 0.45, lid: 0.4, angry: -0.3, earLeft: 0.2, earRight: 0.2)
        case .nom: return RaccoonPose(rise: 0.85, angry: 0, puff: 1, happy: 0.85)
        case .cancelled: return RaccoonPose(rise: 0.12, angry: 1)
        }
    }
}

/// Holds one raccoon's rig between redraws.
@MainActor
final class RaccoonHolder: ObservableObject {
    let rig = RaccoonRig()
    let anchor = ScreenAnchor()
}

/// The raccoon, alive: eyes on your pointer, breathing, blinking. Sized to the 240 × 270 art box.
struct LiveRaccoon: View {
    let rig: RaccoonRig
    let anchor: ScreenAnchor
    let mood: PandaMood
    var hat: RaccoonHat = .none
    var height: CGFloat = 270
    @ObservedObject private var activity = AppActivity.shared

    private var scale: CGFloat { height / RaccoonArt.box.height }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !activity.isActive)) { timeline in
            let pose = nextPose(timeline.date)
            Canvas { context, _ in
                var g = context
                g.scaleBy(x: scale, y: scale)
                RaccoonArt.draw(g, pose: pose, hat: hat)
            }
        }
        .frame(width: RaccoonArt.box.width * scale, height: height)
        .background(ScreenAnchorView(anchor: anchor))
        .accessibilityElement()
        .accessibilityLabel("The TrashPanda raccoon")
    }

    private func nextPose(_ date: Date) -> RaccoonPose {
        rig.mood = mood
        let cursor = anchor.cursor().map { CGPoint(x: $0.x / scale, y: $0.y / scale) }
        return rig.step(date, cursor: cursor)
    }
}

/// Small mascot on an orange tile, like the app icon. Still by default; `live` makes him watch you.
struct PandaMascotView: View {
    var size: CGFloat = 56
    var mood: PandaMood = .ready
    var hat: RaccoonHat = .none
    var live = false
    @StateObject private var holder = RaccoonHolder()

    // Zoom on the face and let the tile crop the bottom of the can.
    private var artHeight: CGFloat { size * 1.12 }

    var body: some View {
        ZStack(alignment: .top) {
            TPTheme.blazeGradient
            if live {
                LiveRaccoon(rig: holder.rig, anchor: holder.anchor, mood: mood, hat: hat, height: artHeight)
            } else {
                Canvas { context, _ in
                    var g = context
                    let scale = artHeight / RaccoonArt.box.height
                    g.scaleBy(x: scale, y: scale)
                    RaccoonArt.draw(g, pose: mood.portrait, hat: hat)
                }
                .frame(width: RaccoonArt.box.width * artHeight / RaccoonArt.box.height, height: artHeight)
            }
        }
        .frame(width: size, height: size, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// A line of raccoon speech. The tail points right, toward him.
struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(TPTheme.soot)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(BubbleShape().fill(TPTheme.bone))
            .accessibilityAddTraits(.updatesFrequently)
    }
}

private struct BubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path(roundedRect: rect, cornerRadius: 14, style: .continuous)
        let y = rect.midY
        p.move(to: CGPoint(x: rect.maxX - 2, y: y - 9))
        p.addQuadCurve(to: CGPoint(x: rect.maxX + 13, y: y + 5), control: CGPoint(x: rect.maxX + 5, y: y + 1))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - 2, y: y + 9), control: CGPoint(x: rect.maxX + 5, y: y + 9))
        p.closeSubpath()
        return p
    }
}
