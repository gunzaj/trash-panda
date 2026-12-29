import SwiftUI

/// One cleanup, from first bite to receipt.
struct Feast: Identifiable {
    let id = UUID()
    let items: [CleanupItem]
    let started = Date()
    var finishedChewing = false
    var result: CleanResult?
    var report: MealReport?

    init(items: [CleanupItem]) {
        self.items = items.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    static let biteInterval = 0.24
    static let flightTime = 0.6
    /// Long meals still wrap up in about four seconds.
    var bites: [CleanupItem] { Array(items.prefix(12)) }

    var chewingTime: Double {
        Motion.reduced ? 0.5 : Double(bites.count) * Self.biteInterval + Self.flightTime + 0.7
    }

    /// The receipt waits for both the animation and the real file moves.
    var showsReceipt: Bool { finishedChewing && result != nil }
}

@MainActor
private final class FeastStage: ObservableObject {
    let rig = RaccoonRig()
    let anchor = ScreenAnchor()
    private var landed = 0

    func frame(_ date: Date, feast: Feast, mood: PandaMood, sounds: SoundBox) -> RaccoonPose {
        rig.mood = mood
        if !feast.showsReceipt && !Motion.reduced {
            let elapsed = date.timeIntervalSince(feast.started) - Feast.flightTime
            let count = min(feast.bites.count, max(0, Int(elapsed / Feast.biteInterval) + (elapsed >= 0 ? 1 : 0)))
            if count > landed {
                landed = count
                rig.chomp()
                sounds.play(.pick)
            }
            // Mouth stays open while more is on its way.
            rig.anticipation = count < feast.bites.count ? 0.55 + 0.45 * abs(CGFloat(sin(date.timeIntervalSinceReferenceDate * 13))) : 0
            rig.focus = count < feast.bites.count ? CGPoint(x: 120, y: -60) : nil
        } else {
            rig.anticipation = 0
            rig.focus = nil
        }
        return rig.step(date, cursor: nil)
    }
}

/// Covers the window while he eats, then hands over an honest receipt.
struct FeastView: View {
    let feast: Feast
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var diary: RaccoonDiary
    @StateObject private var stage = FeastStage()

    var body: some View {
        GeometryReader { proxy in
            let scale = min(2.1, proxy.size.height * 0.74 / RaccoonArt.box.height)
            let origin = CGPoint(
                x: proxy.size.width * 0.73 - 120 * scale,
                y: proxy.size.height - 34 - RaccoonArt.box.height * scale
            )
            ZStack(alignment: .leading) {
                TPTheme.blazeGradient
                scene(size: proxy.size, origin: origin, scale: scale)
                Group {
                    if feast.showsReceipt, let result = feast.result {
                        receipt(result)
                    } else {
                        chewing
                    }
                }
                .frame(width: min(440, proxy.size.width * 0.46), alignment: .leading)
                .padding(.leading, 52)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func scene(size: CGSize, origin: CGPoint, scale: CGFloat) -> some View {
        let mouth = CGPoint(x: origin.x + 120 * scale, y: origin.y + 136 * scale)
        let mood = receiptMood
        // A new hat waits for the receipt that announces it
        let hat = feast.showsReceipt ? diary.rank.hat : (feast.report?.rankBefore ?? diary.rank).hat
        return TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let pose = stage.frame(timeline.date, feast: feast, mood: mood, sounds: viewModel.sounds)
            let now = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, _ in
                let halo = CGPoint(x: origin.x + 120 * scale, y: origin.y + 120 * scale)
                context.fill(RaccoonArt.ellipse(halo.x, halo.y, 172 * scale, 172 * scale), with: .color(TPTheme.fixed(0xFF9628)))
                context.fill(RaccoonArt.ellipse(halo.x, halo.y, 126 * scale, 126 * scale), with: .color(TPTheme.fixed(0xFFAC45)))
                context.fill(Path(CGRect(x: 0, y: size.height - 78, width: size.width, height: 78)), with: .color(TPTheme.fixed(0xC94B00)))
                context.fill(RaccoonArt.ellipse(halo.x + 18, size.height - 40, 104 * scale, 11 * scale), with: .color(TPTheme.fixed(0x7A2A00)))

                var g = context
                g.translateBy(x: origin.x, y: origin.y)
                g.scaleBy(x: scale, y: scale)
                RaccoonArt.draw(g, pose: pose, hat: hat)
                if !Motion.reduced {
                    drawFood(context, now: now, size: size, mouth: mouth)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var receiptMood: PandaMood {
        guard feast.showsReceipt, let result = feast.result else { return .jackpot }
        return result.movedCount > 0 ? .nom : .cancelled
    }

    /// Each bite's path is a function of time, so nothing needs tracking.
    private func drawFood(_ g: GraphicsContext, now: TimeInterval, size: CGSize, mouth: CGPoint) {
        let start = feast.started.timeIntervalSinceReferenceDate
        for (index, item) in feast.bites.enumerated() {
            let launch = start + Double(index) * Feast.biteInterval
            let fromLeft = index % 3 != 1
            let from = CGPoint(
                x: fromLeft ? mouth.x - 330 - CGFloat(index % 4) * 40 : size.width + 50,
                y: size.height * (0.42 + 0.13 * CGFloat(index % 4))
            )
            let flight = StageModel.Flight(symbol: item.systemImage, from: from, to: mouth, start: launch, duration: Feast.flightTime, size: 84)
            StagePaint.flight(g, flight, now: now)

            let landing = launch + Feast.flightTime
            for k in 0..<9 {
                // Golden-angle spread looks random and costs no state.
                let angle = Double(k * 137 + index * 53) * .pi / 180
                let crumb = StageModel.Crumb(
                    origin: mouth, velocity: CGVector(dx: cos(angle) * 280, dy: -190 - abs(sin(angle)) * 230), born: landing,
                    color: [TPTheme.acid, TPTheme.bone, TPTheme.soot][k % 3], size: 6 + CGFloat(k % 3) * 3
                )
                StagePaint.crumb(g, crumb, now: now)
            }
        }
    }

    // MARK: While eating

    private var chewing: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Nom nom nom")
                .font(TPFont.poster(92))
                .foregroundStyle(TPTheme.soot)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(viewModel.cleanProgressText)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(TPTheme.soot)
                .lineLimit(2)
            Text("Straight to the Trash. Nothing gets shredded.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(TPTheme.soot)
        }
    }

    // MARK: Receipt

    private func receipt(_ result: CleanResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(result.movedCount > 0 ? "Burp." : "Nothing budged")
                .font(TPFont.poster(result.movedCount > 0 ? 110 : 76))
                .foregroundStyle(TPTheme.soot)
                .lineLimit(2)
                .frame(maxHeight: 150, alignment: .bottomLeading)

            VStack(alignment: .leading, spacing: 5) {
                Text(result.movedCount > 0
                     ? "\(result.formattedFreed) is in the Trash"
                     : "Everything is still where it was")
                    .font(TPFont.title(24))
                if result.movedCount > 0 {
                    Text("Empty the Trash to get the space back. \(Self.photoComparison(result.freedBytes)) Until then, you can put anything back.")
                        .font(.system(size: 14, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(TPTheme.soot)

            if !result.failures.isEmpty { failures(result.failures) }
            if let report = feast.report, report.safeBytes > 0 { reward(report) }

            HStack(spacing: 10) {
                Button("Done") { viewModel.dismissFeast() }
                    .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
                    .keyboardShortcut(.defaultAction)
                if result.movedCount > 0 {
                    Button("Open the Trash") { viewModel.openTrashInFinder() }
                        .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
                }
            }
            .padding(.top, 2)
        }
    }

    /// 4 MB is a typical phone photo. Small meals skip the comparison.
    static func photoComparison(_ bytes: Int64) -> String {
        let photos = bytes / 4_000_000
        guard photos >= 50 else { return "" }
        let rounded = photos >= 1_000 ? photos / 100 * 100 : photos / 10 * 10
        return "That's room for about \(rounded.formatted()) photos."
    }

    private func failures(_ list: [CleanFailure]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("He left \(list.count) \(list.count == 1 ? "item" : "items") alone")
                .font(.system(size: 13, weight: .bold))
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(list) { failure in
                        Text("\(failure.title): \(failure.reason)")
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 74)
        }
        .foregroundStyle(TPTheme.soot)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(TPTheme.mustard))
    }

    private func reward(_ report: MealReport) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(report.rankedUp ? "New rank: \(report.rankAfter.title)" : report.rankAfter.title)
                    .font(TPFont.title(17))
                Spacer()
                Text("+\(ByteFormat.string(from: report.safeBytes))")
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
            }
            RankBar(progress: diary.rankProgress, track: TPTheme.fixed(0x4A4143))
            if let next = diary.rank.next {
                Text("\(ByteFormat.string(from: next.threshold - diary.page.safeBytes)) of Safe Snacks to \(next.title)")
                    .font(.system(size: 12))
            }
            ForEach(report.newBadges) { badge in
                HStack(spacing: 8) {
                    ItemTile(symbol: badge.systemImage, color: badge.color, size: 26)
                    Text("New badge: \(badge.title)")
                        .font(.system(size: 13, weight: .semibold))
                }
            }
        }
        .foregroundStyle(TPTheme.bone)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(TPTheme.soot))
    }
}

struct RankBar: View {
    let progress: Double
    var track: Color = TPTheme.subtleSurface
    var height: CGFloat = 9

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(TPTheme.acid)
                    .frame(width: max(height, proxy.size.width * progress))
            }
        }
        .frame(height: height)
        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: progress)
        .accessibilityElement()
        .accessibilityLabel("Progress to next rank")
        .accessibilityValue("\(Int(progress * 100)) percent")
    }
}
