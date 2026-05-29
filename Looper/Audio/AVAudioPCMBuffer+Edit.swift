import Foundation
import AVFoundation

extension AVAudioPCMBuffer {

    /// A full, independent copy of this buffer (same format & length).
    func deepCopy() -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCapacity) else { return nil }
        copy.frameLength = frameLength
        if let src = floatChannelData, let dst = copy.floatChannelData {
            let bytes = Int(frameLength) * MemoryLayout<Float>.size
            for ch in 0..<Int(format.channelCount) {
                memcpy(dst[ch], src[ch], bytes)
            }
        }
        return copy
    }

    /// Overwrite this buffer's audio with another's (used for undo).
    func copyContents(from other: AVAudioPCMBuffer) {
        guard let src = other.floatChannelData, let dst = floatChannelData else { return }
        let frames = Int(min(frameLength, other.frameLength))
        let bytes = frames * MemoryLayout<Float>.size
        for ch in 0..<Int(format.channelCount) {
            memcpy(dst[ch], src[ch], bytes)
        }
    }

    /// Zero the whole buffer.
    func clear() {
        guard let data = floatChannelData else { return }
        let bytes = Int(frameCapacity) * MemoryLayout<Float>.size
        for ch in 0..<Int(format.channelCount) {
            memset(data[ch], 0, bytes)
        }
    }
}
