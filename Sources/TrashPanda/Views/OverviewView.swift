import SwiftUI

struct OverviewView: View {
    @ObservedObject var viewModel: AppViewModel

    private var biggestItems: [CleanupItem] {
        Array(viewModel.items.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(5))
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 14) {
                StageView(viewModel: viewModel, stage: viewModel.stage, diary: viewModel.diary)

                HStack(spacing: 18) {
                    DiskBar(viewModel: viewModel)
                    if viewModel.isScanning {
                        Button("Stop sniffing") { viewModel.cancelScan() }
                            .buttonStyle(ChunkyButtonStyle())
                    } else if viewModel.safeTotalBytes > 0 {
                        // With nothing to feed him, the stage shows this button instead.
                        Button { viewModel.startScan() } label: {
                            Label("Sniff again", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(ChunkyButtonStyle(dimmed: viewModel.isCleaning))
                        .disabled(viewModel.isCleaning)
                        .help("Scan again (⌘R)")
                    }
                }
                .padding(16)
                .tpHoverCard()

                HStack(alignment: .top, spacing: 14) {
                    PileCard(
                        safety: .safe, bytes: viewModel.safeTotalBytes, count: viewModel.safeItems.count,
                        description: "Caches and logs your apps remake on their own.",
                        buttonTitle: "See the list"
                    ) { viewModel.openSection(.safe) }

                    PileCard(
                        safety: .checkFirst, bytes: viewModel.checkFirstTotalBytes, count: viewModel.checkFirstItems.count,
                        description: "Installers, simulators and AI models. Decide one at a time.",
                        buttonTitle: "Start Sniff Test"
                    ) { viewModel.openSection(.sniffTest) }

                    PileCard(
                        safety: .personal, bytes: viewModel.personalTotalBytes, count: viewModel.personalItems.count,
                        description: "Your own big files. He never picks these for you.",
                        buttonTitle: "Browse files"
                    ) { viewModel.openSection(.personal) }
                }
                .fixedSize(horizontal: false, vertical: true)

                if !biggestItems.isEmpty { biggestCard }
                if viewModel.skippedProtectedFolders > 0 { protectedFoldersTip }
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
    }

    private var biggestCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Biggest things he found")
                .font(TPFont.title(19))
                .padding(.leading, 4)
                .padding(.top, 8)
            VStack(spacing: 2) {
                ForEach(biggestItems) { biggestRow($0) }
            }
            .padding(6)
            .tpHoverCard()
        }
    }

    private func biggestRow(_ item: CleanupItem) -> some View {
        Button {
            switch item.safety {
            case .safe: viewModel.openSection(.safe)
            case .checkFirst: viewModel.openSection(.checkFirst)
            case .personal: viewModel.openSection(.personal)
            }
            viewModel.inspect(item)
        } label: {
            HStack(spacing: 12) {
                ItemTile(symbol: item.systemImage, color: item.safety.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(item.oneLineSummary)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 10)
                SafetyPill(safety: item.safety)
                ProportionalSizeBar(bytes: item.sizeBytes, maxBytes: biggestItems.first?.sizeBytes ?? 1, color: item.safety.color, width: 76, height: 7)
                Text(item.formattedSize)
                    .font(TPFont.title(16))
                    .foregroundStyle(.primary)
                    .frame(minWidth: 68, alignment: .trailing)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tpHoverRow(accent: item.safety.color)
    }

    private var protectedFoldersTip: some View {
        HStack(spacing: 12) {
            ItemTile(symbol: "lock.fill", color: TPTheme.mustard, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text("macOS kept him out of \(viewModel.skippedProtectedFolders) \(viewModel.skippedProtectedFolders == 1 ? "folder" : "folders")")
                    .font(.system(size: 13, weight: .semibold))
                Text("Optional. Turn on Full Disk Access if you want those checked too.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open Settings") { viewModel.openFullDiskAccessSettings() }
                .buttonStyle(ChunkyButtonStyle())
        }
        .padding(12)
        .tpHoverCard()
    }
}

/// One of the three piles, filled with its safety color.
private struct PileCard: View {
    let safety: SafetyLevel
    let bytes: Int64
    let count: Int
    let description: String
    let buttonTitle: String
    let action: () -> Void
    @StateObject private var hover = HoverState()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(safety.label).font(.system(size: 14, weight: .bold))
                Spacer()
                Text("\(count) \(count == 1 ? "item" : "items")")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
            }
            Text(bytes > 0 ? ByteFormat.string(from: bytes) : "None")
                .font(TPFont.poster(46))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(description)
                .font(.system(size: 13, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            Button(buttonTitle, action: action)
                .buttonStyle(ChunkyButtonStyle(kind: .soot, dimmed: count == 0))
                .disabled(count == 0)
        }
        .foregroundStyle(TPTheme.soot)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(safety.color))
        .offset(y: hover.isHovered ? -3 : 0)
        .animation(TPTheme.spring, value: hover.isHovered)
        .onHover { hover.isHovered = $0 }
    }
}
