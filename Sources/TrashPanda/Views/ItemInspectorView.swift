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
                            ItemTile(symbol: item.systemImage, color: item.safety.color, size: 46)

                            VStack(alignment: .leading, spacing: 5) {
                                Text(item.title)
                                    .font(TPFont.title(19))
                                    .fixedSize(horizontal: false, vertical: true)
                                SafetyPill(safety: item.safety)
                            }
                        }

                        Divider()
                            .overlay(TPTheme.divider)

                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Size on disk")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                Text(item.formattedSize)
                                    .font(TPFont.poster(36))
                                    .monospacedDigit()
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("Last changed")
                                    .font(.system(size: 12))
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
                        Text("Panda safety inspection")
                            .font(TPFont.title(16))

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
                                value: item.allowsTrash ? "Yes" : "Guided",
                                tint: item.allowsTrash ? TPTheme.acid : TPTheme.mustard,
                                icon: item.allowsTrash ? "arrow.uturn.backward.circle.fill" : "terminal.fill"
                            )
                        }
                    }

                    // Plain-English Explanation Cards
                    explanationCard(
                        title: "What is this?",
                        text: item.whatIsThis
                    )

                    explanationCard(
                        title: "What happens if I toss it?",
                        text: item.whatHappensIfDeleted
                    )

                    if let note = item.extraNote {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption)
                                .foregroundStyle(TPTheme.mustardText)
                                .padding(.top, 2)
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .background(TPTheme.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(TPTheme.cardBorder, lineWidth: 1)
                        )
                    }

                    // Guided command box (e.g., Docker prune)
                    if let command = item.guidedCommand {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Safe Terminal command")
                                    .font(TPFont.title(16))
                                Spacer()
                                if viewModel.copiedCommandMessage != nil {
                                    Text("Copied!")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(TPTheme.acidText)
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
                                Label("Copy command", systemImage: "doc.on.doc")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(ChunkyButtonStyle(kind: .acid))
                        }
                        .padding(12)
                        .tpHoverCard()
                    }

                    // Monospace Location Pill + Actions
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Where it lives")
                            .font(TPFont.title(16))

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
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(ChunkyButtonStyle())

                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(item.url.path, forType: .string)
                                copyState.copiedPath = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                    copyState.copiedPath = false
                                }
                            } label: {
                                Label(copyState.copiedPath ? "Copied" : "Copy path", systemImage: copyState.copiedPath ? "checkmark" : "doc.on.doc")
                            }
                            .buttonStyle(ChunkyButtonStyle())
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
                                Text(isSelected ? "In the can. Take it back?" : "Feed him this (\(item.formattedSize))")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(ChunkyButtonStyle(kind: isSelected ? .card : .acid, large: true))
                    }
                }
                .padding(18)
            }
            .background(TPTheme.headerBackground)
        } else {
            VStack(spacing: 10) {
                Spacer()
                PandaMascotView(size: 72, mood: .ready, live: true)
                Text("Point at something")
                    .font(.headline)
                Text("He'll tell you what it is and what happens if you toss it.")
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
            return ("No", TPTheme.acid, "checkmark.shield.fill")
        }
        switch item.safety {
        case .safe:
            return ("No", TPTheme.acid, "checkmark.circle.fill")
        case .checkFirst:
            return ("Check first", TPTheme.mustard, "exclamationmark.triangle.fill")
        case .personal:
            return ("No", TPTheme.sky, "doc.fill")
        }
    }

    private func rebuildsStatus(for item: CleanupItem) -> (String, Color, String) {
        if !item.allowsTrash {
            return ("Yes", TPTheme.acid, "arrow.triangle.2.circlepath")
        }
        switch item.safety {
        case .safe:
            return ("Yes", TPTheme.acid, "arrow.triangle.2.circlepath")
        case .checkFirst:
            return ("Re-download", TPTheme.mustard, "arrow.down.circle.fill")
        case .personal:
            return ("No", TPTheme.sky, "hand.raised.fill")
        }
    }

    private func statusTile(label: String, value: String, tint: Color, icon: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
            Text(value)
                .font(TPFont.title(15))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 11))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .foregroundStyle(TPTheme.soot)
        .background(tint)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func explanationCard(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(TPFont.title(16))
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
