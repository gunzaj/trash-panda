import AppKit
import SwiftUI

/// A damped spring. Gives every muscle weight without scripting keyframes.
struct Spring {
    var value: CGFloat
    var target: CGFloat
    var velocity: CGFloat = 0
    var stiffness: CGFloat = 190
    var damping: CGFloat = 17

    init(_ value: CGFloat, stiffness: CGFloat = 190, damping: CGFloat = 17) {
        self.value = value
        self.target = value
        self.stiffness = stiffness
        self.damping = damping
    }

    mutating func step(_ dt: CGFloat) {
        velocity += ((target - value) * stiffness - velocity * damping) * dt
        value += velocity * dt
    }
}

/// The raccoon's nervous system. Turns a mood, a cursor and a few events into a pose, once per frame.
@MainActor
final class RaccoonRig {
    var mood: PandaMood = .ready
    /// Something more interesting than the cursor, in art-box coordinates.
    var focus: CGPoint?
    /// 0...1, how close food is to his mouth.
    var anticipation: CGFloat = 0

    private(set) var pose = RaccoonPose()

    private var rise = Spring(0)
    private var lookX = Spring(0, stiffness: 120, damping: 18)
    private var lookY = Spring(0, stiffness: 120, damping: 18)
    private var angry = Spring(0.6)
    private var mouth = Spring(0, stiffness: 420, damping: 26)
    private var earLeft = Spring(0, stiffness: 260, damping: 11)
    private var earRight = Spring(0, stiffness: 260, damping: 11)
    private var squash = Spring(0, stiffness: 320, damping: 13)
    private var puff = Spring(0)
    private var tilt = Spring(0, stiffness: 120, damping: 12)
    private var pupil = Spring(1)
    private var happy = Spring(0)
    private var droop = Spring(0)

    private var lastTime: TimeInterval?
    private var nextBlink: TimeInterval = 0
    private var blinkEnds: TimeInterval = 0
    private var nextTwitch: TimeInterval = 0
    private var chewEnds: TimeInterval = 0
    private var gladUntil: TimeInterval = 0
    private var burpUntil: TimeInterval = 0
    private var lastCursor: CGPoint?
    private var cursorMovedAt: TimeInterval = 0

    // MARK: Events

    /// Food landed.
    func chomp() {
        let now = Date.timeIntervalSinceReferenceDate
        chewEnds = now + 0.9
        squash.velocity += 13
        mouth.value = max(mouth.value, 0.9)
        earLeft.velocity -= 5
        earRight.velocity -= 5
    }

    /// Someone poked the nose.
    func boop() {
        gladUntil = Date.timeIntervalSinceReferenceDate + 1.3
        squash.velocity += 17
        earLeft.velocity += 9
        earRight.velocity -= 9
        tilt.velocity += 1.6
    }

    func burp() {
        burpUntil = Date.timeIntervalSinceReferenceDate + 0.55
        squash.velocity -= 12
    }

    // MARK: Frame

    /// - Parameter cursor: pointer position in art-box coordinates, if known.
    @discardableResult
    func step(_ date: Date, cursor: CGPoint?) -> RaccoonPose {
        let now = date.timeIntervalSinceReferenceDate
        let isFirstFrame = lastTime == nil
        // Clamp so a paused window doesn't explode the springs when it wakes.
        let dt = CGFloat(min(1.0 / 30.0, max(0, now - (lastTime ?? now))))
        lastTime = now
        let still = Motion.reduced

        setMoodTargets(now: now, still: still)
        setGaze(now: now, cursor: cursor, still: still)

        if now < gladUntil {
            happy.target = 1
            angry.target = 0
            rise.target = max(rise.target, 0.75)
        }
        if anticipation > 0.01 {
            mouth.target = min(1, anticipation * 1.1)
            rise.target = max(rise.target, 0.7 + anticipation * 0.3)
            pupil.target = 1.25
            angry.target = 0
            droop.target = 0
        }
        if now < chewEnds && anticipation < 0.2 {
            puff.target = 1
            happy.target = 0.75
            rise.target = max(rise.target, 0.75)
            mouth.target = still ? 0 : 0.16 * abs(CGFloat(sin(now * 17)))
        }
        if now < burpUntil {
            mouth.target = 0.6
            happy.target = 0.5
        }

        if still || isFirstFrame {
            settle()
        } else {
            twitchAndBlink(now: now)
            // Two half-steps keep the stiff springs stable at 60 fps.
            for _ in 0..<2 { advance(dt / 2) }
        }

        let blinking = !still && now < blinkEnds
        pose = RaccoonPose(
            rise: clamp(rise.value, -0.1, 1.15),
            lookX: clamp(lookX.value, -1, 1),
            lookY: clamp(lookY.value, -1, 1),
            lid: blinking ? 1 : clamp(droop.value, 0, 0.8),
            angry: clamp(angry.value, -1, 1.1),
            mouth: clamp(mouth.value, 0, 1.1),
            earLeft: earLeft.value + droop.value * 0.5,
            earRight: earRight.value + droop.value * 0.5,
            squash: clamp(squash.value, -1, 1),
            puff: clamp(puff.value, 0, 1.2),
            tilt: tilt.value,
            pupil: clamp(pupil.value, 0.6, 1.4),
            happy: clamp(happy.value, 0, 1)
        )
        return pose
    }

    private func setMoodTargets(now: TimeInterval, still: Bool) {
        mouth.target = 0
        puff.target = 0
        happy.target = 0
        droop.target = 0
        pupil.target = 1
        tilt.target = 0
        let sway = still ? 0 : CGFloat(sin(now * 1.7))
        switch mood {
        case .ready:
            rise.target = 0.28
            angry.target = 0.7
        case .sniffing:
            rise.target = 0.66 + (still ? 0 : 0.07 * CGFloat(sin(now * 9)))
            angry.target = 0
            tilt.target = 0.10 * sway
        case .jackpot:
            rise.target = 0.62 + 0.025 * sway
            angry.target = 0.2
            pupil.target = 1.12
        case .hungry:
            rise.target = 0.42 + 0.02 * sway
            angry.target = -0.35
            droop.target = 0.42
        case .nom:
            rise.target = 0.86 + 0.02 * sway
            angry.target = 0
            happy.target = 0.85
        case .cancelled:
            rise.target = 0.1
            angry.target = 0.9
        }
    }

    private func setGaze(now: TimeInterval, cursor: CGPoint?, still: Bool) {
        if let cursor {
            if let last = lastCursor, hypot(last.x - cursor.x, last.y - cursor.y) > 1.5 { cursorMovedAt = now }
            lastCursor = cursor
        }
        let watching = focus ?? (now - cursorMovedAt < 5 ? cursor : nil)
        if still {
            lookX.target = 0
            lookY.target = 0
        } else if let point = watching {
            lookX.target = clamp((point.x - 120) / 230, -1, 1)
            lookY.target = clamp((point.y - 120) / 200, -1, 1)
        } else {
            // Nobody's moving, so he looks around on his own.
            lookX.target = 0.75 * CGFloat(sin(now * 0.53) * cos(now * 0.31))
            lookY.target = 0.35 * CGFloat(sin(now * 0.41))
        }
    }

    private func twitchAndBlink(now: TimeInterval) {
        if now > nextBlink {
            if nextBlink > 0 { blinkEnds = now + 0.11 }
            nextBlink = now + Double.random(in: 1.8...5.2)
        }
        if now > nextTwitch {
            if Bool.random() { earLeft.velocity += 5 } else { earRight.velocity += 5 }
            nextTwitch = now + Double.random(in: 2.5...7)
        }
    }

    private func advance(_ dt: CGFloat) {
        rise.step(dt); lookX.step(dt); lookY.step(dt); angry.step(dt); mouth.step(dt)
        earLeft.step(dt); earRight.step(dt); squash.step(dt); puff.step(dt); tilt.step(dt)
        pupil.step(dt); happy.step(dt); droop.step(dt)
    }

    private func settle() {
        rise.value = rise.target; lookX.value = lookX.target; lookY.value = lookY.target
        angry.value = angry.target; mouth.value = mouth.target; earLeft.value = 0; earRight.value = 0
        squash.value = 0; puff.value = puff.target; tilt.value = 0; pupil.value = pupil.target
        happy.value = happy.target; droop.value = droop.target
    }
}

func clamp(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
    min(high, max(low, value))
}

// MARK: - Cursor tracking

/// Remembers where a SwiftUI view sits on screen, so he can follow the pointer even outside the window.
@MainActor
final class ScreenAnchor {
    weak var view: NSView?

    /// Pointer position in the anchored view's top-left coordinates.
    func cursor() -> CGPoint? {
        guard let view, let window = view.window else { return nil }
        let inWindow = window.convertPoint(fromScreen: NSEvent.mouseLocation)
        let local = view.convert(inWindow, from: nil)
        return CGPoint(x: local.x, y: view.isFlipped ? local.y : view.bounds.height - local.y)
    }
}

struct ScreenAnchorView: NSViewRepresentable {
    let anchor: ScreenAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        anchor.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        anchor.view = nsView
    }
}

/// Pauses animation while the app is in the background, so an idle raccoon costs no battery.
@MainActor
final class AppActivity: NSObject, ObservableObject {
    static let shared = AppActivity()
    @Published private(set) var isActive = true

    private override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(wake), name: NSApplication.didBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(rest), name: NSApplication.didResignActiveNotification, object: nil)
    }

    @objc private func wake() { isActive = true }
    @objc private func rest() { isActive = false }
}
