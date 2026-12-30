import SwiftUI

/// The alley. The logo is the star, Safe Snacks are stickers, and picking means feeding.
struct StageView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var stage: StageModel
    @ObservedObject var diary: RaccoonDiary

    var body: some View {
        GeometryReader { proxy in
            content(StageLayout(size: proxy.size))
        }
        .frame(height: StageLayout.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .offset(y: stage.thud)
    }

    private func content(_ layout: StageLayout) -> some View {
        let slots = layout.slots(for: viewModel.safeItems.count)
        let snacks = makeSnacks(slots: slots.count)
        return ZStack(alignment: .topLeading) {
            LogoScene(size: layout.size, art: layout.art)
            pokeZone(layout)
            SpeechBubble(text: stage.draggedID == nil ? (stage.quip ?? viewModel.pandaLine) : "Closer.", art: layout.art)
            headline(layout, snacks: snacks, slots: slots)
            ForEach(Array(snacks.enumerated()), id: \.element.id) { index, snack in
                sticker(snack, index: index, at: slots[index], layout: layout)
            }
            nameTag(snacks, slots: slots)
            TossLayer(engine: stage).zIndex(20)
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .coordinateSpace(name: "stage")
    }

    private func pokeZone(_ layout: StageLayout) -> some View {
        let body = Logo.body(in: layout.art)
        return Color.clear
            .frame(width: body.width, height: body.height)
            .contentShape(Rectangle())
            .onTapGesture { stage.poke(sounds: viewModel.sounds, earnedBadge: diary.recordPoke()) }
            .offset(x: body.minX, y: body.minY)
            .accessibilityElement()
            .accessibilityLabel("Poke the raccoon")
            .accessibilityAddTraits(.isButton)
    }

    // MARK: Words and buttons

    private var leftOnTable: Int64 {
        viewModel.safeItems.filter { !viewModel.selectedIDs.contains($0.id) }.reduce(0) { $0 + $1.sizeBytes }
    }

    private var bigNumber: String {
        if viewModel.lastScannedAt == nil { return viewModel.isScanning ? "Sniffing…" : "Hungry?" }
        if viewModel.selectedTotalBytes > 0 { return ByteFormat.string(from: viewModel.selectedTotalBytes) }
        return viewModel.safeTotalBytes > 0 ? ByteFormat.string(from: viewModel.safeTotalBytes) : "Spotless"
    }

    private var underNumber: String {
        if viewModel.lastScannedAt == nil { return "Looking for junk your Mac can remake." }
        if viewModel.selectedTotalBytes > 0 {
            return leftOnTable > 0
                ? "picked. \(ByteFormat.string(from: leftOnTable)) of Safe Snacks still on the table."
                : "picked. Nothing moves until you say so."
        }
        if viewModel.safeTotalBytes > 0 { return "of Safe Snacks. Your Mac remakes these." }
        return viewModel.checkFirstItems.isEmpty
            ? "No Safe Snacks left on this Mac."
            : "No Safe Snacks left. There may be something in the Chewy pile."
    }

    private func headline(_ layout: StageLayout, snacks: [StageSnack], slots: [CGPoint]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(bigNumber)
                .font(TPFont.poster(88))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
                .animation(Motion.reduced ? nil : TPTheme.spring, value: bigNumber)
                .frame(height: 84)
            Text(underNumber)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 330, alignment: .leading)
            buttons(layout, snacks: snacks, slots: slots)
                .padding(.top, 16)
        }
        .foregroundStyle(TPTheme.soot)
        .frame(width: layout.textWidth, alignment: .leading)
        .padding(.leading, 30)
        .padding(.top, 18)
    }

    @ViewBuilder
    private func buttons(_ layout: StageLayout, snacks: [StageSnack], slots: [CGPoint]) -> some View {
        let busy = viewModel.isScanning || viewModel.isCleaning
        if viewModel.lastScannedAt == nil {
            if viewModel.isScanning {
                Button("Stop sniffing") { viewModel.cancelScan() }
                    .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
            } else {
                Button("Start sniffing") { viewModel.startScan() }
                    .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
            }
        } else if !viewModel.selectedItems.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Button("Swallow \(ByteFormat.string(from: viewModel.selectedTotalBytes))") {
                        viewModel.confirmMoveSelectedToTrash()
                    }
                    .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true, dimmed: busy))
                    .disabled(busy || !stage.airborne.isEmpty)
                    .help("Review the list, then move it to the Trash")
                    Button { undo() } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true, dimmed: busy))
                    .disabled(busy || !stage.airborne.isEmpty)
                    .help("Spit out the last one")
                    .accessibilityLabel("Spit out the last one")
                }
                if leftOnTable > 0 {
                    Button("Feed him the rest") { feedEverything(snacks, layout: layout, slots: slots) }
                        .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true, dimmed: busy))
                        .disabled(busy || !stage.airborne.isEmpty)
                }
            }
        } else if viewModel.safeTotalBytes > 0 {
            Button("Feed him everything") { feedEverything(snacks, layout: layout, slots: slots) }
                .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true, dimmed: busy))
                .disabled(busy || !stage.airborne.isEmpty)
                .help("Picks every Safe Snack. Nothing moves until you confirm.")
        } else if viewModel.checkFirstItems.contains(where: \.allowsTrash) {
            Button("Try the Sniff Test") { viewModel.openSection(.sniffTest) }
                .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
        } else {
            Button("Sniff again") { viewModel.startScan() }
                .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true, dimmed: busy))
                .disabled(busy)
        }
    }

    // MARK: Snacks

    /// Biggest first. If there are more than fit, the last sticker carries all the rest.
    private func makeSnacks(slots: Int) -> [StageSnack] {
        let safe = viewModel.safeItems.sorted { $0.sizeBytes > $1.sizeBytes }
        guard slots > 0 else { return [] }
        let solo = safe.count > slots ? slots - 1 : safe.count
        var result = safe.prefix(solo).map {
            StageSnack(id: $0.id, itemIDs: [$0.id], title: $0.title, symbol: $0.systemImage, bytes: $0.sizeBytes)
        }
        let rest = safe.dropFirst(solo)
        if !rest.isEmpty {
            result.append(StageSnack(
                id: "crumbs", itemIDs: rest.map(\.id), title: "\(rest.count) small bites",
                symbol: "ellipsis", bytes: rest.reduce(0) { $0 + $1.sizeBytes }
            ))
        }
        return result
    }

    private func isFed(_ snack: StageSnack) -> Bool {
        snack.itemIDs.allSatisfy { viewModel.selectedIDs.contains($0) }
    }

    private func feed(_ snack: StageSnack, from point: CGPoint, layout: StageLayout) {
        guard !viewModel.isScanning, !viewModel.isCleaning else { return }
        stage.hoveredID = nil
        stage.toss(snack, from: point, layout: layout, sounds: viewModel.sounds) {
            viewModel.selectedIDs.formUnion(snack.itemIDs)
        }
    }

    private func feedEverything(_ snacks: [StageSnack], layout: StageLayout, slots: [CGPoint]) {
        var turn = 0
        for (index, snack) in snacks.enumerated() where !isFed(snack) {
            after(Motion.reduced ? 0 : Double(turn) * 0.095) {
                // Leaving the screen stops the feeding.
                guard viewModel.selectedSection == .overview else { return }
                feed(snack, from: slots[index], layout: layout)
            }
            turn += 1
        }
    }

    private func undo() {
        if let last = stage.lastFed(in: viewModel.selectedIDs) {
            viewModel.selectedIDs.subtract(last.itemIDs)
        } else {
            // Picked somewhere else, such as Sniff Test or a list.
            viewModel.clearSelection()
        }
        stage.spitOut(sounds: viewModel.sounds)
    }

    private func toggle(_ snack: StageSnack, at slot: CGPoint, layout: StageLayout) {
        if isFed(snack) {
            viewModel.selectedIDs.subtract(snack.itemIDs)
            stage.spitOut(sounds: viewModel.sounds)
        } else {
            feed(snack, from: slot, layout: layout)
        }
    }

    private func sticker(_ snack: StageSnack, index: Int, at slot: CGPoint, layout: StageLayout) -> some View {
        let dragged = stage.draggedID == snack.id
        let fed = isFed(snack) || stage.airborne.contains(snack.id)
        let drag = DragGesture(minimumDistance: 5, coordinateSpace: .named("stage"))
            .onChanged { value in
                guard !fed, !viewModel.isScanning else { return }
                stage.draggedID = snack.id
                stage.dragOffset = CGSize(width: value.location.x - slot.x, height: value.location.y - slot.y)
            }
            .onEnded { value in
                guard stage.draggedID == snack.id else { return }
                if layout.isOverCan(value.location) {
                    feed(snack, from: value.location, layout: layout)
                    stage.draggedID = nil
                    stage.dragOffset = .zero
                } else {
                    stage.missed(sounds: viewModel.sounds)
                    withAnimation(TPTheme.spring) { stage.dragOffset = .zero }
                    after(0.3) { if stage.dragOffset == .zero { stage.draggedID = nil } }
                }
            }

        return SnackSticker(
            snack: snack, tilt: Self.tilts[index % Self.tilts.count],
            fed: fed, lifted: dragged, hovered: stage.hoveredID == snack.id
        )
        .offset(dragged ? stage.dragOffset : .zero)
        .onTapGesture { toggle(snack, at: slot, layout: layout) }
        .gesture(drag)
        .onHover { inside in
            if inside { stage.hoveredID = snack.id } else if stage.hoveredID == snack.id { stage.hoveredID = nil }
        }
        .position(slot)
        .zIndex(dragged ? 10 : 1)
        .transition(.scale(scale: 0.2).combined(with: .opacity))
        .animation(TPTheme.spring.delay(Double(index) * 0.03), value: viewModel.lastScannedAt)
        .accessibilityElement()
        .accessibilityLabel("\(snack.title), \(ByteFormat.string(from: snack.bytes))")
        .accessibilityValue(fed ? "In the can" : "Not picked")
        .accessibilityHint(fed ? "Takes it back" : "Feeds it to the raccoon")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { toggle(snack, at: slot, layout: layout) }
    }

    /// Plain-English name of the sticker under the pointer.
    @ViewBuilder
    private func nameTag(_ snacks: [StageSnack], slots: [CGPoint]) -> some View {
        if stage.draggedID == nil, let id = stage.hoveredID, let index = snacks.firstIndex(where: { $0.id == id }) {
            let slot = slots[index]
            let onWall = slot.x >= slots[0].x
            Text(snacks[index].title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(TPTheme.bone)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(TPTheme.soot))
                .frame(width: 300, alignment: onWall ? .trailing : .leading)
                .position(x: onWall ? slot.x + 32 - 150 : slot.x - 32 + 150, y: slot.y < 110 ? slot.y + 60 : slot.y - 60)
                .zIndex(12)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private static let tilts: [Double] = [-3, 6, -4, 3, -5, 4, -5, 4, -3, 6, -4, 3]
}

/// A die-cut sticker. Once eaten, only its outline stays on the wall; click that to take it back.
private struct SnackSticker: View {
    let snack: StageSnack
    let tilt: Double
    let fed: Bool
    let lifted: Bool
    let hovered: Bool

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                if fed {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(TPTheme.soot.opacity(hovered ? 0.9 : 0.55), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    Image(systemName: hovered ? "arrow.uturn.backward" : snack.symbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(TPTheme.soot.opacity(hovered ? 1 : 0.4))
                } else {
                    RoundedRectangle(cornerRadius: 17, style: .continuous).fill(TPTheme.soot.opacity(0.24)).offset(y: 5)
                    RoundedRectangle(cornerRadius: 17, style: .continuous).fill(.white)
                    RoundedRectangle(cornerRadius: 13, style: .continuous).fill(TPTheme.acid).padding(4)
                    Image(systemName: snack.symbol)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(TPTheme.soot)
                }
            }
            .frame(width: 58, height: 58)
            .offset(y: hovered && !fed ? -5 : 0)

            Text(ByteFormat.string(from: snack.bytes))
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .foregroundStyle(fed ? TPTheme.soot : TPTheme.bone)
                .strikethrough(fed)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(fed ? Color.clear : TPTheme.soot))
        }
        .frame(width: 72)
        .rotationEffect(.degrees(hovered && !fed ? tilt + 5 : tilt))
        .scaleEffect(lifted ? 1.22 : (hovered && !fed ? 1.07 : 1))
        .animation(TPTheme.spring, value: hovered)
        .animation(TPTheme.spring, value: lifted)
        .animation(.easeOut(duration: 0.15), value: fed)
        .contentShape(Rectangle())
    }
}
