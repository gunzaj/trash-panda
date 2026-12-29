import SwiftUI

/// Which chewy items have been judged this session. Tossing only picks an item, same as a checkbox.
@MainActor
final class SniffSession: ObservableObject {
    struct Verdict {
        let itemID: String
        let toss: Bool
        let wasPicked: Bool
    }

    let rig = RaccoonRig()
    let anchor = ScreenAnchor()

    @Published private(set) var verdicts: [Verdict] = []
    @Published var offset: CGSize = .zero
    @Published private(set) var isLeaving = false

    private var judgedIDs: Set<String> { Set(verdicts.map(\.itemID)) }

    func deck(_ viewModel: AppViewModel) -> [CleanupItem] {
        let judged = judgedIDs
        return viewModel.checkFirstItems
            .filter { $0.allowsTrash && !judged.contains($0.id) }
            .sorted { $0.sizeBytes > $1.sizeBytes }
    }

    func judge(_ item: CleanupItem, toss: Bool, viewModel: AppViewModel) {
        guard !isLeaving else { return }
        isLeaving = true
        // Into his mouth on the right, or off to safety on the left.
        withAnimation(.easeIn(duration: Motion.reduced ? 0 : 0.24)) {
            offset = toss ? CGSize(width: 470, height: 40) : CGSize(width: -760, height: 30)
        }
        after(Motion.reduced ? 0 : 0.25) { [weak self] in
            guard let self else { return }
            let wasPicked = viewModel.selectedIDs.contains(item.id)
            if toss {
                viewModel.selectedIDs.insert(item.id)
                self.rig.chomp()
                viewModel.sounds.play(.pick)
            } else {
                viewModel.selectedIDs.remove(item.id)
                viewModel.diary.recordKept(1)
                viewModel.sounds.play(.spit)
            }
            self.verdicts.append(Verdict(itemID: item.id, toss: toss, wasPicked: wasPicked))
            self.offset = .zero
            self.isLeaving = false
        }
    }

    func undo(_ viewModel: AppViewModel) {
        guard !isLeaving, let last = verdicts.popLast() else { return }
        if last.wasPicked { viewModel.selectedIDs.insert(last.itemID) } else { viewModel.selectedIDs.remove(last.itemID) }
        if !last.toss { viewModel.diary.recordKept(-1) }
        viewModel.sounds.play(.spit)
    }

    func restart() {
        verdicts = []
        offset = .zero
    }
}

/// Goes through Chewy items one card at a time: read it, then keep or toss.
struct SniffTestView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var session: SniffSession
    @ObservedObject var diary: RaccoonDiary

    var body: some View {
        let deck = session.deck(viewModel)
        ZStack {
            TPTheme.blazeGradient
            Canvas { g, size in
                // Street light and pavement, same as the stage
                let x = size.width - 160
                g.fill(RaccoonArt.ellipse(x, size.height - 200, 250, 250), with: .color(TPTheme.fixed(0xFF9628)))
                g.fill(RaccoonArt.ellipse(x, size.height - 200, 184, 184), with: .color(TPTheme.fixed(0xFFAC45)))
                g.fill(Path(CGRect(x: 0, y: size.height - 54, width: size.width, height: 54)), with: .color(TPTheme.fixed(0xC94B00)))
                g.fill(RaccoonArt.ellipse(x + 12, size.height - 28, 138, 14), with: .color(TPTheme.fixed(0x7A2A00)))
            }
            .accessibilityHidden(true)
            HStack(alignment: .bottom, spacing: 0) {
                VStack(spacing: 18) {
                    if let top = deck.first {
                        ZStack {
                            ForEach(Array(deck.prefix(3).enumerated().reversed()), id: \.element.id) { depth, item in
                                card(item, depth: depth, left: deck.count)
                            }
                        }
                        .frame(maxHeight: .infinity)
                        controls(top)
                    } else {
                        finished
                    }
                }
                .frame(maxWidth: 420, maxHeight: .infinity)
                .padding(.leading, 30)
                .zIndex(1)

                Spacer(minLength: 0)
                sniffer(deck.first)
            }
            .padding(.vertical, 24)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
    }

    // MARK: Raccoon

    private func sniffer(_ item: CleanupItem?) -> some View {
        // Lean toward the card as it gets dragged to the right.
        let pull = clamp(session.offset.width / 260, 0, 1)
        session.rig.anticipation = pull
        session.rig.focus = item == nil ? nil : CGPoint(x: -120 + session.offset.width * 0.6, y: 60 + session.offset.height * 0.5)
        return VStack(spacing: 14) {
            SpeechBubbleDown(text: line(for: item))
                .frame(maxWidth: 250)
            LiveRaccoon(rig: session.rig, anchor: session.anchor, mood: item == nil ? .nom : .sniffing, hat: diary.rank.hat, height: 330)
        }
        .frame(width: 320)
    }

    private func line(for item: CleanupItem?) -> String {
        guard let item else { return "Good sniffing." }
        if session.offset.width > 60 { return "Yes. Yes. In the mouth." }
        if session.offset.width < -60 { return "Keeping it? Your call." }
        guard let modified = item.lastModified else { return "No idea how old this is. Read the card." }
        let days = Int(Date().timeIntervalSince(modified) / 86_400)
        if days > 180 { return "Untouched for \(days / 30) months. Smells old." }
        if days > 45 { return "Nobody's touched this in \(days) days." }
        return "Still fresh. Changed \(days < 1 ? "today" : days == 1 ? "yesterday" : "\(days) days ago")."
    }

    // MARK: Card

    private func card(_ item: CleanupItem, depth: Int, left: Int) -> some View {
        let isTop = depth == 0
        let x = isTop ? session.offset.width : 0
        let eaten = isTop && session.isLeaving && x > 0
        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                ItemTile(symbol: item.systemImage, color: TPTheme.mustard, size: 50)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(TPFont.title(20))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Last changed \(item.formattedLastModified)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text("\(left) left")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(item.formattedSize)
                .font(TPFont.poster(52))
            fact("What is this?", item.whatIsThis)
            fact("If you toss it", item.whatHappensIfDeleted)
            Spacer(minLength: 0)
            Text(item.displayPath)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: 430, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(TPTheme.cardSurface))
        .overlay(alignment: .topTrailing) { if isTop { stamp("Toss", color: TPTheme.acid, tilt: 8, show: x / 90) } }
        .overlay(alignment: .topLeading) { if isTop { stamp("Keep", color: TPTheme.sky, tilt: -8, show: -x / 90) } }
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(TPTheme.soot.opacity(0.16), lineWidth: 1))
        .scaleEffect(eaten ? 0.12 : 1 - CGFloat(depth) * 0.045)
        .rotationEffect(.degrees(isTop ? Double(x) / 26 : Double(depth) * (depth == 1 ? 2.2 : -1.6)))
        .offset(x: x, y: (isTop ? session.offset.height : 0) + CGFloat(depth) * 13)
        .allowsHitTesting(isTop)
        .accessibilityHidden(!isTop)
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { if !session.isLeaving { session.offset = $0.translation } }
                .onEnded { value in
                    if value.translation.width > 120 {
                        session.judge(item, toss: true, viewModel: viewModel)
                    } else if value.translation.width < -120 {
                        session.judge(item, toss: false, viewModel: viewModel)
                    } else {
                        withAnimation(TPTheme.spring) { session.offset = .zero }
                    }
                }
        )
    }

    private func fact(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 13, weight: .bold))
            Text(text)
                .font(.system(size: 13))
                .lineLimit(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stamp(_ word: String, color: Color, tilt: Double, show: CGFloat) -> some View {
        Text(word)
            .font(TPFont.poster(40))
            .foregroundStyle(TPTheme.soot)
            .padding(.horizontal, 14)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(color))
            .rotationEffect(.degrees(tilt))
            .opacity(Double(clamp(show, 0, 1)))
            .padding(16)
            .accessibilityHidden(true)
    }

    private func controls(_ item: CleanupItem) -> some View {
        HStack(spacing: 10) {
            Button { session.judge(item, toss: false, viewModel: viewModel) } label: {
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

            Button { session.judge(item, toss: true, viewModel: viewModel) } label: {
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
            Spacer()
            Text(session.verdicts.isEmpty ? "Nothing to sniff" : "All sniffed")
                .font(TPFont.poster(76))
                .lineLimit(2)
            Text(session.verdicts.isEmpty
                 ? "No chewy items on this Mac right now."
                 : "You kept \(kept) and picked \(tossed). Nothing has moved yet.")
                .font(.system(size: 16, weight: .semibold))
            HStack(spacing: 10) {
                if tossed > 0 {
                    Button("Review and toss") { viewModel.confirmMoveSelectedToTrash() }
                        .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
                }
                if session.verdicts.isEmpty {
                    Button("Back to the alley") { viewModel.openSection(.overview) }
                        .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
                } else {
                    Button("Sniff again") { session.restart() }
                        .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
                }
            }
            Spacer()
        }
        .foregroundStyle(TPTheme.soot)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Speech for a raccoon who is underneath it.
private struct SpeechBubbleDown: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(TPTheme.soot)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(TPTheme.bone)
                    .overlay(alignment: .bottom) {
                        Path { p in
                            p.m(0, 0); p.l(20, 0); p.l(12, 13); p.closeSubpath()
                        }
                        .fill(TPTheme.bone)
                        .frame(width: 20, height: 13)
                        .offset(y: 12)
                    }
            )
    }
}
