import Foundation
import AVFoundation

/// Owns the `AVAudioEngine` graph and the sample-accurate master clock that all
/// loops share.
///
/// Graph:  inputNode ──(tap, recording only)
///         trackPlayers ─┐
///         metronome ────┼──► mainMixerNode ──► outputNode
///
/// Sync model: every track buffer and the metronome buffer have the exact same
/// length (`transport.loopLengthFrames`). All players are started together and
/// loop forever. Recording places captured audio at the correct loop *phase*
/// (with latency compensation), so overdubs land where they were actually
/// played relative to what the performer heard.
final class LooperEngine {

    let engine = AVAudioEngine()
    let metronomePlayer = AVAudioPlayerNode()

    private(set) var processingFormat: AVAudioFormat!
    private var converter: AVAudioConverter?

    private weak var transport: Transport?
    private var tracks: [LoopTrack] = []

    private var metronomeBuffer: AVAudioPCMBuffer?

    // Master clock: the input-timeline sample at which loop phase 0 begins.
    private var anchorSampleTime: Int64 = 0
    private var hasAnchor = false

    // Recording state (read on the audio thread).
    private var recordingTrack: LoopTrack?
    private var isRecording = false

    /// Frames subtracted from a captured sample's position to compensate for the
    /// round-trip latency (input + output + buffering). Tunable for tight overdubs.
    var latencyCompensationFrames: Int = 0

    private(set) var isRunning = false

    // MARK: - Setup & start

    /// Configure the session, build the graph and start everything looping.
    /// Must be called after record permission has been granted.
    func start(transport: Transport, tracks: [LoopTrack]) throws {
        guard !isRunning else { return }
        self.transport = transport
        self.tracks = tracks

        try configureSession()

        let session = AVAudioSession.sharedInstance()
        let sampleRate = session.sampleRate
        transport.sampleRate = sampleRate
        processingFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)

        // A sensible default round-trip compensation; can be tuned live.
        latencyCompensationFrames =
            Int((session.inputLatency + session.outputLatency + session.ioBufferDuration) * sampleRate)

        attachAndConnectNodes()
        installRecordingTap()
        prepareBuffers()

        engine.prepare()
        try engine.start()
        startLooping()
        isRunning = true
    }

    private func configureSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord,
                                mode: .measurement,
                                options: [.defaultToSpeaker, .allowBluetoothA2DP, .allowBluetooth])
        try session.setPreferredIOBufferDuration(0.005)   // ~5 ms for low latency
        try session.setActive(true)
    }

    private func attachAndConnectNodes() {
        engine.attach(metronomePlayer)
        engine.connect(metronomePlayer, to: engine.mainMixerNode, format: processingFormat)

        for track in tracks {
            engine.attach(track.player)
            engine.connect(track.player, to: engine.mainMixerNode, format: processingFormat)
            track.applyVolume()
        }
    }

    private func installRecordingTap() {
        let inputFormat = engine.inputNode.inputFormat(forBus: 0)
        converter = AVAudioConverter(from: inputFormat, to: processingFormat)
        engine.inputNode.installTap(onBus: 0, bufferSize: 1_024, format: inputFormat) { [weak self] buffer, when in
            self?.handleInput(buffer, when: when)
        }
    }

    private func prepareBuffers() {
        guard let transport, let format = processingFormat else { return }
        let frames = AVAudioFrameCount(transport.loopLengthFrames)

        for track in tracks {
            if let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) {
                buffer.frameLength = frames
                buffer.clear()
                track.loopBuffer = buffer
            }
        }
        metronomeBuffer = Metronome.makeClickBuffer(format: format, transport: transport)
    }

    private func startLooping() {
        if let metronomeBuffer {
            metronomePlayer.scheduleBuffer(metronomeBuffer, at: nil, options: [.loops], completionHandler: nil)
            metronomePlayer.volume = (transport?.isMetronomeOn ?? true) ? 0.8 : 0
            metronomePlayer.play()
        }
        for track in tracks {
            if let buffer = track.loopBuffer {
                track.player.scheduleBuffer(buffer, at: nil, options: [.loops], completionHandler: nil)
                track.player.play()
            }
        }
        // The first captured input buffer defines loop phase 0 (see handleInput).
        hasAnchor = false
    }

    // MARK: - Live controls

    func setMetronome(on: Bool) {
        metronomePlayer.volume = on ? 0.8 : 0
    }

    /// Arm a track for recording/overdub. Snapshots the current buffer for undo.
    func startRecording(on track: LoopTrack) {
        if let buffer = track.loopBuffer, let snapshot = buffer.deepCopy() {
            track.undoStack.append(snapshot)
        }
        recordingTrack = track
        isRecording = true
    }

    func stopRecording() {
        isRecording = false
        recordingTrack = nil
    }

    /// Restore the buffer to before the most recent record pass.
    func undo(on track: LoopTrack) {
        guard let snapshot = track.undoStack.popLast(), let buffer = track.loopBuffer else { return }
        buffer.copyContents(from: snapshot)
    }

    /// Zero a track's buffer and drop its history.
    func clear(track: LoopTrack) {
        track.loopBuffer?.clear()
        track.undoStack.removeAll()
    }

    // MARK: - Clock

    /// Current playhead position inside the loop, normalized 0...1.
    func loopProgress() -> Double {
        guard hasAnchor,
              let transport,
              let now = engine.inputNode.lastRenderTime, now.isSampleTimeValid else { return 0 }
        let length = Int64(transport.loopLengthFrames)
        guard length > 0 else { return 0 }
        let elapsed = now.sampleTime - anchorSampleTime
        let pos = ((elapsed % length) + length) % length
        return Double(pos) / Double(length)
    }

    // MARK: - Recording (audio thread)

    private func handleInput(_ input: AVAudioPCMBuffer, when: AVAudioTime) {
        // Anchor the master clock to the first input buffer we ever see.
        if !hasAnchor, when.isSampleTimeValid {
            anchorSampleTime = when.sampleTime
            hasAnchor = true
        }

        guard isRecording,
              let track = recordingTrack,
              let dest = track.loopBuffer,
              let converter,
              let transport else { return }

        let length = transport.loopLengthFrames
        guard length > 0 else { return }

        // Convert the hardware input into our stereo float processing format.
        let ratio = processingFormat.sampleRate / input.format.sampleRate
        let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio + 16)
        guard let converted = AVAudioPCMBuffer(pcmFormat: processingFormat, frameCapacity: capacity) else { return }

        var consumed = false
        var error: NSError?
        converter.convert(to: converted, error: &error) { _, status in
            if consumed { status.pointee = .noDataNow; return nil }
            consumed = true
            status.pointee = .haveData
            return input
        }
        if error != nil { return }

        let frameCount = Int(converted.frameLength)
        guard frameCount > 0,
              let src = converted.floatChannelData,
              let dst = dest.floatChannelData else { return }

        // Where in the loop does the first captured frame belong?
        let captureSample = when.isSampleTimeValid ? when.sampleTime : anchorSampleTime
        let raw = captureSample - anchorSampleTime - Int64(latencyCompensationFrames)
        let len64 = Int64(length)
        let offset = Int(((raw % len64) + len64) % len64)

        let dstChannels = Int(processingFormat.channelCount)
        let srcChannels = Int(converted.format.channelCount)

        // Add into the looping buffer (overdub) wrapping around the loop boundary.
        for i in 0..<frameCount {
            let wrapped = (offset + i) % length
            for ch in 0..<dstChannels {
                dst[ch][wrapped] += src[min(ch, srcChannels - 1)][i]
            }
        }
    }
}
