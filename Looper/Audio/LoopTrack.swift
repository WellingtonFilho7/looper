import Foundation
import AVFoundation
import SwiftUI

/// A single loop "color ring": one fixed-length audio buffer that an
/// `AVAudioPlayerNode` keeps looping. Recording/overdubbing mutates the buffer
/// in place, which the looping player reflects on its next cycle — giving
/// seamless overdubs without re-scheduling.
final class LoopTrack: ObservableObject, Identifiable {

    enum State: Equatable {
        case empty       // nothing recorded yet
        case recording   // currently capturing into this track
        case playing     // has content and is looping
    }

    let id = UUID()
    let index: Int
    let color: Color

    @Published var state: State = .empty
    @Published var hasContent: Bool = false

    @Published var isMuted: Bool = false { didSet { applyVolume() } }
    @Published var volume: Float = 0.85 { didSet { applyVolume() } }

    /// The buffer the player reads on every loop. Mutated in place while recording.
    var loopBuffer: AVAudioPCMBuffer?

    /// Snapshots taken before each record pass, so the latest layer can be undone.
    var undoStack: [AVAudioPCMBuffer] = []

    let player = AVAudioPlayerNode()

    init(index: Int, color: Color) {
        self.index = index
        self.color = color
    }

    var canUndo: Bool { !undoStack.isEmpty }

    func applyVolume() {
        player.volume = isMuted ? 0 : volume
    }
}
