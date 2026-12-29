import AppKit
import SwiftUI

/// Small sounds built from the ones macOS already ships, plus a trackpad tap. One switch turns them all off.
@MainActor
final class SoundBox: ObservableObject {
    enum Cue: String {
        case pick = "Pop"
        case spit = "Tink"
        case boop = "Purr"
        case burp = "Frog"
        case rankUp = "Hero"
    }

    private static let mutedKey = "soundsMuted"

    @Published var isMuted: Bool {
        didSet { UserDefaults.standard.set(isMuted, forKey: Self.mutedKey) }
    }

    init() {
        isMuted = UserDefaults.standard.bool(forKey: Self.mutedKey)
    }

    func play(_ cue: Cue) {
        guard !isMuted else { return }
        // Copy it so quick bites overlap instead of cutting each other off.
        if let sound = NSSound(named: cue.rawValue)?.copy() as? NSSound {
            sound.volume = 0.3
            sound.play()
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}
