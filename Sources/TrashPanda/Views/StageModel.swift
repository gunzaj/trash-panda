import SwiftUI

/// One sticker on the stage. Usually one item; the last one can stand for all the small leftovers.
struct StageSnack: Identifiable {
    let id: String
    let itemIDs: [String]
    let title: String
    let summary: String
    let symbol: String
    let bytes: Int64
}

/// Where things go on the stage for a given width.
struct StageLayout {
    static let height: CGFloat = 436

    let size: CGSize
    let scale: CGFloat = 1.28

    var raccoonX: CGFloat { size.width * 0.63 }
    var origin: CGPoint {
        CGPoint(x: raccoonX - RaccoonArt.box.width / 2 * scale, y: size.height - 20 - RaccoonArt.box.height * scale)
    }
    /// Room for the headline, left of the raccoon.
    var textWidth: CGFloat { max(220, origin.x - 26) }

    func toBox(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x - origin.x) / scale, y: (p.y - origin.y) / scale)
    }

    func toStage(_ p: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + p.x * scale, y: origin.y + p.y * scale)
    }

    /// A row on the ground at the left, then columns on the wall at the right.
    var slots: [CGPoint] {
        let ground = stride(from: CGFloat(64), through: origin.x - 18, by: 80).map { CGPoint(x: $0, y: size.height - 62) }
        var wall: [CGPoint] = []
        let firstColumn = raccoonX + RaccoonArt.box.width / 2 * scale + 34
        for x in stride(from: firstColumn, through: size.width - 46, by: 86) {
            for row in 0..<4 {
                wall.append(CGPoint(x: x, y: 62 + CGFloat(row) * (size.height - 124) / 3))
            }
        }
        // Biggest snacks go on the wall, at eye level with him.
        return wall + ground
    }
}

/// Everything that moves on the stage. Flights and crumbs are drawn per frame, so they are not published.
@MainActor
final class StageModel: ObservableObject {
    struct Flight {
        let symbol: String
        let from: CGPoint
        let to: CGPoint
        let start: TimeInterval
        let duration: TimeInterval
        let size: CGFloat

        func progress(_ now: TimeInterval) -> CGFloat {
            clamp(CGFloat((now - start) / duration), 0, 1)
        }

        /// A lob: up, over, and down into the target.
        func position(_ now: TimeInterval) -> CGPoint {
            let t = progress(now)
            let peak = CGPoint(x: from.x + (to.x - from.x) * 0.55, y: min(from.y, to.y) - 120)
            let u = 1 - t
            return CGPoint(
                x: u * u * from.x + 2 * u * t * peak.x + t * t * to.x,
                y: u * u * from.y + 2 * u * t * peak.y + t * t * to.y
            )
        }
    }

    struct Crumb {
        let origin: CGPoint
        let velocity: CGVector
        let born: TimeInterval
        let color: Color
        let size: CGFloat
    }

    let rig = RaccoonRig()
    let anchor = ScreenAnchor()

    @Published var airborne: Set<String> = []
    @Published var hoveredID: String?
    @Published var draggedID: String?
    @Published var dragOffset: CGSize = .zero
    @Published private(set) var quip: String?

    /// Frames drawn so far. The photo tour uses it to measure frame rate.
    private(set) var frameCount = 0
    private(set) var flights: [Flight] = []
    private(set) var crumbs: [Crumb] = []
    private var quipToken = 0

    private static let biteLines = ["Crunchy.", "Tastes like 2019.", "Needs salt.", "Mmm. Stale.", "Oh, that's old.", "Is there more of this?", "Chewed twice. Regret nothing.", "Notes of cardboard."]
    private static let boopLines = ["Hey. That's my face.", "Rude. Do it again.", "I bite, you know.", "Boop received.", "Hands where I can see them."]
    private static let missLines = ["So close.", "I have short arms.", "The mouth. It's the big hole."]
    private static let spitLines = ["Fine. Back it goes.", "I wasn't done with that.", "Ptooey."]

    // MARK: Feeding

    func toss(_ snack: StageSnack, from: CGPoint, layout: StageLayout, sounds: SoundBox, landed: @escaping @MainActor () -> Void) {
        guard !airborne.contains(snack.id) else { return }
        if Motion.reduced {
            landed()
            say(Self.biteLines.randomElement())
            return
        }
        airborne.insert(snack.id)
        let target = layout.toStage(RaccoonArt.mouthPoint(RaccoonPose(rise: 0.95)))
        let distance = hypot(from.x - target.x, from.y - target.y)
        let duration = Double(clamp(distance / 620, 0.18, 0.62))
        flights.append(Flight(symbol: snack.symbol, from: from, to: target, start: Date.timeIntervalSinceReferenceDate, duration: duration, size: 58))
        after(duration) { [weak self] in
            landed()
            guard let self else { return }
            self.airborne.remove(snack.id)
            self.rig.chomp()
            self.spray(at: target)
            sounds.play(.pick)
            self.say(Self.biteLines.randomElement())
        }
    }

    func spitOut(sounds: SoundBox) {
        rig.burp()
        sounds.play(.spit)
        say(Self.spitLines.randomElement())
    }

    func boop(sounds: SoundBox) {
        rig.boop()
        sounds.play(.boop)
        say(Self.boopLines.randomElement())
    }

    func missed() {
        say(Self.missLines.randomElement())
    }

    func say(_ line: String?) {
        quipToken += 1
        let token = quipToken
        quip = line
        after(2.4) { [weak self] in
            guard let self, self.quipToken == token else { return }
            self.quip = nil
        }
    }

    private func spray(at point: CGPoint) {
        let now = Date.timeIntervalSinceReferenceDate
        let colors = [TPTheme.acid, TPTheme.bone, TPTheme.soot, TPTheme.mustard]
        for _ in 0..<14 {
            crumbs.append(Crumb(
                origin: point,
                velocity: CGVector(dx: .random(in: -210...210), dy: .random(in: -330 ... -80)),
                born: now, color: colors.randomElement() ?? TPTheme.bone, size: .random(in: 3...8)
            ))
        }
    }

    // MARK: Frame

    func frame(_ date: Date, layout: StageLayout, mood: PandaMood, dragPoint: CGPoint?) -> RaccoonPose {
        let now = date.timeIntervalSinceReferenceDate
        frameCount += 1
        flights.removeAll { now > $0.start + $0.duration }
        crumbs.removeAll { now > $0.born + 0.9 }

        rig.mood = mood
        let mouth = layout.toStage(RaccoonArt.mouthPoint(rig.pose))
        if let dragPoint {
            rig.focus = layout.toBox(dragPoint)
            let distance = hypot(dragPoint.x - mouth.x, dragPoint.y - mouth.y)
            rig.anticipation = clamp(1 - (distance - 70) / 190, 0, 1)
        } else if let next = flights.first {
            rig.focus = layout.toBox(next.position(now))
            rig.anticipation = clamp(next.progress(now) * 1.6, 0, 1)
        } else {
            rig.focus = nil
            rig.anticipation = 0
        }
        return rig.step(date, cursor: anchor.cursor().map(layout.toBox))
    }

    /// Close enough to count as fed.
    func isOverMouth(_ point: CGPoint, layout: StageLayout) -> Bool {
        let mouth = layout.toStage(RaccoonArt.mouthPoint(rig.pose))
        return hypot(point.x - mouth.x, point.y - mouth.y) < 120
    }
}

/// Drawing shared by the stage and the feast.
enum StagePaint {
    static func flight(_ base: GraphicsContext, _ flight: StageModel.Flight, now: TimeInterval) {
        let t = flight.progress(now)
        guard now >= flight.start, t < 1 else { return }
        var g = base
        let p = flight.position(now)
        g.translateBy(x: p.x, y: p.y)
        g.rotate(by: .radians(Double(t) * 7.5))
        let s = 1 - 0.62 * t * t
        g.scaleBy(x: s, y: s)
        sticker(g, symbol: flight.symbol, size: flight.size)
    }

    static func sticker(_ g: GraphicsContext, symbol: String, size: CGFloat) {
        let outer = CGRect(x: -size / 2, y: -size / 2, width: size, height: size)
        g.fill(Path(roundedRect: outer, cornerRadius: size * 0.3), with: .color(TPTheme.bone))
        g.fill(Path(roundedRect: outer.insetBy(dx: 4, dy: 4), cornerRadius: size * 0.24), with: .color(TPTheme.acid))
        var icon = g.resolve(Image(systemName: symbol))
        icon.shading = .color(TPTheme.soot)
        let box = size * 0.42
        let fit = min(box / max(1, icon.size.width), box / max(1, icon.size.height))
        let w = icon.size.width * fit
        let h = icon.size.height * fit
        g.draw(icon, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }

    static func crumb(_ g: GraphicsContext, _ crumb: StageModel.Crumb, now: TimeInterval) {
        let t = CGFloat(now - crumb.born)
        guard t >= 0, t < 0.9 else { return }
        let x = crumb.origin.x + crumb.velocity.dx * t
        let y = crumb.origin.y + crumb.velocity.dy * t + 460 * t * t
        let side = crumb.size * (1 - t / 0.9 * 0.5)
        var c = g
        c.translateBy(x: x, y: y)
        c.rotate(by: .radians(Double(t * 9)))
        c.fill(Path(CGRect(x: -side / 2, y: -side / 2, width: side, height: side)), with: .color(crumb.color))
    }
}
