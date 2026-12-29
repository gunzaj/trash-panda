import SwiftUI

struct SidebarView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand Header
            HStack(spacing: 10) {
                PandaMascotView(size: 36, mood: .ready, showBadge: false)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text("TrashPanda")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                        Text("v1.0")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(TPTheme.subtleSurface)
                            .clipShape(Capsule())
                    }
                    Text("Alley-grade Mac cleaner")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 16)

            Text("SECTIONS")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.9)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)

            // Custom clickable nav items (never List(.sidebar))
            VStack(spacing: 4) {
                ForEach(SidebarSection.allCases) { section in
                    SidebarNavButton(
                        section: section,
                        badgeText: badgeText(for: section),
                        accent: accentColor(for: section),
                        isSelected: viewModel.selectedSection == section
                    ) {
                        viewModel.openSection(section)
                    }
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 16)

            // Compact Dumpster (Trash) widget at the bottom
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(TPTheme.subtleSurface)
                            .frame(width: 28, height: 28)
                        Image(systemName: "trash.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text("The Dumpster")
                            .font(.caption.weight(.semibold))
                        Text("Your Mac's Trash")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Text(ByteFormat.string(from: viewModel.trashBytes))
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.primary)
                }

                Text("Nothing is shredded. Everything lands here so you can undo anytime.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    viewModel.openTrashInFinder()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.caption2)
                        Text("Open Trash")
                            .font(.caption.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(12)
            .tpHoverCard(cornerRadius: 12)
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
        .frame(width: 236)
        .frame(maxHeight: .infinity)
        .background(TPTheme.sidebarBackground)
    }

    private func accentColor(for section: SidebarSection) -> Color {
        switch section {
        case .overview: return TPTheme.emerald
        case .safe: return SafetyLevel.safe.color
        case .checkFirst: return SafetyLevel.checkFirst.color
        case .personal: return SafetyLevel.personal.color
        }
    }

    private func badgeText(for section: SidebarSection) -> String? {
        switch section {
        case .overview:
            return nil
        case .safe:
            return viewModel.safeTotalBytes > 0 ? ByteFormat.string(from: viewModel.safeTotalBytes) : nil
        case .checkFirst:
            return viewModel.checkFirstTotalBytes > 0 ? ByteFormat.string(from: viewModel.checkFirstTotalBytes) : nil
        case .personal:
            return viewModel.personalTotalBytes > 0 ? ByteFormat.string(from: viewModel.personalTotalBytes) : nil
        }
    }
}

private struct SidebarNavButton: View {
    let section: SidebarSection
    let badgeText: String?
    let accent: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                // Active left accent bar
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(isSelected ? accent : Color.clear)
                    .frame(width: 3, height: 20)

                Image(systemName: section.systemImage)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(isSelected ? accent : accent.opacity(0.80))
                    .frame(width: 18)

                Text(section.title)
                    .font(.callout.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let badge = badgeText {
                    Text(badge)
                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(isSelected ? accent.opacity(0.20) : TPTheme.subtleSurface)
                        .foregroundStyle(isSelected ? accent : .secondary)
                        .clipShape(Capsule())
                }
            }
            .padding(.vertical, 8)
            .padding(.leading, 6)
            .padding(.trailing, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tpHoverRow(isSelected: isSelected, accent: accent, cornerRadius: 9)
    }
}
