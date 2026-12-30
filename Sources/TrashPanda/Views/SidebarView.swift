import SwiftUI

struct SidebarView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var diary: RaccoonDiary
    @ObservedObject var sounds: SoundBox

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                LogoTile(size: 46)
                VStack(alignment: .leading, spacing: -1) {
                    Text("TrashPanda").font(TPFont.poster(25)).lineLimit(1).minimumScaleFactor(0.8)
                    if viewModel.isDemo {
                        Text("Demo, no real files")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Button { sounds.isMuted.toggle() } label: {
                    Image(systemName: sounds.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(sounds.isMuted ? "Turn sounds on" : "Turn sounds off")
                .accessibilityLabel(sounds.isMuted ? "Turn sounds on" : "Turn sounds off")
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 18)

            // Custom clickable nav items (never List(.sidebar))
            VStack(spacing: 3) {
                ForEach(SidebarSection.files) { navButton($0) }
                TPTheme.divider.frame(height: 1).padding(.vertical, 8).padding(.horizontal, 8)
                ForEach(SidebarSection.extras) { navButton($0) }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 16)
            rankCard
            trashCard
        }
        .frame(width: 236)
        .frame(maxHeight: .infinity)
        .background(TPTheme.sidebarBackground)
    }

    private func navButton(_ section: SidebarSection) -> some View {
        SidebarNavButton(
            section: section, badge: badge(for: section),
            accent: section.safetyFilter?.color ?? (section == .sniffTest ? TPTheme.mustard : TPTheme.blaze),
            isSelected: viewModel.selectedSection == section
        ) { viewModel.openSection(section) }
    }

    private var rankCard: some View {
        Button { viewModel.openSection(.den) } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(diary.rank.title).font(TPFont.title(16))
                    Spacer()
                    Text("\(diary.page.badges.count)/\(RaccoonBadge.allCases.count) badges")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                RankBar(progress: diary.rankProgress, height: 8)
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tpHoverCard()
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .help("See rank, shelf and badges")
    }

    private var trashCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("In the Trash").font(TPFont.title(16))
                Spacer()
                switch viewModel.trashSize {
                case .measured(let bytes):
                    Text(ByteFormat.string(from: bytes)).font(TPFont.title(16))
                case .locked:
                    Label("Locked", systemImage: "lock.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                case .unknown:
                    Text("–").font(TPFont.title(16)).foregroundStyle(.secondary)
                        .accessibilityLabel("Not measured yet")
                }
            }
            Text(viewModel.trashSize == .locked
                 ? "macOS won't let him look inside, so he can't tell you the size. Full Disk Access fixes that."
                 : "Everything he eats lands here. Put anything back until you empty it.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open the Trash") { viewModel.openTrashInFinder() }
                .buttonStyle(ChunkyButtonStyle())
            if viewModel.trashSize == .locked {
                Button("Let him look") { viewModel.openFullDiskAccessSettings() }
                    .buttonStyle(ChunkyButtonStyle())
                    .help("Opens Full Disk Access in System Settings. Turn on TrashPanda, then reopen it.")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tpHoverCard()
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
    }

    private func badge(for section: SidebarSection) -> String? {
        let bytes: Int64
        switch section {
        case .overview, .den: return nil
        case .sniffTest:
            let left = viewModel.sniffTest.deck(viewModel).count
            return left > 0 ? "\(left) \(left == 1 ? "card" : "cards")" : nil
        case .safe: bytes = viewModel.safeTotalBytes
        case .checkFirst: bytes = viewModel.checkFirstTotalBytes
        case .personal: bytes = viewModel.personalTotalBytes
        }
        return bytes > 0 ? ByteFormat.string(from: bytes) : nil
    }
}

private struct SidebarNavButton: View {
    let section: SidebarSection
    let badge: String?
    let accent: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(TPTheme.soot)
                    .frame(width: 28, height: 28)
                    .background(isSelected ? TPTheme.bone : accent)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text(section.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isSelected ? TPTheme.soot : Color.primary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let badge {
                    Text(badge)
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(isSelected ? TPTheme.soot : Color.secondary)
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(isSelected ? accent : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tpHoverRow()
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
