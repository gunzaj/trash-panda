import SwiftUI

/// One sticker on the stage. Usually one item; the last one can stand for all the small leftovers.
struct StageSnack: Identifiable {
    let id: String
    let itemIDs: [String]
    let title: String
    let symbol: String
    let bytes: Int64
}

/// Where things go on the stage for a given width.
struct StageLayout {
    static let height: CGFloat = 452

    let size: CGSize

    /// The whole square artwork, as tall as the stage.
    var art: CGRect {
        CGRect(x: size.width * 0.58 - size.height / 2, y: 0, width: size.height, height: size.height)
    }

    /// Room for the headline, left of his whiskers.
    var textWidth: CGFloat { max(220, art.minX + art.width * 0.245 - 38) }

    /// Columns on the wall at the right for the biggest snacks, then a row on the ground at the left.
    func slots(for count: Int) -> [CGPoint] {
        let can = Logo.canEdges(art)
        let ground = stride(from: CGFloat(58), through: can.lowerBound - 40, by: 72).map { CGPoint(x: $0, y: size.height - 62) }
        let columns = size.width > 1_060 ? 3 : 2
        let rows = count > ground.count + columns * 3 ? 4 : 3
        var wall: [CGPoint] = []
        for row in 0..<rows {
            for column in (0..<columns).reversed() {
                wall.append(CGPoint(
                    x: size.width - 52 - CGFloat(column) * 80,
                    y: 62 + CGFloat(row) * (size.height - 124) / CGFloat(rows - 1)
                ))
            }
        }
        return wall + ground
    }

    func isOverCan(_ point: CGPoint) -> Bool {
        art.insetBy(dx: art.width * 0.16, dy: art.height * 0.07).contains(point)
    }
}

/// What's in the air, under the pointer and already fed on the stage.
@MainActor
final class StageModel: TossEngine {
    @Published var airborne: Set<String> = []
    @Published var hoveredID: String?
    @Published var draggedID: String?
    @Published var dragOffset: CGSize = .zero
    private var history: [StageSnack] = []

    private static let biteLines = ["Crunchy.", "Tastes like 2019.", "Needs salt.", "Mmm. Stale.", "Oh, that's old.", "More.", "Notes of cardboard.", "I barely chewed that."]
    private static let pokeLines = ["Do that again. See what happens.", "I bite, you know.", "Hands where I can see them.", "That's my face.", "You're not food. Yet."]
    private static let missLines = ["So close.", "I have short arms.", "In the can. The big round thing."]
    private static let spitLines = ["Fine. Back it goes.", "I wasn't done with that.", "Ptooey."]

    func toss(_ snack: StageSnack, from: CGPoint, layout: StageLayout, sounds: SoundBox, landed: @escaping @MainActor () -> Void) {
        guard !airborne.contains(snack.id) else { return }
        airborne.insert(snack.id)
        sounds.play(.pick)
        launch(symbol: snack.symbol, color: TPTheme.acid, from: from, to: Logo.mouth(in: layout.art)) { [weak self] in
            landed()
            sounds.play(.crunch)
            guard let self else { return }
            self.airborne.remove(snack.id)
            self.history.append(snack)
            self.say(Self.biteLines.randomElement())
        }
    }

    /// The last snack he was fed that is still picked.
    func lastFed(in picked: Set<String>) -> StageSnack? {
        history.last { !$0.itemIDs.filter(picked.contains).isEmpty }
    }

    func spitOut(sounds: SoundBox) {
        sounds.play(.spit)
        say(Self.spitLines.randomElement())
    }

    func poke(sounds: SoundBox, earnedBadge: Bool) {
        sounds.play(.poke)
        shake(1.5)
        say(earnedBadge ? "Ten pokes. New badge: Bad idea." : Self.pokeLines.randomElement())
    }

    func missed(sounds: SoundBox) {
        sounds.play(.spit)
        say(Self.missLines.randomElement())
    }
}
