import SwiftUI

/// One cleanup, from first bite to receipt.
struct Feast: Identifiable {
    struct Bite {
        let symbol: String
        let color: Color
        let bytes: Int64
    }

    let id = UUID()
    let items: [CleanupItem]
    let started = Date()
    /// Up to twelve stickers. When there's more to eat, the last one carries the rest.
    let bites: [Bite]
    var finishedChewing = false
    var result: CleanResult?
    var report: MealReport?

    static let flightTime = 0.56

    init(items: [CleanupItem]) {
        let sorted = items.sorted { $0.sizeBytes > $1.sizeBytes }
        self.items = sorted
        var bites = sorted.prefix(12).map { Bite(symbol: $0.systemImage, color: $0.safety.color, bytes: $0.sizeBytes) }
        let rest = sorted.dropFirst(12).reduce(Int64(0)) { $0 + $1.sizeBytes }
        if rest > 0, let last = bites.popLast() {
            bites.append(Bite(symbol: "ellipsis", color: last.color, bytes: last.bytes + rest))
        }
        self.bites = bites
    }

    var biteInterval: Double { max(0.11, min(0.3, 2.3 / Double(max(1, bites.count)))) }

    var chewingTime: Double {
        Motion.reduced ? 0.3 : Double(bites.count) * biteInterval + Self.flightTime + 0.45
    }

    /// The receipt waits for both the animation and the real file moves.
    var showsReceipt: Bool { finishedChewing && result != nil }
}

@MainActor
private final class FeastStage: TossEngine {
    @Published private(set) var swallowed: Int64 = 0
    /// 0 is still in the slot, 1 is fully printed.
    @Published private(set) var paper: CGFloat = 0
    private var isServing = false
    private var isPrinting = false

    func serve(_ feast: Feast, size: CGSize, art: CGRect, sounds: SoundBox) {
        guard !isServing else { return }
        isServing = true
        let mouth = Logo.mouth(in: art)
        for (index, bite) in feast.bites.enumerated() {
            after(Motion.reduced ? 0 : Double(index) * feast.biteInterval) { [weak self] in
                guard let self, !self.isPrinting else { return }
                let from = CGPoint(x: mouth.x + .random(in: -0.25...0.25) * size.width, y: 70)
                self.launch(symbol: bite.symbol, color: bite.color, from: from, to: mouth, duration: Feast.flightTime, lift: 0) { [weak self] in
                    guard let self, !self.isPrinting else { return }
                    withAnimation(TPTheme.spring) { self.swallowed += bite.bytes }
                    sounds.play(.crunch)
                }
            }
        }
    }

    /// Feeds the receipt out in jerks, like a till.
    func printReceipt(sounds: SoundBox) {
        guard !isPrinting else { return }
        isPrinting = true
        guard !Motion.reduced else { return paper = 1 }
        let lines = 16
        for line in 1...lines {
            after(0.1 + Double(line) * 0.075) { [weak self] in
                withAnimation(.easeOut(duration: 0.06)) { self?.paper = CGFloat(line) / CGFloat(lines) }
                sounds.play(.tick)
            }
        }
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
            let size = proxy.size
            let side = min(size.height * 0.78, 680, size.width * 0.56)
            let art = CGRect(x: size.width * 0.98 - side, y: size.height - side, width: side, height: side)
            ZStack(alignment: .topLeading) {
                LogoScene(size: size, art: art)
                if feast.showsReceipt, let result = feast.result {
                    Receipt(
                        feast: feast, result: result, viewModel: viewModel, diary: diary,
                        printed: stage.paper, compact: size.height < 760
                    )
                    .frame(width: min(400, size.width * 0.44))
                    .padding(.leading, 44)
                    .padding(.top, 44)
                } else {
                    chewing(size)
                }
                TossLayer(engine: stage)
            }
            .offset(y: stage.thud)
            .onAppear { stage.serve(feast, size: size, art: art, sounds: viewModel.sounds) }
            .onChange(of: feast.showsReceipt) { _, ready in
                if ready { stage.printReceipt(sounds: viewModel.sounds) }
            }
        }
        // Same color as the scene's top edge, so a thud doesn't show a seam
        .background(Logo.edges.left.first ?? TPTheme.blazeDeep)
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func chewing(_ size: CGSize) -> some View {
        let type = min(138, size.width * 0.105)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: -type * 0.34) {
                ForEach(0..<3, id: \.self) { index in
                    Text(index == 0 ? "Nom" : "nom").font(TPFont.poster(type))
                }
            }
            .accessibilityElement(children: .combine)
            Text(ByteFormat.string(from: stage.swallowed))
                .font(TPFont.poster(54))
                .contentTransition(.numericText())
                .opacity(stage.swallowed > 0 ? 1 : 0)
            Text(feast.finishedChewing ? viewModel.cleanProgressText : "Straight to the Trash. Nothing gets shredded.")
                .font(.system(size: 16, weight: .semibold))
                .lineLimit(2)
            if !feast.finishedChewing {
                Button("Skip") { viewModel.skipChewing() }
                    .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
                    .keyboardShortcut(.cancelAction)
                    .padding(.top, 18)
            }
        }
        .foregroundStyle(TPTheme.soot)
        .frame(width: size.width * 0.44, alignment: .leading)
        .padding(.leading, 48)
        .padding(.top, size.height * 0.1)
    }
}

/// Printed out of a slot. Counts only what really moved.
private struct Receipt: View {
    let feast: Feast
    let result: CleanResult
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var diary: RaccoonDiary
    let printed: CGFloat
    let compact: Bool

    private var moved: [CleanupItem] { feast.items.filter { result.movedIDs.contains($0.id) } }
    private var rankedUp: Bool { feast.report?.rankedUp == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(TPTheme.soot).frame(height: 14).zIndex(1)
            paper
                .visualEffect { [printed] content, proxy in
                    content.offset(y: -proxy.size.height * (1 - printed))
                }
                .clipped()
                .padding(.horizontal, 12)
                .padding(.top, -7)
            HStack(spacing: 10) {
                Button("Done") { viewModel.dismissFeast() }
                    .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
                    .keyboardShortcut(.defaultAction)
                if rankedUp {
                    Button("See the shelf") {
                        viewModel.dismissFeast()
                        viewModel.openSection(.den)
                    }
                    .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
                } else if result.movedCount > 0 {
                    Button("Open the Trash") { viewModel.openTrashInFinder() }
                        .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 14)
            .opacity(printed >= 1 ? 1 : 0)
            .animation(.easeOut(duration: 0.15), value: printed >= 1)
        }
    }

    private var paper: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 9) {
            Text(result.movedCount > 0 ? "Burp." : "Nothing budged")
                .font(TPFont.poster(result.movedCount > 0 ? (compact ? 60 : 84) : 48))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: compact ? 54 : 74)
            Dashes()
            if result.movedCount > 0 { purchases } else {
                Text("Everything is still where it was.").font(.system(size: 14, weight: .semibold))
            }
            if !result.failures.isEmpty { failures }
            if let report = feast.report, report.safeBytes > 0 { reward(report) }
        }
        .foregroundStyle(TPTheme.soot)
        .padding(.horizontal, 22)
        .padding(.top, compact ? 16 : 22)
        .padding(.bottom, compact ? 20 : 26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(TornPaper().fill(TPTheme.fixed(0xFFFDF8)))
    }

    @ViewBuilder
    private var purchases: some View {
        let shown = moved.prefix(compact ? 2 : 4)
        let rest = moved.dropFirst(shown.count)
        VStack(spacing: 5) {
            ForEach(shown) { row($0.title, $0.formattedSize) }
            if !rest.isEmpty {
                row("\(rest.count) smaller \(rest.count == 1 ? "bite" : "bites")", ByteFormat.string(from: rest.reduce(0) { $0 + $1.sizeBytes }))
            }
        }
        .font(.system(size: 14).monospacedDigit())
        Dashes()
        row("In the Trash", result.formattedFreed).font(TPFont.poster(27))
        Text("Empty the Trash to get the space back.\(Self.photoComparison(result.freedBytes)) Until then, you can put anything back.")
            .font(.system(size: 13))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            Text(value).fixedSize()
        }
    }

    /// 4 MB is a typical phone photo. Small meals skip the comparison.
    static func photoComparison(_ bytes: Int64) -> String {
        let photos = bytes / 4_000_000
        guard photos >= 50 else { return "" }
        let rounded = photos >= 1_000 ? photos / 100 * 100 : photos / 10 * 10
        return " That's room for about \(rounded.formatted()) photos."
    }

    private var failures: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("He left \(result.failures.count) \(result.failures.count == 1 ? "item" : "items") alone")
                .font(.system(size: 13, weight: .bold))
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(result.failures) { failure in
                        Text("\(failure.title): \(failure.reason)")
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: result.failures.count == 1 ? 34 : 62)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(TPTheme.mustard))
    }

    private func reward(_ report: MealReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(report.rankedUp ? "New rank: \(report.rankAfter.title)" : report.rankAfter.title)
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                Text("+\(ByteFormat.string(from: report.safeBytes))").font(.system(size: 14).monospacedDigit())
            }
            RankBar(progress: diary.rankProgress, track: TPTheme.fixed(0x4A4143))
            Text((report.rankedUp ? "\(report.rankAfter.trophy) added to your shelf. " : "") + diary.nextRankLine)
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(report.newBadges) { badge in
                HStack(spacing: 9) {
                    BadgeSticker(badge: badge, earned: true, size: 27)
                    Text("New badge: \(badge.title)").font(.system(size: 13, weight: .bold))
                }
            }
        }
        .foregroundStyle(TPTheme.bone)
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(TPTheme.soot))
        .padding(.top, 4)
    }
}

private struct Dashes: View {
    var body: some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: 1))
            p.addLine(to: CGPoint(x: 600, y: 1))
        }
        .stroke(TPTheme.soot.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
        .frame(height: 2)
        .clipped()
    }
}

/// Straight sides, torn along the bottom.
private struct TornPaper: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            let teeth = 20
            for tooth in 0...teeth {
                p.addLine(to: CGPoint(
                    x: rect.maxX - rect.width * CGFloat(tooth) / CGFloat(teeth),
                    y: rect.maxY - (tooth.isMultiple(of: 2) ? 9 : 0)
                ))
            }
            p.closeSubpath()
        }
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
