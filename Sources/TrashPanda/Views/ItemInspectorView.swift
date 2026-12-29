import AppKit
import SwiftUI

private final class CopyFeedbackState: ObservableObject {
    @Published var copiedPath = false
}

struct ItemInspectorView: View {
    let item: CleanupItem?
    @ObservedObject var viewModel: AppViewModel
    @StateObject private var copyState = CopyFeedbackState()

    var body: some View {
        if let item {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 16) {
                    // Header Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(item.safety.color.opacity(0.14))
                                    .frame(width: 44, height: 44)
                                Image(systemName: item.systemImage)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(item.safety.color)
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(item.title)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .fixedSize(horizontal: false, vertical: true)
                                SafetyPill(safety: item.safety)
                            }
                        }

                        Divider()
                            .overlay(TPTheme.divider)

                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("SIZE ON SSD")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)
                                Text(item.formattedSize)
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("LAST CHANGED")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)
                                Text(item.formattedLastModified)
                                    .font(.callout.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(14)
                    .tpHoverCard(accent: item.safety.color, cornerRadius: 14)

                    // Panda Safety Inspection — 3 Visual Status Tiles
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PANDA SAFETY INSPECTION")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(0.9)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            statusTile(
                                label: "Breaks apps?",
                                value: breaksStatus(for: item).0,
                                tint: breaksStatus(for: item).1,
                                icon: breaksStatus(for: item).2
                            )
                            statusTile(
                                label: "Rebuilds itself?",
                                value: rebuildsStatus(for: item).0,
                                tint: rebuildsStatus(for: item).1,
                                icon: rebuildsStatus(for: item).2
                            )
                            statusTile(
                                label: "Undo in Trash?",
                                value: item.allowsTrash ? "YES" : "GUIDED",
                                tint: item.allowsTrash ? TPTheme.emerald : TPTheme.amber,
                                icon: item.allowsTrash ? "arrow.uturn.backward.circle.fill" : "terminal.fill"
                            )
                        }
                    }

                    // Plain-English Explanation Cards
                    explanationCard(
                        kicker: "WHAT IS THIS?",
                        icon: "questionmark.circle.fill",
                        tint: item.safety.color,
                        text: item.whatIsThis
                    )

                    explanationCard(
                        kicker: "WHAT HAPPENS IF I TOSS IT?",
                        icon: "trash.circle.fill",
                        tint: item.safety.color,
                        text: item.whatHappensIfDeleted
                    )

                    if let note = item.extraNote {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption)
                                .foregroundStyle(TPTheme.amber)
                                .padding(.top, 2)
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .background(TPTheme.amber.opacity(0.09))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(TPTheme.amber.opacity(0.25), lineWidth: 1)
                        )
                    }

                    // Guided command box (e.g., Docker prune)
                    if let command = item.guidedCommand {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("SAFE TERMINAL COMMAND")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .tracking(0.8)
                                    .foregroundStyle(TPTheme.amber)
                                Spacer()
                                if viewModel.copiedCommandMessage != nil {
                                    Text("Copied!")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(TPTheme.emerald)
                                }
                            }

                            Text(command)
                                .font(.system(size: 11.5, design: .monospaced))
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(TPTheme.subtleSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .textSelection(.enabled)

                            Button {
                                viewModel.copyGuidedCommand(for: item)
                            } label: {
                                Label("Copy Command", systemImage: "doc.on.doc")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TPTheme.amber)
                            .controlSize(.regular)
                        }
                        .padding(12)
                        .tpHoverCard(accent: TPTheme.amber, cornerRadius: 12)
                    }

                    // Monospace Location Pill + Actions
                    VStack(alignment: .leading, spacing: 8) {
                        Text("LOCATION ON DISK")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(0.9)
                            .foregroundStyle(.secondary)

                        Text(item.displayPath)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(TPTheme.subtleSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        HStack(spacing: 8) {
                            Button {
                                viewModel.revealInFinder(item)
                            } label: {
                                Label("Show in Finder", systemImage: "folder")
                                    .font(.caption.weight(.medium))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.regular)

                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(item.url.path, forType: .string)
                                copyState.copiedPath = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                    copyState.copiedPath = false
                                }
                            } label: {
                                Label(copyState.copiedPath ? "Copied" : "Copy Path", systemImage: copyState.copiedPath ? "checkmark" : "doc.on.doc")
                                    .font(.caption.weight(.medium))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.regular)
                        }
                    }

                    // Primary Select / Unselect button
                    if item.allowsTrash {
                        let isSelected = viewModel.isSelected(item)
                        Button {
                            viewModel.toggleSelection(for: item)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle.fill")
                                Text(isSelected ? "Picked for Trash (Click to Undo)" : "Pick for Trash (\(item.formattedSize))")
                                    .font(.callout.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(isSelected ? TPTheme.slateBar : item.safety.color)
                        .controlSize(.large)
                    }
                }
                .padding(18)
            }
            .background(TPTheme.headerBackground)
        } else {
            VStack(spacing: 10) {
                Spacer()
                PandaMascotView(size: 52, mood: .ready, showBadge: false)
                Text("Select an item to inspect")
                    .font(.headline)
                Text("TrashPanda explains what each folder is and whether tossing it is safe.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(TPTheme.headerBackground)
        }
    }

    private func breaksStatus(for item: CleanupItem) -> (String, Color, String) {
        if !item.allowsTrash {
            return ("NO", TPTheme.emerald, "checkmark.shield.fill")
        }
        switch item.safety {
        case .safe:
            return ("NO", TPTheme.emerald, "checkmark.circle.fill")
        case .checkFirst:
            return ("CHECK", TPTheme.amber, "exclamationmark.triangle.fill")
        case .personal:
            return ("NO", TPTheme.indigo, "doc.fill")
        }
    }

    private func rebuildsStatus(for item: CleanupItem) -> (String, Color, String) {
        if !item.allowsTrash {
            return ("AUTO", TPTheme.emerald, "arrow.triangle.2.circlepath")
        }
        switch item.safety {
        case .safe:
            return ("YES", TPTheme.emerald, "arrow.triangle.2.circlepath")
        case .checkFirst:
            return ("RE-DL", TPTheme.amber, "arrow.down.circle.fill")
        case .personal:
            return ("NO", TPTheme.indigo, "hand.raised.fill")
        }
    }

    private func statusTile(label: String, value: String, tint: Color, icon: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.callout.weight(.semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(0.09))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(tint.opacity(0.24), lineWidth: 1)
        )
    }

    private func explanationCard(kicker: String, icon: String, tint: Color, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(tint)
                Text(kicker)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
            }
            Text(text)
                .font(.callout)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(TPTheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(TPTheme.cardBorder, lineWidth: 1)
        )
    }
}
