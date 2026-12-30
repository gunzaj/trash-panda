import AppKit
import SwiftUI

/// Every sound is a few lines of arithmetic, made once at launch, plus a trackpad tap. One switch turns them all off.
@MainActor
final class SoundBox: ObservableObject {
    enum Cue: CaseIterable {
        case pick, crunch, spit, poke, burp, tick
    }

    private static let mutedKey = "soundsMuted"
    private let sounds: [Cue: NSSound]

    @Published var isMuted: Bool {
        didSet { UserDefaults.standard.set(isMuted, forKey: Self.mutedKey) }
    }

    init() {
        isMuted = UserDefaults.standard.bool(forKey: Self.mutedKey)
        var made: [Cue: NSSound] = [:]
        for cue in Cue.allCases { made[cue] = NSSound(data: Synth.wav(Synth.samples(cue))) }
        sounds = made
    }

    func play(_ cue: Cue) {
        guard !isMuted else { return }
        // Copy it so quick bites overlap instead of cutting each other off.
        (sounds[cue]?.copy() as? NSSound)?.play()
        if cue != .tick {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }
}

private enum Synth {
    static let rate = 44_100.0

    static func samples(_ cue: SoundBox.Cue) -> [Double] {
        switch cue {
        case .pick: return tone(from: 320, to: 520, seconds: 0.09, volume: 0.13) { 4 * abs($0 - 0.5) - 1 }
        case .spit: return tone(from: 420, to: 180, seconds: 0.14, volume: 0.13) { 4 * abs($0 - 0.5) - 1 }
        case .poke: return tone(from: 140, to: 90, seconds: 0.16, volume: 0.13) { 2 * $0 - 1 }
        case .burp: return tone(from: 120, to: 62, seconds: 0.6, volume: 0.13) { 2 * $0 - 1 }
        case .tick: return tone(from: 900, to: 880, seconds: 0.03, volume: 0.02) { $0 < 0.5 ? 1 : -1 }
        case .crunch: return crunch()
        }
    }

    /// One note that slides in pitch and dies away. `wave` maps 0..<1 of a cycle to -1...1.
    private static func tone(from: Double, to: Double, seconds: Double, volume: Double, wave: (Double) -> Double) -> [Double] {
        let count = Int(seconds * rate)
        var phase = 0.0
        return (0..<count).map { index in
            let t = Double(index) / Double(count)
            phase += from * pow(to / from, t) / rate
            return wave(phase - phase.rounded(.down)) * volume * pow(0.001 / volume, t)
        }
    }

    /// Three short bursts of filtered noise, 70 ms apart.
    private static func crunch() -> [Double] {
        let burst = 2_200
        let gap = Int(0.07 * rate)
        var out = [Double](repeating: 0, count: gap * 2 + burst)
        for (part, frequency) in [1_150.0, 2_050.0, 1_500.0].enumerated() {
            let w = 2 * Double.pi * frequency / rate
            let alpha = sin(w) / 2
            let a0 = 1 + alpha
            var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
            for i in 0..<burst {
                let x = Double.random(in: -1...1) * pow(1 - Double(i) / Double(burst), 3)
                let y = (alpha * (x - x2) + 2 * cos(w) * y1 - (1 - alpha) * y2) / a0
                x2 = x1; x1 = x; y2 = y1; y1 = y
                out[part * gap + i] += y * 0.5
            }
        }
        return out
    }

    /// 16-bit mono WAV.
    static func wav(_ samples: [Double]) -> Data {
        var data = Data()
        func text(_ s: String) { data.append(contentsOf: Array(s.utf8)) }
        func number<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let size = UInt32(samples.count * 2)
        text("RIFF"); number(size + 36); text("WAVEfmt "); number(UInt32(16)); number(UInt16(1)); number(UInt16(1))
        number(UInt32(rate)); number(UInt32(rate * 2)); number(UInt16(2)); number(UInt16(16))
        text("data"); number(size)
        for sample in samples { number(Int16(max(-1, min(1, sample)) * 32_000)) }
        return data
    }
}
