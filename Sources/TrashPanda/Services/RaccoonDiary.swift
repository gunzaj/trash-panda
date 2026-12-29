import Foundation
import SwiftUI

/// Ranks are earned with Safe Snacks only. Tossing Chewy or personal files moves nothing here, on purpose.
struct RaccoonRank: Identifiable, Equatable {
    let id: Int
    let title: String
    let threshold: Int64
    let perk: String
    let hat: RaccoonHat

    private static let gb: Int64 = 1_000_000_000

    static let all: [RaccoonRank] = [
        .init(id: 0, title: "Hungry Kit", threshold: 0, perk: "Everyone starts somewhere", hat: .none),
        .init(id: 1, title: "Curb Crawler", threshold: 2 * gb, perk: "Unlocks the bottle cap", hat: .bottleCap),
        .init(id: 2, title: "Bin Regular", threshold: 10 * gb, perk: "The bins know his name", hat: .bottleCap),
        .init(id: 3, title: "Dumpster Duke", threshold: 25 * gb, perk: "Unlocks the traffic cone", hat: .cone),
        .init(id: 4, title: "Alley Boss", threshold: 60 * gb, perk: "Pigeons step aside", hat: .cone),
        .init(id: 5, title: "Trash Royalty", threshold: 120 * gb, perk: "Unlocks the crown", hat: .crown)
    ]

    static func rank(for bytes: Int64) -> RaccoonRank {
        all.last { bytes >= $0.threshold } ?? all[0]
    }

    var next: RaccoonRank? {
        Self.all.first { $0.id == id + 1 }
    }
}

/// Half of these reward looking before tossing. That balance is a design rule, see DESIGN.md.
enum RaccoonBadge: String, CaseIterable, Identifiable, Codable {
    case firstBite, labelReader, cleanPlate, pickyEater, bigGulp, secondThoughts, noseBoop, nightShift

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstBite: return "First bite"
        case .labelReader: return "Label reader"
        case .cleanPlate: return "Clean plate"
        case .pickyEater: return "Picky eater"
        case .bigGulp: return "Big gulp"
        case .secondThoughts: return "Second thoughts"
        case .noseBoop: return "Nose boop"
        case .nightShift: return "Night shift"
        }
    }

    var howTo: String {
        switch self {
        case .firstBite: return "Feed him one Safe Snack"
        case .labelReader: return "Read what 10 different items do"
        case .cleanPlate: return "Finish every Safe Snack in one meal"
        case .pickyEater: return "Keep 5 things in Sniff Test"
        case .bigGulp: return "Feed him 10 GB of Safe Snacks at once"
        case .secondThoughts: return "Open the Trash to check on something"
        case .noseBoop: return "Boop the raccoon 10 times"
        case .nightShift: return "Feed him between 10 pm and 5 am"
        }
    }

    var systemImage: String {
        switch self {
        case .firstBite: return "fork.knife"
        case .labelReader: return "text.magnifyingglass"
        case .cleanPlate: return "sparkles"
        case .pickyEater: return "hand.raised.fill"
        case .bigGulp: return "takeoutbag.and.cup.and.straw.fill"
        case .secondThoughts: return "arrow.uturn.backward"
        case .noseBoop: return "hand.point.up.left.fill"
        case .nightShift: return "moon.stars.fill"
        }
    }

    var color: Color {
        switch self {
        case .firstBite, .cleanPlate, .bigGulp: return TPTheme.acid
        case .labelReader, .pickyEater, .secondThoughts: return TPTheme.sky
        case .noseBoop, .nightShift: return TPTheme.mustard
        }
    }
}

/// What one cleanup earned.
struct MealReport {
    let safeBytes: Int64
    let rankBefore: RaccoonRank
    let rankAfter: RaccoonRank
    let newBadges: [RaccoonBadge]
    var rankedUp: Bool { rankAfter.id > rankBefore.id }
}

/// Remembers rank and badges. Stored in this Mac's preferences and nowhere else.
/// It records sizes and counts, never file names or paths.
@MainActor
final class RaccoonDiary: ObservableObject {
    struct Page: Codable {
        var safeBytes: Int64 = 0
        var meals = 0
        var biggestMeal: Int64 = 0
        var boops = 0
        var kept = 0
        var labelsRead = 0
        var badges: Set<RaccoonBadge> = []
    }

    private static let storageKey = "raccoonDiary.v1"

    @Published private(set) var page: Page
    private let persists: Bool
    private var readThisSession: Set<String> = []

    init(demo: Bool) {
        persists = !demo
        if demo {
            page = Page(safeBytes: 18_400_000_000, meals: 6, biggestMeal: 7_900_000_000, boops: 4, kept: 3, labelsRead: 7,
                        badges: [.firstBite, .cleanPlate, .secondThoughts])
        } else if let data = UserDefaults.standard.data(forKey: Self.storageKey),
                  let saved = try? JSONDecoder().decode(Page.self, from: data) {
            page = saved
        } else {
            page = Page()
        }
    }

    var rank: RaccoonRank { RaccoonRank.rank(for: page.safeBytes) }

    /// 0...1 of the way to the next rank.
    var rankProgress: Double {
        guard let next = rank.next else { return 1 }
        let span = Double(next.threshold - rank.threshold)
        return min(1, max(0, Double(page.safeBytes - rank.threshold) / span))
    }

    func recordMeal(safeBytes: Int64, finishedEverySafeItem: Bool, at date: Date = Date()) -> MealReport {
        let before = rank
        guard safeBytes > 0 else {
            return MealReport(safeBytes: 0, rankBefore: before, rankAfter: before, newBadges: [])
        }
        page.safeBytes += safeBytes
        page.meals += 1
        page.biggestMeal = max(page.biggestMeal, safeBytes)

        var earned: [RaccoonBadge] = [.firstBite]
        if finishedEverySafeItem { earned.append(.cleanPlate) }
        if safeBytes >= 10_000_000_000 { earned.append(.bigGulp) }
        let hour = Calendar.current.component(.hour, from: date)
        if hour >= 22 || hour < 5 { earned.append(.nightShift) }
        let fresh = earned.filter { !page.badges.contains($0) }
        page.badges.formUnion(fresh)
        save()
        return MealReport(safeBytes: safeBytes, rankBefore: before, rankAfter: rank, newBadges: fresh)
    }

    func recordRead(_ itemID: String) {
        guard readThisSession.insert(itemID).inserted else { return }
        page.labelsRead += 1
        if page.labelsRead >= 10 { page.badges.insert(.labelReader) }
        save()
    }

    func recordKept(_ delta: Int) {
        page.kept = max(0, page.kept + delta)
        if page.kept >= 5 { page.badges.insert(.pickyEater) }
        save()
    }

    func recordBoop() {
        page.boops += 1
        if page.boops >= 10 { page.badges.insert(.noseBoop) }
        save()
    }

    func recordTrashVisit() {
        guard !page.badges.contains(.secondThoughts) else { return }
        page.badges.insert(.secondThoughts)
        save()
    }

    private func save() {
        guard persists, let data = try? JSONEncoder().encode(page) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }
}
