import SwiftUI

/// What the disk is full of. Segments are to scale; anything too thin to see gets a 4 pt minimum.
struct DiskBar: View {
    @ObservedObject var viewModel: AppViewModel

    private struct Segment: Identifiable {
        let id: String
        let bytes: Int64
        let color: Color
    }

    private var segments: [Segment] {
        let trashBytes = viewModel.trashSize.bytes ?? 0
        let known = viewModel.safeTotalBytes + viewModel.checkFirstTotalBytes + viewModel.personalTotalBytes + trashBytes
        return [
            Segment(id: viewModel.trashSize == .locked ? "Everything else, Trash included" : "Everything else", bytes: max(0, viewModel.diskStats.usedBytes - known), color: TPTheme.slateBar),
            Segment(id: "Not Food", bytes: viewModel.personalTotalBytes, color: TPTheme.sky),
            Segment(id: "Chewy", bytes: viewModel.checkFirstTotalBytes, color: TPTheme.mustard),
            Segment(id: "Safe Snacks", bytes: viewModel.safeTotalBytes, color: TPTheme.acid),
            Segment(id: "In the Trash", bytes: trashBytes, color: TPTheme.ink)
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
                                .frame(width: max(4, (proxy.size.width - 10) * Double(segment.bytes) / total))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .background(TPTheme.subtleSurface)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .animation(.easeInOut(duration: 0.5), value: viewModel.lastScannedAt)
            }
            .frame(height: 22)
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
