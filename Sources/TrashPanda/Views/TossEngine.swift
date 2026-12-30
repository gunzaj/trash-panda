import SwiftUI

/// Snacks in flight, crumbs, thuds and one-liners. The stage, Sniff Test and the feast each run one.
@MainActor
class TossEngine: ObservableObject {
    struct Flight {
        let symbol: String
        let color: Color
        let from: CGPoint
        let to: CGPoint
        let start: TimeInterval
        let duration: TimeInterval
        /// How far above both ends the arc peaks.
        let lift: CGFloat
    }

    struct Crumb {
        let origin: CGPoint
        let velocity: CGVector
        let born: TimeInterval
        let color: Color
        let size: CGFloat
    }

    nonisolated static let crumbLife = 0.9

    /// False while nothing is in the air. The frame timer only exists while this is true, so sitting idle costs nothing.
    @Published private(set) var isMoving = false
    @Published private(set) var thud: CGFloat = 0
    @Published private(set) var quip: String?

    private(set) var flights: [Flight] = []
    private(set) var crumbs: [Crumb] = []
    /// Frames drawn so far. The photo tour uses it to measure frame rate.
    var frameCount = 0

    private var movingUntil: TimeInterval = 0
    private var quipToken = 0

    /// Lobs a snack. `landed` runs when it drops behind the rim, or right away with Reduce Motion on.
    func launch(
        symbol: String, color: Color, from: CGPoint, to: CGPoint, duration: Double = 0.52, lift: CGFloat = 90,
        landed: @escaping @MainActor () -> Void
    ) {
        guard !Motion.reduced else { return landed() }
        let now = Date.timeIntervalSinceReferenceDate
        flights.append(Flight(symbol: symbol, color: color, from: from, to: to, start: now, duration: duration, lift: lift))
        keepMoving(until: now + duration)
        after(duration) { [weak self] in
            self?.land(at: to, color: color)
            landed()
        }
    }

    func land(at point: CGPoint, color: Color, strength: CGFloat = 1) {
        guard !Motion.reduced else { return }
        let now = Date.timeIntervalSinceReferenceDate
        for index in 0..<11 {
            crumbs.append(Crumb(
                origin: point, velocity: CGVector(dx: .random(in: -200...200), dy: .random(in: -330 ... -120)),
                born: now, color: index % 3 == 0 ? .white : color, size: .random(in: 4...10)
            ))
        }
        keepMoving(until: now + Self.crumbLife)
        shake(strength)
    }

    /// The whole scene drops a few points and springs back. The artwork itself never deforms.
    func shake(_ strength: CGFloat = 1) {
        guard !Motion.reduced else { return }
        thud = 5 * strength
        after(0.03) { [weak self] in
            withAnimation(.spring(response: 0.2, dampingFraction: 0.35)) { self?.thud = 0 }
        }
    }

    func say(_ line: String?) {
        quipToken += 1
        let token = quipToken
        quip = line
        after(3) { [weak self] in
            guard let self, self.quipToken == token else { return }
            self.quip = nil
        }
    }

    private func keepMoving(until end: TimeInterval) {
        movingUntil = max(movingUntil, end)
        if !isMoving { isMoving = true }
        after(end - Date.timeIntervalSinceReferenceDate + 0.05) { [weak self] in
            guard let self, Date.timeIntervalSinceReferenceDate >= self.movingUntil else { return }
            self.isMoving = false
            self.flights = []
            self.crumbs = []
        }
    }
}

/// Draws whatever is in the air. Lay it over a scene of the same size.
struct TossLayer: View {
    @ObservedObject var engine: TossEngine

    var body: some View {
        ZStack {
            if engine.isMoving {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    let now = timeline.date.timeIntervalSinceReferenceDate
                    let flights = engine.flights
                    let crumbs = engine.crumbs
                    let _ = (engine.frameCount += 1)
                    Canvas { g, _ in
                        for flight in flights { Self.draw(g, flight, now: now) }
                        for crumb in crumbs { Self.draw(g, crumb, now: now) }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    nonisolated private static func draw(_ base: GraphicsContext, _ flight: TossEngine.Flight, now: TimeInterval) {
        let t = CGFloat((now - flight.start) / flight.duration)
        guard t >= 0, t < 1 else { return }
        let u = 1 - t
        let peak = min(flight.from.y, flight.to.y) - flight.lift
        var g = base
        g.translateBy(
            x: flight.from.x + (flight.to.x - flight.from.x) * t,
            y: u * u * flight.from.y + 2 * u * t * peak + t * t * flight.to.y
        )
        g.rotate(by: .degrees(Double(t) * 400))
        // Full size until it reaches him, then it drops away behind the rim.
        var scale = t < 0.72 ? 1.12 : 1.12 - (t - 0.72) / 0.28 * 1.02
        if flight.lift == 0 { scale *= min(1, t * 5) }
        g.scaleBy(x: scale, y: scale)

        let size: CGFloat = 58
        let outer = CGRect(x: -size / 2, y: -size / 2, width: size, height: size)
        g.fill(Path(roundedRect: outer, cornerRadius: 17), with: .color(.white))
        g.fill(Path(roundedRect: outer.insetBy(dx: 4, dy: 4), cornerRadius: 13), with: .color(flight.color))
        var icon = g.resolve(Image(systemName: flight.symbol))
        icon.shading = .color(TPTheme.soot)
        let fit = min(24 / max(1, icon.size.width), 24 / max(1, icon.size.height))
        let w = icon.size.width * fit
        let h = icon.size.height * fit
        g.draw(icon, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }

    nonisolated private static func draw(_ base: GraphicsContext, _ crumb: TossEngine.Crumb, now: TimeInterval) {
        let t = CGFloat(now - crumb.born)
        let life = CGFloat(TossEngine.crumbLife)
        guard t >= 0, t < life else { return }
        var g = base
        g.opacity = Double(min(1, (life - t) * 3))
        g.translateBy(x: crumb.origin.x + crumb.velocity.dx * t, y: crumb.origin.y + crumb.velocity.dy * t + 520 * t * t)
        g.rotate(by: .degrees(Double(t) * 500))
        let side = crumb.size
        g.fill(Path(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), cornerRadius: 2.5), with: .color(crumb.color))
    }
}
