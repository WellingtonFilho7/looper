import Foundation
import AVFoundation

/// Builds a one-loop-long click track. Because the click buffer is exactly the
/// same length as the track buffers, looping it keeps the metronome locked to
/// the same bar grid as every recorded loop.
enum Metronome {

    /// Generate a buffer containing a short decaying blip on each beat,
    /// accenting the first beat of every bar.
    static func makeClickBuffer(format: AVAudioFormat, transport: Transport) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(transport.loopLengthFrames)
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channels = buffer.floatChannelData else { return nil }

        buffer.frameLength = frameCount
        buffer.clear()

        let sampleRate = Float(format.sampleRate)
        let framesPerBeat = transport.framesPerBeat
        let clickFrames = Int(0.045 * sampleRate)          // 45 ms blip
        let channelCount = Int(format.channelCount)

        for beat in 0..<transport.totalBeats {
            let start = Int((Double(beat) * framesPerBeat).rounded())
            let isAccent = (beat % transport.beatsPerBar) == 0
            let frequency: Float = isAccent ? 1_500 : 1_000
            let amplitude: Float = isAccent ? 0.9 : 0.55

            for n in 0..<clickFrames {
                let idx = start + n
                if idx >= Int(frameCount) { break }
                let t = Float(n) / sampleRate
                let envelope = expf(-t * 55.0)             // fast decay
                let sample = amplitude * envelope * sinf(2.0 * .pi * frequency * t)
                for ch in 0..<channelCount {
                    channels[ch][idx] = sample
                }
            }
        }
        return buffer
    }
}
