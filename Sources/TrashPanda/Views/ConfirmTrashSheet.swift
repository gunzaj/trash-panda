import SwiftUI

struct ConfirmTrashSheet: View {
    @ObservedObject var viewModel: AppViewModel

    private var selected: [CleanupItem] {
        viewModel.selectedItems.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private var includesCheckFirstOrPersonal: Bool {
        selected.contains { $0.safety != .safe }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                PandaMascotView(size: 56, mood: .jackpot)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Feed the Panda?")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("Moving \(selected.count) \(selected.count == 1 ? "item" : "items") (\(ByteFormat.string(from: viewModel.selectedTotalBytes))) to your Mac's Trash.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "arrow.uturn.backward.circle.fill")
                    .foregroundStyle(TPTheme.emerald)
                Text("Nothing is permanently deleted — everything goes to Trash so you can undo anytime.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TPTheme.emerald.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(TPTheme.emerald.opacity(0.25), lineWidth: 1)
            )

            if includesCheckFirstOrPersonal {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(TPTheme.amber)
                    Text("Your selection includes Chewy or Not Food items. Double-check the list below before tossing.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(TPTheme.amber.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(TPTheme.amber.opacity(0.30), lineWidth: 1)
                )
            }

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 6) {
                    ForEach(selected) { item in
                        HStack(spacing: 10) {
                            Image(systemName: item.systemImage)
                                .foregroundStyle(item.safety.color)
                                .frame(width: 18)
                            Text(item.title)
                                .font(.callout.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            SafetyPill(safety: item.safety)
                            Text(item.formattedSize)
                                .font(.callout.monospacedDigit().weight(.semibold))
                                .frame(minWidth: 72, alignment: .trailing)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(TPTheme.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(TPTheme.cardBorder, lineWidth: 1)
                        )
                    }
                }
            }
            .frame(maxHeight: 230)

            HStack {
                Button("Cancel") {
                    viewModel.showingConfirmSheet = false
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Feed the Panda (\(ByteFormat.string(from: viewModel.selectedTotalBytes)))") {
                    viewModel.executeMoveToTrash()
                }
                .buttonStyle(.borderedProminent)
                .tint(TPTheme.emerald)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 540)
        .background(TPTheme.canvasBackground)
    }
}
