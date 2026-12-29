import SwiftUI

struct ConfirmTrashSheet: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var diary: RaccoonDiary

    private var selected: [CleanupItem] {
        viewModel.selectedItems.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private var riskyCount: Int {
        selected.filter { $0.safety != .safe }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                PandaMascotView(size: 84, mood: .jackpot, hat: diary.rank.hat, live: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Feed him \(ByteFormat.string(from: viewModel.selectedTotalBytes))?")
                        .font(TPFont.poster(38))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(selected.count) \(selected.count == 1 ? "item moves" : "items move") to your Mac's Trash. Nothing is deleted, and you can put anything back until you empty it.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if riskyCount > 0 {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text("\(riskyCount) of these \(riskyCount == 1 ? "is" : "are") not a Safe Snack. Your Mac won't remake \(riskyCount == 1 ? "it" : "them"), so check the list.")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(TPTheme.soot)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(TPTheme.mustard))
            }

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 0) {
                    ForEach(selected) { item in
                        HStack(spacing: 10) {
                            ItemTile(symbol: item.systemImage, color: item.safety.color, size: 26)
                            Text(item.title)
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            if item.safety != .safe { SafetyPill(safety: item.safety) }
                            Text(item.formattedSize)
                                .font(TPFont.title(15))
                                .frame(minWidth: 66, alignment: .trailing)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(maxHeight: 250)
            .background(TPTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(TPTheme.cardBorder, lineWidth: 1))

            HStack {
                Button("Not yet") { viewModel.showingConfirmSheet = false }
                    .buttonStyle(ChunkyButtonStyle(large: true))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Move to Trash") { viewModel.executeMoveToTrash() }
                    .buttonStyle(ChunkyButtonStyle(kind: .acid, large: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 560)
        .background(TPTheme.canvasBackground)
    }
}
