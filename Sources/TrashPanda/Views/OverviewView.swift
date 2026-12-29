import SwiftUI

struct OverviewView: View {
    @ObservedObject var viewModel: AppViewModel

    private var biggestItems: [CleanupItem] {
        Array(viewModel.items.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(5))
    }

    private var maxBiggestBytes: Int64 {
        biggestItems.first?.sizeBytes ?? 1
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 18) {
                // Post-clean celebration banner (replaces modal alerts)
                if viewModel.showingSuccessBanner, let result = viewModel.lastCleanResult {
                    postCleanBanner(result)
                }

                // Hero "Feed the Panda" Action Card
                heroActionCard

                // 3 Sleek Summary Cards (HStack — never LazyVGrid)
                HStack(alignment: .top, spacing: 14) {
                    OverviewSummaryCard(
                        safety: .safe,
                        title: "Safe Snacks",
                        bytes: viewModel.safeTotalBytes,
                        count: viewModel.safeItems.count,
                        description: "Caches & logs your apps rebuild on their own.",
                        buttonTitle: "Inspect Snacks",
                        isPrimary: true
                    ) {
                        viewModel.openSection(.safe)
                    }

                    OverviewSummaryCard(
                        safety: .checkFirst,
                        title: "Chewy — Sniff First",
                        bytes: viewModel.checkFirstTotalBytes,
                        count: viewModel.checkFirstItems.count,
                        description: "Installers, node_modules & AI models worth a quick look.",
                        buttonTitle: "Sniff Items",
                        isPrimary: false
                    ) {
                        viewModel.openSection(.checkFirst)
                    }

                    OverviewSummaryCard(
                        safety: .personal,
                        title: "Not Food",
                        bytes: viewModel.personalTotalBytes,
                        count: viewModel.personalItems.count,
                        description: "Your own big files. Hands off — never auto-selected.",
                        buttonTitle: "Browse Files",
                        isPrimary: false
                    ) {
                        viewModel.openSection(.personal)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                // Top 5 Biggest Snacks Table
                if !biggestItems.isEmpty {
                    biggestSnacksCard
                } else if !viewModel.isScanning && viewModel.lastScannedAt != nil {
                    emptySpotlessCard
                }

                // Optional macOS Full Disk Access tip
                if viewModel.skippedProtectedFolders > 0 {
                    HStack(spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .font(.callout)
                            .foregroundStyle(TPTheme.amber)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("macOS hid \(viewModel.skippedProtectedFolders) protected \(viewModel.skippedProtectedFolders == 1 ? "folder" : "folders")")
                                .font(.caption.weight(.semibold))
                            Text("Totally optional — grant Full Disk Access in System Settings if you want TrashPanda to inspect those too.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Open Settings") {
                            viewModel.openFullDiskAccessSettings()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(12)
                    .tpHoverCard(accent: TPTheme.amber, cornerRadius: 12)
                }
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
    }

    // MARK: - Hero Action Card

    private var heroActionCard: some View {
        HStack(spacing: 0) {
            CautionStripeBar(
                color: viewModel.safeTotalBytes > 0 ? TPTheme.heroEmerald : TPTheme.slateBar,
                width: 6
            )

            HStack(alignment: .center, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(viewModel.safeTotalBytes > 0 ? "READY TO DEMOLISH" : "DRIVE STATUS")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(viewModel.safeTotalBytes > 0 ? TPTheme.heroLime : Color.white.opacity(0.60))

                        if viewModel.safeTotalBytes > 0 {
                            Text("\(viewModel.safeItems.count) \(viewModel.safeItems.count == 1 ? "snack" : "snacks")")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(TPTheme.heroEmerald.opacity(0.18))
                                .foregroundStyle(TPTheme.heroEmerald)
                                .clipShape(Capsule())
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(
                            viewModel.isScanning && viewModel.lastScannedAt == nil
                                ? "Sniffing…"
                                : ByteFormat.string(from: viewModel.safeTotalBytes)
                        )
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)

                        if viewModel.safeTotalBytes > 0 {
                            Text("of Safe Snacks ready to toss")
                                .font(.title3.weight(.medium))
                                .foregroundStyle(Color.white.opacity(0.76))
                        } else if !viewModel.isScanning {
                            Text("Spotless. This raccoon is starving.")
                                .font(.title3.weight(.medium))
                                .foregroundStyle(Color.white.opacity(0.72))
                        }
                    }

                    Text("Rebuilds automatically · Moves to Trash, never shredded · Undo anytime")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.58))
                }

                Spacer(minLength: 12)

                HStack(spacing: 10) {
                    if viewModel.safeTotalBytes > 0 {
                        Button {
                            viewModel.openSection(.safe)
                        } label: {
                            Text("Review List")
                                .font(.callout.weight(.medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.10))
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)

                        Button {
                            viewModel.quickSafeClean()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "bolt.fill")
                                    .font(.callout.weight(.bold))
                                Text("Feed the Panda")
                                    .font(.callout.weight(.bold))
                            }
                            .foregroundStyle(Color(red: 0.04, green: 0.12, blue: 0.08))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(TPTheme.heroEmerald)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .shadow(color: TPTheme.heroEmerald.opacity(0.35), radius: 10, x: 0, y: 3)
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.isScanning || viewModel.isCleaning)
                    } else {
                        Button {
                            viewModel.startScan()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.clockwise")
                                Text("Scan Again")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.isScanning || viewModel.isCleaning)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .background(TPTheme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    viewModel.safeTotalBytes > 0
                        ? TPTheme.heroEmerald.opacity(0.32)
                        : Color.white.opacity(0.10),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 5)
    }

    // MARK: - Top 5 Biggest Snacks Table

    private var biggestSnacksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("BIGGEST SNACKS ON YOUR MAC")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Click any row to inspect")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 4) {
                ForEach(biggestItems) { item in
                    Button {
                        switch item.safety {
                        case .safe: viewModel.openSection(.safe)
                        case .checkFirst: viewModel.openSection(.checkFirst)
                        case .personal: viewModel.openSection(.personal)
                        }
                        viewModel.inspectedItemID = item.id
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(item.safety.color)
                                .frame(width: 8, height: 8)

                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(item.safety.color.opacity(0.12))
                                    .frame(width: 30, height: 30)
                                Image(systemName: item.systemImage)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(item.safety.color)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(item.oneLineSummary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 10)

                            SafetyPill(safety: item.safety)

                            ProportionalSizeBar(
                                bytes: item.sizeBytes,
                                maxBytes: maxBiggestBytes,
                                color: item.safety.color,
                                width: 76,
                                height: 6
                            )

                            Text(item.formattedSize)
                                .font(.callout.weight(.bold).monospacedDigit())
                                .foregroundStyle(.primary)
                                .frame(minWidth: 72, alignment: .trailing)

                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .tpHoverRow(accent: item.safety.color, cornerRadius: 10)
                }
            }
            .padding(8)
            .tpHoverCard(cornerRadius: 14)
        }
    }

    private var emptySpotlessCard: some View {
        HStack(spacing: 14) {
            PandaMascotView(size: 46, mood: .hungry, showBadge: false)
            VStack(alignment: .leading, spacing: 3) {
                Text("Nothing left to raid.")
                    .font(.headline)
                Text("No large caches, old installers, or oversized leftovers turned up on this scan.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .tpHoverCard(cornerRadius: 14)
    }

    private func postCleanBanner(_ result: CleanResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundStyle(TPTheme.emerald)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        result.movedCount > 0
                            ? "Nom nom! Moved \(result.movedCount) \(result.movedCount == 1 ? "item" : "items") (\(result.formattedFreed)) to Trash."
                            : "No items were moved to Trash."
                    )
                    .font(.callout.weight(.semibold))
                    Text("Everything is sitting safely in your Mac's Trash if you ever want to fish it back.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Fish It Back (Open Trash)") {
                    viewModel.openTrashInFinder()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    viewModel.dismissSuccessBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderless)
            }

            if !result.failures.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Skipped \(result.failures.count) \(result.failures.count == 1 ? "item" : "items") (usually in use by an open app):")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TPTheme.amber)
                    ForEach(result.failures) { fail in
                        Text("• \(fail.title): \(fail.reason)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(TPTheme.emerald.opacity(0.11))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(TPTheme.emerald.opacity(0.32), lineWidth: 1)
        )
    }
}

// MARK: - Summary Card

private struct OverviewSummaryCard: View {
    let safety: SafetyLevel
    let title: String
    let bytes: Int64
    let count: Int
    let description: String
    let buttonTitle: String
    let isPrimary: Bool
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SafetyPill(safety: safety)
                Spacer()
                Text("\(count) \(count == 1 ? "item" : "items")")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Text(ByteFormat.string(from: bytes))
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)

            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            if isPrimary {
                Button(action: action) {
                    HStack(spacing: 5) {
                        Text(buttonTitle)
                            .font(.caption.weight(.semibold))
                        Image(systemName: "arrow.right")
                            .font(.caption2.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(safety.color)
                .controlSize(.regular)
            } else {
                Button(action: action) {
                    HStack(spacing: 5) {
                        Text(buttonTitle)
                            .font(.caption.weight(.semibold))
                        Image(systemName: "arrow.right")
                            .font(.caption2.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .tpHoverCard(accent: safety.color, cornerRadius: 14)
    }
}
