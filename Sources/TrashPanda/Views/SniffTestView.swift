import SwiftUI

/// Which chewy items have been judged this session. Tossing only picks an item, same as a checkbox.
@MainActor
final class SniffSession: TossEngine {
    struct Verdict {
        let itemID: String
        let toss: Bool
        let wasPicked: Bool
    }

    @Published private(set) var verdicts: [Verdict] = []
    @Published var offset: CGSize = .zero
    @Published private(set) var isLeaving = false
    /// The card on its way into the can.
    @Published private(set) var isEaten = false

    private var judgedIDs: Set<String> { Set(verdicts.map(\.itemID)) }

    func deck(_ viewModel: AppViewModel) -> [CleanupItem] {
        let judged = judgedIDs
        return viewModel.checkFirstItems
            .filter { $0.allowsTrash && !judged.contains($0.id) }
            .sorted { $0.sizeBytes > $1.sizeBytes }
    }

    /// - Parameters:
    ///   - mouth: where the can is, in the scene.
    ///   - reach: how far the card has to travel to get there.
    func judge(_ item: CleanupItem, toss: Bool, mouth: CGPoint, reach: CGSize, viewModel: AppViewModel) {
        guard !isLeaving else { return }
        isLeaving = true
        let duration = Motion.reduced ? 0 : (toss ? 0.38 : 0.26)
        withAnimation(Motion.reduced ? nil : .easeIn(duration: duration)) {
            isEaten = toss
            offset = toss ? reach : CGSize(width: -760, height: 30)
        }
        after(duration) { [weak self] in
            guard let self else { return }
            let wasPicked = viewModel.selectedIDs.contains(item.id)
            if toss {
                viewModel.selectedIDs.insert(item.id)
                self.land(at: mouth, color: TPTheme.mustard, strength: 1.5)
                viewModel.sounds.play(.crunch)
            } else {
                viewModel.selectedIDs.remove(item.id)
                viewModel.diary.recordKept(1)
                viewModel.sounds.play(.pick)
            }
            self.verdicts.append(Verdict(itemID: item.id, toss: toss, wasPicked: wasPicked))
            self.offset = .zero
            self.isEaten = false
            self.isLeaving = false
        }
    }

    func undo(_ viewModel: AppViewModel) {
        guard !isLeaving, let last = verdicts.popLast() else { return }
        if last.wasPicked { viewModel.selectedIDs.insert(last.itemID) } else { viewModel.selectedIDs.remove(last.itemID) }
        if !last.toss { viewModel.diary.recordKept(-1) }
        viewModel.sounds.play(.spit)
    }

    /// Deal the same cards again. Whatever was tossed goes back on the table.
    func restart(_ viewModel: AppViewModel) {
        while !verdicts.isEmpty { undo(viewModel) }
        offset = .zero
    }
}

private struct SniffLayout {
    let size: CGSize

    var cardWidth: CGFloat { min(430, size.width * 0.48) }
    var card: CGRect { CGRect(x: 30, y: 30, width: cardWidth, height: size.height - 134) }
    var art: CGRect {
        let side = min(size.height, 600, size.width - cardWidth)
        return CGRect(x: size.width * 1.03 - side, y: size.height - side, width: side, height: side)
    }
    var mouth: CGPoint { Logo.mouth(in: art) }
    var reach: CGSize { CGSize(width: mouth.x - card.midX, height: mouth.y - card.midY) }
}

/// Goes through Chewy items one card at a time: read it, then keep or toss.
struct SniffTestView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var session: SniffSession

    var body: some View {
        GeometryReader { proxy in
            scene(SniffLayout(size: proxy.size))
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .offset(y: session.thud)
        // The title bar already leaves a gap above
        .padding([.horizontal, .bottom], 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
    }

    private func scene(_ layout: SniffLayout) -> some View {
        let deck = session.deck(viewModel)
        return ZStack(alignment: .topLeading) {
            LogoScene(size: layout.size, art: layout.art)
            SpeechBubble(text: line(for: deck.first), art: layout.art)
            if let top = deck.first {
                ZStack {
                    ForEach(Array(deck.prefix(3).enumerated().reversed()), id: \.element.id) { depth, item in
                        card(item, depth: depth, left: deck.count, layout: layout)
                    }
                }
                .frame(width: layout.card.width, height: layout.card.height)
                .offset(x: layout.card.minX, y: layout.card.minY)
                controls(top, layout: layout)
                    .frame(width: layout.card.width)
                    .offset(x: layout.card.minX, y: layout.card.maxY + 26)
            } else {
                finished
                    .frame(width: layout.card.width, alignment: .leading)
                    .offset(x: layout.card.minX, y: layout.card.minY)
            }
            TossLayer(engine: session)
        }
    }

    private func line(for item: CleanupItem?) -> String {
        guard let item else { return "Good sniffing." }
        if !session.isLeaving {
            if session.offset.width > 60 { return "Yes. In the can." }
            if session.offset.width < -60 { return "Keeping it? Your call." }
        }
        guard let modified = item.lastModified else { return "No idea how old this is." }
        let days = Int(Date().timeIntervalSince(modified) / 86_400)
        if days > 150 { return "Untouched for \(days / 30) months. Smells old." }
        if days > 45 { return "Nobody's touched this in \(days) days." }
        return "Still fresh."
    }

    // MARK: Card

    private func card(_ item: CleanupItem, depth: Int, left: Int, layout: SniffLayout) -> some View {
        let isTop = depth == 0
        let x = isTop ? session.offset.width : 0
        let eaten = isTop && session.isEaten
        let compact = layout.size.height < 640
        return VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            HStack(spacing: 13) {
                ItemTile(symbol: item.systemImage, color: TPTheme.mustard, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(TPFont.title(21))
                        .lineLimit(2)
                    Text("Last changed \(item.formattedLastModified), \(left) left")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            Text(item.formattedSize)
                .font(TPFont.poster(compact ? 52 : 70))
                .lineLimit(1)
                .frame(height: compact ? 48 : 64)
            fact("What is this?", item.whatIsThis)
            fact("If you toss it", item.whatHappensIfDeleted)
            Spacer(minLength: 0)
            Text(item.displayPath)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(TPTheme.soot.opacity(0.2)).offset(y: 8)
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(TPTheme.cardSurface)
            }
        )
        .overlay(alignment: .topTrailing) { if isTop { stamp("Toss", color: TPTheme.acid, tilt: 8, show: x / 90) } }
        .overlay(alignment: .topLeading) { if isTop { stamp("Keep", color: TPTheme.sky, tilt: -8, show: -x / 90) } }
        .scaleEffect(eaten ? 0.04 : 1 - CGFloat(depth) * 0.02)
        .rotationEffect(.degrees(isTop ? (eaten ? 24 : Double(x) / 22) : (depth == 1 ? -2 : 2.2)))
        .offset(x: x, y: (isTop ? session.offset.height : 0) + CGFloat(depth) * 9)
        .animation(Motion.reduced ? nil : TPTheme.spring, value: depth)
        .transition(.identity)
        .allowsHitTesting(isTop)
        .accessibilityHidden(!isTop)
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { if !session.isLeaving { session.offset = $0.translation } }
                .onEnded { value in
                    if abs(value.translation.width) > 100 {
                        judge(item, toss: value.translation.width > 0, layout: layout)
                    } else {
                        withAnimation(TPTheme.spring) { session.offset = .zero }
                    }
                }
        )
    }

    private func judge(_ item: CleanupItem, toss: Bool, layout: SniffLayout) {
        session.judge(item, toss: toss, mouth: layout.mouth, reach: layout.reach, viewModel: viewModel)
    }

    private func fact(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 14, weight: .bold))
            Text(text)
                .font(.system(size: 14))
                .lineLimit(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stamp(_ word: String, color: Color, tilt: Double, show: CGFloat) -> some View {
        Text(word)
            .font(TPFont.poster(46))
            .foregroundStyle(TPTheme.soot)
            .padding(.horizontal, 14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(TPTheme.soot, lineWidth: 4))
            .rotationEffect(.degrees(tilt))
            .opacity(session.isEaten ? 0 : Double(clamp(show, 0, 1)))
            .padding(20)
            .accessibilityHidden(true)
    }

    private func controls(_ item: CleanupItem, layout: SniffLayout) -> some View {
        HStack(spacing: 10) {
            Button { judge(item, toss: false, layout: layout) } label: {
                Label("Keep", systemImage: "arrow.left").frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
            .keyboardShortcut(.leftArrow, modifiers: [])
            .help("Leave it alone (left arrow)")

            Button { session.undo(viewModel) } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true, dimmed: session.verdicts.isEmpty))
            .disabled(session.verdicts.isEmpty)
            .keyboardShortcut("z", modifiers: [.command])
            .help("Take back the last one (⌘Z)")
            .accessibilityLabel("Undo last decision")

            Button { judge(item, toss: true, layout: layout) } label: {
                Label("Toss", systemImage: "arrow.right").frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
            .keyboardShortcut(.rightArrow, modifiers: [])
            .help("Pick it for the Trash (right arrow). Nothing moves until you confirm.")
        }
    }

    // MARK: Done

    private var finished: some View {
        let tossed = session.verdicts.filter { $0.toss && viewModel.selectedIDs.contains($0.itemID) }.count
        let kept = session.verdicts.filter { !$0.toss }.count
        return VStack(alignment: .leading, spacing: 14) {
            Text(session.verdicts.isEmpty ? "No cards left" : "All sniffed")
                .font(TPFont.poster(82))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(session.verdicts.isEmpty
                 ? "Every chewy item has been dealt with."
                 : "You kept \(kept) and picked \(tossed). Nothing has moved yet.")
                .font(.system(size: 16, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if tossed > 0 {
                    Button("Review \(ByteFormat.string(from: viewModel.selectedTotalBytes))") { viewModel.confirmMoveSelectedToTrash() }
                        .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
                } else {
                    Button("Back to the alley") { viewModel.openSection(.overview) }
                        .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
                }
                if !session.verdicts.isEmpty {
                    Button("Sniff again") { session.restart(viewModel) }
                        .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
                }
            }
        }
        .foregroundStyle(TPTheme.soot)
    }
}
