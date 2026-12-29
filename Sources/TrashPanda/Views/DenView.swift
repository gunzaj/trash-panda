import SwiftUI

/// Rank, hats and badges.
struct DenView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var diary: RaccoonDiary
    @StateObject private var holder = RaccoonHolder()

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 22) {
                portrait
                ladder
                badges
                Text("Only Safe Snacks count toward rank, so there's never a reason to toss something you need. All of this stays on your Mac: sizes and counts, never file names.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
    }

    private var portrait: some View {
        HStack(alignment: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(diary.rank.title)
                    .font(TPFont.poster(78))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(nextLine)
                    .font(.system(size: 15, weight: .semibold))
                RankBar(progress: diary.rankProgress, track: TPTheme.fixed(0xA94300), height: 13)
                    .frame(maxWidth: 380)
                HStack(spacing: 26) {
                    stat(ByteFormat.string(from: diary.page.safeBytes), "of Safe Snacks eaten")
                    stat("\(diary.page.meals)", diary.page.meals == 1 ? "meal" : "meals")
                    stat(ByteFormat.string(from: diary.page.biggestMeal), "biggest meal")
                }
                .padding(.top, 8)
            }
            .foregroundStyle(TPTheme.soot)
            .padding(.vertical, 28)
            Spacer(minLength: 12)
            LiveRaccoon(rig: holder.rig, anchor: holder.anchor, mood: .jackpot, hat: diary.rank.hat, height: 262)
                .onTapGesture {
                    holder.rig.boop()
                    viewModel.sounds.play(.boop)
                    diary.recordBoop()
                }
                .padding(.trailing, 14)
                .padding(.top, 30)
                // Sink the can behind the card's edge so it isn't floating
                .padding(.bottom, -16)
        }
        .padding(.horizontal, 26)
        .background(TPTheme.blazeGradient)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var nextLine: String {
        guard let next = diary.rank.next else { return "Top of the heap. There is no higher bin." }
        return "\(ByteFormat.string(from: next.threshold - diary.page.safeBytes)) of Safe Snacks to \(next.title)"
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(TPFont.poster(30))
            Text(label).font(.system(size: 12, weight: .medium))
        }
    }

    private var ladder: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Climb the heap").font(TPFont.title(19)).padding(.leading, 4)
            HStack(spacing: 10) {
                ForEach(RaccoonRank.all) { rank in rung(rank) }
            }
        }
    }

    private func rung(_ rank: RaccoonRank) -> some View {
        let reached = diary.rank.id >= rank.id
        let current = diary.rank.id == rank.id
        return VStack(spacing: 7) {
            PandaMascotView(size: 58, mood: current ? .jackpot : .ready, hat: rank.hat)
                .saturation(reached ? 1 : 0)
                .opacity(reached ? 1 : 0.45)
            Text(rank.title)
                .font(.system(size: 12, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(rank.threshold == 0 ? "Start here" : ByteFormat.string(from: rank.threshold))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(TPTheme.cardSurface))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(current ? TPTheme.blaze : TPTheme.cardBorder, lineWidth: current ? 3 : 1)
        )
        .help(rank.perk)
        .accessibilityElement(children: .combine)
        .accessibilityValue(current ? "Current rank" : reached ? "Reached" : "Locked. \(rank.perk)")
    }

    private var badges: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Badges").font(TPFont.title(19)).padding(.leading, 4)
            badgeRow(Array(RaccoonBadge.allCases.prefix(4)))
            badgeRow(Array(RaccoonBadge.allCases.dropFirst(4)))
        }
    }

    private func badgeRow(_ row: [RaccoonBadge]) -> some View {
        HStack(spacing: 10) {
            ForEach(row) { badge in
                let earned = diary.page.badges.contains(badge)
                HStack(alignment: .top, spacing: 10) {
                    ItemTile(symbol: badge.systemImage, color: earned ? badge.color : TPTheme.slateBar.opacity(0.5), size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(badge.title).font(.system(size: 13, weight: .bold))
                        Text(badge.howTo)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(TPTheme.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(TPTheme.cardBorder, lineWidth: 1))
                .accessibilityElement(children: .combine)
                .accessibilityValue(earned ? "Earned" : "Not earned yet")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
