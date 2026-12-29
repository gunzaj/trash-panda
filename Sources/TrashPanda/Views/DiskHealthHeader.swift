import SwiftUI

/// Compact header for the list screens: him, one line, and the scan button.
struct DiskHealthHeader: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var diary: RaccoonDiary

    private var title: String {
        if viewModel.isScanning { return "Sniffing…" }
        if viewModel.lastScannedAt == nil { return "Hungry?" }
        return "\(viewModel.diskStats.formattedFree) free"
    }

    private var line: String {
        if viewModel.isScanning { return viewModel.scanStatusMessage }
        if viewModel.lastScannedAt == nil { return viewModel.pandaLine }
        if viewModel.safeTotalBytes > 0 {
            return "\(ByteFormat.string(from: viewModel.safeTotalBytes)) of Safe Snacks still on the floor."
        }
        return "Safe Snacks are all gone. He checked twice."
    }

    var body: some View {
        HStack(spacing: 14) {
            PandaMascotView(size: 54, mood: viewModel.pandaMood, hat: diary.rank.hat, live: true)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(TPFont.poster(30))
                Text(line)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)
            if viewModel.isScanning {
                Button("Stop sniffing") { viewModel.cancelScan() }
                    .buttonStyle(ChunkyButtonStyle())
            } else {
                Button { viewModel.startScan() } label: {
                    Label("Sniff again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(ChunkyButtonStyle(dimmed: viewModel.isCleaning))
                .disabled(viewModel.isCleaning)
                .help("Scan again (⌘R)")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(TPTheme.headerBackground)
    }
}

/// What the disk is full of. Segments are to scale; anything too thin to see gets a 4 pt minimum.
struct DiskBar: View {
    @ObservedObject var viewModel: AppViewModel

    private struct Segment: Identifiable {
        let id: String
        let bytes: Int64
        let color: Color
    }

    private var segments: [Segment] {
        let known = viewModel.safeTotalBytes + viewModel.checkFirstTotalBytes + viewModel.personalTotalBytes
        return [
            Segment(id: "Everything else", bytes: max(0, viewModel.diskStats.usedBytes - known), color: TPTheme.slateBar),
            Segment(id: "Not Food", bytes: viewModel.personalTotalBytes, color: TPTheme.sky),
            Segment(id: "Chewy", bytes: viewModel.checkFirstTotalBytes, color: TPTheme.mustard),
            Segment(id: "Safe Snacks", bytes: viewModel.safeTotalBytes, color: TPTheme.acid)
        ]
    }

    private var freeColor: Color {
        let free = 1 - viewModel.diskStats.usedFraction
        if viewModel.diskStats.totalBytes == 0 { return .secondary }
        if free < 0.12 { return TPTheme.dangerText }
        return free < 0.22 ? TPTheme.mustardText : TPTheme.acidText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(viewModel.diskStats.volumeName).font(TPFont.title(17))
                Text("\(viewModel.diskStats.formattedUsed) used of \(viewModel.diskStats.formattedTotal)")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(viewModel.diskStats.formattedFree) free")
                    .font(TPFont.title(17))
                    .foregroundStyle(freeColor)
            }
            GeometryReader { proxy in
                let total = Double(max(1, viewModel.diskStats.totalBytes))
                HStack(spacing: 2) {
                    ForEach(segments) { segment in
                        if segment.bytes > 0 {
                            Rectangle()
                                .fill(segment.color)
                                .frame(width: max(4, (proxy.size.width - 8) * Double(segment.bytes) / total))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .background(TPTheme.subtleSurface)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .animation(.easeInOut(duration: 0.5), value: viewModel.lastScannedAt)
            }
            .frame(height: 18)
            HStack(spacing: 14) {
                ForEach(segments.filter { $0.bytes > 0 }) { segment in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 3).fill(segment.color).frame(width: 10, height: 10)
                        Text("\(segment.id) \(ByteFormat.string(from: segment.bytes))")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
