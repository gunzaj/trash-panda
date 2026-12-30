import SwiftUI

/// Rank, the shelf of things he's dragged home, and badges.
struct DenView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var diary: RaccoonDiary

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                shelf
                Text("Badges").font(TPFont.poster(26)).padding(.leading, 4).padding(.top, 4)
                badgeRow(Array(RaccoonBadge.allCases.prefix(4)))
                badgeRow(Array(RaccoonBadge.allCases.dropFirst(4)))
                Text("Only Safe Snacks count toward rank, so there's never a reason to toss something you need. All of this stays on your Mac: sizes and counts, never file names.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 4)
            }
            // The title bar already leaves a gap above
            .padding([.horizontal, .bottom], 14)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
    }

    private var shelf: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 30) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(diary.rank.title)
                        .font(TPFont.poster(100))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(height: 92)
                    Text(diary.nextRankLine).font(.system(size: 15, weight: .semibold))
                    RankBar(progress: diary.rankProgress, track: TPTheme.fixed(0x8F4000), height: 14)
                        .frame(maxWidth: 440)
                }
                Spacer(minLength: 0)
                HStack(spacing: 24) {
                    stat(ByteFormat.string(from: diary.page.safeBytes), "eaten")
                    stat("\(diary.page.meals)", diary.page.meals == 1 ? "meal" : "meals")
                    stat(ByteFormat.string(from: diary.page.biggestMeal), "biggest meal")
                }
                .fixedSize()
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 24)

            HStack(spacing: 0) {
                ForEach(RaccoonRank.all) { rank in
                    let locked = rank.id > diary.rank.id
                    TrophyArt(rank: rank.id, locked: locked)
                        .frame(width: 112, height: 108)
                        .frame(maxWidth: .infinity)
                        .help(locked ? "\(rank.trophy). Comes with \(rank.title)" : rank.trophy)
                        .accessibilityElement()
                        .accessibilityLabel("\(rank.trophy), \(locked ? "locked" : "earned")")
                }
            }
            .padding(.horizontal, 16)

            VStack(spacing: 0) {
                TPTheme.fixed(0x5A2700).frame(height: 13)
                TPTheme.fixed(0x3B1900).frame(height: 7)
            }

            HStack(alignment: .top, spacing: 0) {
                ForEach(RaccoonRank.all) { rank in
                    let current = rank.id == diary.rank.id
                    VStack(spacing: 2) {
                        Text(rank.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(current ? TPTheme.bone : TPTheme.soot)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(current ? TPTheme.soot : Color.clear))
                        Text(rank.threshold == 0 ? "Start here" : ByteFormat.string(from: rank.threshold))
                            .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(current ? "Current rank" : "")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .background(TPTheme.blazeDeep)
        }
        .foregroundStyle(TPTheme.soot)
        .background(TPTheme.blaze)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(TPFont.poster(34))
            Text(label).font(.system(size: 13, weight: .semibold))
        }
    }

    private func badgeRow(_ row: [RaccoonBadge]) -> some View {
        HStack(spacing: 12) {
            ForEach(row) { badge in
                let earned = diary.page.badges.contains(badge)
                HStack(alignment: .top, spacing: 11) {
                    BadgeSticker(badge: badge, earned: earned, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(badge.title).font(.system(size: 14, weight: .bold))
                        Text(badge.howTo)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(13)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(TPTheme.cardSurface))
                .accessibilityElement(children: .combine)
                .accessibilityValue(earned ? "Earned" : "Not earned yet")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Round, slightly crooked once earned. A lock until then.
struct BadgeSticker: View {
    let badge: RaccoonBadge
    let earned: Bool
    var size: CGFloat = 42

    var body: some View {
        Image(systemName: earned ? badge.systemImage : "lock.fill")
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(earned ? TPTheme.soot : Color.secondary)
            .frame(width: size, height: size)
            .background(Circle().fill(earned ? badge.color : TPTheme.subtleSurface))
            .rotationEffect(.degrees(earned ? -6 : 0))
            .accessibilityHidden(true)
    }
}
