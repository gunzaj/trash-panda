import SwiftUI

/// The alley. Safe Snacks are stickers, the raccoon is in the can, and picking means feeding.
struct StageView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var stage: StageModel
    @ObservedObject var diary: RaccoonDiary
    @ObservedObject private var activity = AppActivity.shared

    var body: some View {
        GeometryReader { proxy in
            content(StageLayout(size: proxy.size))
        }
        .frame(height: StageLayout.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func content(_ layout: StageLayout) -> some View {
        let snacks = makeSnacks(slots: layout.slots.count)
        let slots = layout.slots
        return ZStack(alignment: .topLeading) {
            backdrop(layout)
            actors(layout, snacks: snacks, slots: slots)
            headline(layout, snacks: snacks, slots: slots)
            nose(layout)
            canLabel(layout)
            ForEach(Array(snacks.enumerated()), id: \.element.id) { index, snack in
                sticker(snack, index: index, at: slots[index], layout: layout)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .coordinateSpace(name: "stage")
    }

    // MARK: Scenery

    private func backdrop(_ layout: StageLayout) -> some View {
        Canvas { g, size in
            let all = CGRect(origin: .zero, size: size)
            g.fill(Path(all), with: .linearGradient(
                Gradient(colors: [TPTheme.blaze, TPTheme.blazeDeep]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
            ))
            // Street light behind him
            g.fill(RaccoonArt.ellipse(layout.raccoonX, layout.origin.y + 130, 214, 214), with: .color(TPTheme.fixed(0xFF9628)))
            g.fill(RaccoonArt.ellipse(layout.raccoonX, layout.origin.y + 130, 158, 158), with: .color(TPTheme.fixed(0xFFAC45)))
            // Ground
            g.fill(Path(CGRect(x: 0, y: size.height - 50, width: size.width, height: 50)), with: .color(TPTheme.fixed(0xC94B00)))
            g.fill(RaccoonArt.ellipse(layout.raccoonX + 14, size.height - 24, 138, 15), with: .color(TPTheme.fixed(0x7A2A00)))
        }
        .accessibilityHidden(true)
    }

    private func actors(_ layout: StageLayout, snacks: [StageSnack], slots: [CGPoint]) -> some View {
        let dragPoint = currentDragPoint(snacks: snacks, slots: slots)
        let hat = diary.rank.hat
        let mood = viewModel.pandaMood
        return TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !activity.isActive)) { timeline in
            let pose = stage.frame(timeline.date, layout: layout, mood: mood, dragPoint: dragPoint)
            let flights = stage.flights
            let crumbs = stage.crumbs
            let now = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, _ in
                var g = context
                g.translateBy(x: layout.origin.x, y: layout.origin.y)
                g.scaleBy(x: layout.scale, y: layout.scale)
                RaccoonArt.draw(g, pose: pose, hat: hat)
                for flight in flights { StagePaint.flight(context, flight, now: now) }
                for crumb in crumbs { StagePaint.crumb(context, crumb, now: now) }
            }
        }
        .background(ScreenAnchorView(anchor: stage.anchor))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Words and buttons

    private var allFed: Bool {
        !viewModel.safeItems.isEmpty && viewModel.safeItems.allSatisfy { viewModel.selectedIDs.contains($0.id) }
    }

    private var bigNumber: String {
        if viewModel.lastScannedAt == nil {
            return viewModel.isScanning ? "Sniffing…" : "Hungry?"
        }
        return viewModel.safeTotalBytes > 0 ? ByteFormat.string(from: viewModel.safeTotalBytes) : "Spotless"
    }

    private var underNumber: String {
        if viewModel.lastScannedAt == nil { return "Looking for junk your Mac can remake" }
        if viewModel.safeTotalBytes == 0 { return "No Safe Snacks left on this Mac" }
        return "of Safe Snacks. Your Mac remakes these."
    }

    private func bubbleText(_ snacks: [StageSnack]) -> String {
        if let id = stage.hoveredID, stage.draggedID == nil, let snack = snacks.first(where: { $0.id == id }) {
            return "\(snack.title). \(snack.summary)"
        }
        return stage.quip ?? viewModel.pandaLine
    }

    private func headline(_ layout: StageLayout, snacks: [StageSnack], slots: [CGPoint]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(bigNumber)
                .font(TPFont.poster(80))
                .foregroundStyle(TPTheme.soot)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: 78)
            Text(underNumber)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(TPTheme.soot)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            SpeechBubble(text: bubbleText(snacks))
                .frame(maxWidth: layout.textWidth - 14, minHeight: 62, alignment: .leading)
                .padding(.top, 10)
                .animation(.easeOut(duration: 0.12), value: stage.hoveredID)

            buttons(layout, snacks: snacks, slots: slots)
                .padding(.top, 10)
        }
        .frame(width: layout.textWidth, alignment: .leading)
        .padding(.leading, 26)
        .padding(.top, 20)
    }

    @ViewBuilder
    private func buttons(_ layout: StageLayout, snacks: [StageSnack], slots: [CGPoint]) -> some View {
        let busy = viewModel.isScanning || viewModel.isCleaning || !stage.airborne.isEmpty
        if viewModel.lastScannedAt != nil && viewModel.safeTotalBytes == 0 && viewModel.selectedItems.isEmpty {
            Button("Sniff again") { viewModel.startScan() }
                .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true, dimmed: busy))
                .disabled(busy)
        } else if viewModel.isScanning && viewModel.lastScannedAt == nil {
            Button("Stop sniffing") { viewModel.cancelScan() }
                .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true))
        } else if viewModel.lastScannedAt == nil {
            Button("Start sniffing") { viewModel.startScan() }
                .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
        } else if viewModel.selectedItems.isEmpty {
            Button("Feed him everything") { feedEverything(snacks, layout: layout, slots: slots) }
                .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true, dimmed: busy))
                .disabled(busy)
                .help("Picks every Safe Snack, then asks before moving anything")
        } else {
            HStack(spacing: 8) {
                Button(allFed ? "Swallow it all" : "Swallow \(ByteFormat.string(from: viewModel.selectedTotalBytes))") {
                    viewModel.confirmMoveSelectedToTrash()
                }
                .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true, dimmed: busy))
                .disabled(busy)
                .help("Review the list, then move it to the Trash")
                Button {
                    viewModel.clearSelection()
                    stage.spitOut(sounds: viewModel.sounds)
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true, dimmed: busy))
                .disabled(busy)
                .help("Spit everything back out")
                .accessibilityLabel("Spit everything back out")
            }
        }
    }

    /// Running total, stuck on the front of the can.
    @ViewBuilder
    private func canLabel(_ layout: StageLayout) -> some View {
        if viewModel.selectedTotalBytes > 0 {
            VStack(spacing: -2) {
                Text(ByteFormat.string(from: viewModel.selectedTotalBytes))
                    .font(TPFont.poster(27))
                    .contentTransition(.numericText())
                Text("in the can")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(TPTheme.soot)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(TPTheme.acid))
            .rotationEffect(.degrees(-3))
            .position(layout.toStage(CGPoint(x: 120, y: 222)))
            .transition(.scale(scale: 0.4).combined(with: .opacity))
            .animation(TPTheme.spring, value: viewModel.selectedTotalBytes)
            .allowsHitTesting(false)
        }
    }

    private func nose(_ layout: StageLayout) -> some View {
        Color.clear
            .frame(width: 170 * layout.scale, height: 120 * layout.scale)
            .contentShape(Ellipse())
            .onTapGesture {
                stage.boop(sounds: viewModel.sounds)
                diary.recordBoop()
            }
            .position(layout.toStage(CGPoint(x: 120, y: 98)))
            .accessibilityElement()
            .accessibilityLabel("Boop the raccoon")
            .accessibilityAddTraits(.isButton)
    }

    // MARK: Snacks

    /// Biggest first. If there are more than fit, the last sticker carries all the rest.
    private func makeSnacks(slots: Int) -> [StageSnack] {
        let safe = viewModel.safeItems.sorted { $0.sizeBytes > $1.sizeBytes }
        guard slots > 0 else { return [] }
        let solo = safe.count > slots ? slots - 1 : safe.count
        var result = safe.prefix(solo).map {
            StageSnack(id: $0.id, itemIDs: [$0.id], title: $0.title, summary: $0.oneLineSummary, symbol: $0.systemImage, bytes: $0.sizeBytes)
        }
        let rest = safe.dropFirst(solo)
        if !rest.isEmpty {
            result.append(StageSnack(
                id: "crumbs", itemIDs: rest.map(\.id), title: "\(rest.count) small bites",
                summary: "All the little Safe Snacks in one go. See them one by one under Safe Snacks.",
                symbol: "ellipsis", bytes: rest.reduce(0) { $0 + $1.sizeBytes }
            ))
        }
        return result
    }

    private func isFed(_ snack: StageSnack) -> Bool {
        snack.itemIDs.allSatisfy { viewModel.selectedIDs.contains($0) }
    }

    private func currentDragPoint(snacks: [StageSnack], slots: [CGPoint]) -> CGPoint? {
        guard let id = stage.draggedID, let index = snacks.firstIndex(where: { $0.id == id }) else { return nil }
        return CGPoint(x: slots[index].x + stage.dragOffset.width, y: slots[index].y + stage.dragOffset.height)
    }

    private func feed(_ snack: StageSnack, from point: CGPoint, layout: StageLayout) {
        guard !viewModel.isScanning, !viewModel.isCleaning else { return }
        stage.toss(snack, from: point, layout: layout, sounds: viewModel.sounds) {
            viewModel.selectedIDs.formUnion(snack.itemIDs)
        }
    }

    private func feedEverything(_ snacks: [StageSnack], layout: StageLayout, slots: [CGPoint]) {
        let step = Motion.reduced ? 0 : 0.13
        for (index, snack) in snacks.enumerated() where !isFed(snack) {
            after(Double(index) * step) { feed(snack, from: slots[index], layout: layout) }
        }
        // Same confirmation as always, once he's got his mouth full.
        after(Double(snacks.count) * step + (Motion.reduced ? 0.1 : 1.1)) {
            guard allFed, viewModel.selectedSection == .overview else { return }
            viewModel.confirmMoveSelectedToTrash()
        }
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
        let fed = isFed(snack)
        let drag = DragGesture(minimumDistance: 5, coordinateSpace: .named("stage"))
            .onChanged { value in
                guard !fed, !viewModel.isScanning else { return }
                stage.draggedID = snack.id
                stage.dragOffset = CGSize(width: value.location.x - slot.x, height: value.location.y - slot.y)
            }
            .onEnded { value in
                guard stage.draggedID == snack.id else { return }
                if stage.isOverMouth(value.location, layout: layout) {
                    feed(snack, from: value.location, layout: layout)
                    stage.draggedID = nil
                    stage.dragOffset = .zero
                } else {
                    stage.missed()
                    withAnimation(TPTheme.spring) { stage.dragOffset = .zero }
                    after(0.3) { if stage.dragOffset == .zero { stage.draggedID = nil } }
                }
            }

        return SnackSticker(
            snack: snack, tilt: Self.tilts[index % Self.tilts.count],
            fed: fed, lifted: dragged, hovered: stage.hoveredID == snack.id
        )
        .opacity(stage.airborne.contains(snack.id) ? 0 : 1)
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
        .accessibilityHint(snack.summary)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { toggle(snack, at: slot, layout: layout) }
    }

    private static let tilts: [Double] = [-7, 5, -3, 9, 4, -9, 7, -4, 3, -6, 8, -5]
}

/// A die-cut sticker. Once eaten, only its outline stays on the wall; click that to take it back.
private struct SnackSticker: View {
    let snack: StageSnack
    let tilt: Double
    let fed: Bool
    let lifted: Bool
    let hovered: Bool

    /// Bigger junk, bigger sticker.
    private var side: CGFloat {
        let gigabytes = Double(snack.bytes) / 1_000_000_000
        return 46 + 20 * clamp(CGFloat((gigabytes / 5).squareRoot()), 0, 1)
    }

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                if fed {
                    RoundedRectangle(cornerRadius: side * 0.3, style: .continuous)
                        .strokeBorder(TPTheme.soot.opacity(hovered ? 0.9 : 0.5), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    if hovered {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: side * 0.3, weight: .bold))
                            .foregroundStyle(TPTheme.soot)
                    }
                } else {
                    RoundedRectangle(cornerRadius: side * 0.3, style: .continuous).fill(TPTheme.bone)
                    RoundedRectangle(cornerRadius: side * 0.24, style: .continuous).fill(TPTheme.acid).padding(4)
                    Image(systemName: snack.symbol)
                        .font(.system(size: side * 0.38, weight: .bold))
                        .foregroundStyle(TPTheme.soot)
                }
            }
            .frame(width: side, height: side)
            .rotationEffect(.degrees(hovered && !fed ? 0 : tilt))
            .shadow(color: .black.opacity(fed ? 0 : (lifted ? 0.35 : 0.18)), radius: lifted ? 14 : 3, y: lifted ? 12 : 2)

            Text(ByteFormat.string(from: snack.bytes))
                .font(.system(size: 11, weight: .bold).monospacedDigit())
                .foregroundStyle(fed ? TPTheme.soot.opacity(0.7) : TPTheme.bone)
                .strikethrough(fed)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(fed ? Color.clear : TPTheme.soot))
        }
        .scaleEffect(lifted ? 1.16 : (hovered ? 1.09 : 1))
        .animation(TPTheme.spring, value: hovered)
        .animation(TPTheme.spring, value: lifted)
        .animation(.easeOut(duration: 0.15), value: fed)
        .contentShape(Rectangle())
    }
}
