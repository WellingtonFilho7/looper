import Foundation
import Combine

/// Holds tempo / loop-length information and the current playhead position.
///
/// The loop length is *fixed* by `bpm × beatsPerBar × bars` and is decided
/// before the engine starts. Every track buffer and the metronome buffer share
/// this exact length, which is what keeps all loops perfectly in sync.
final class Transport: ObservableObject {

    // MARK: User-editable tempo settings (only while the engine is stopped)

    @Published var bpm: Double = 100
    @Published var beatsPerBar: Int = 4
    @Published var bars: Int = 4

    // MARK: Live state

    /// Whether the metronome click is audible.
    @Published var isMetronomeOn: Bool = true

    /// Playhead inside the loop, normalized 0...1. Updated on the main thread
    /// at ~30 fps so the progress rings can animate.
    @Published var playhead: Double = 0

    /// Current beat index (0-based) inside the bar, for the beat indicator.
    @Published var currentBeat: Int = 0

    /// Sample rate of the processing format. Set by the engine on start.
    var sampleRate: Double = 48_000

    // MARK: Derived values

    var framesPerBeat: Double { sampleRate * 60.0 / bpm }

    var totalBeats: Int { max(1, beatsPerBar * bars) }

    var loopLengthFrames: Int { Int((framesPerBeat * Double(totalBeats)).rounded()) }

    /// Length of the whole loop in seconds (handy for the UI).
    var loopSeconds: Double { Double(loopLengthFrames) / sampleRate }

    func clampedBPM(_ value: Double) -> Double { min(300, max(40, value)) }
}
