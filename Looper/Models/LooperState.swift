import Foundation
import AVFoundation
import SwiftUI
import Combine

/// The single source of truth the UI talks to. Owns the transport, the tracks
/// and the audio engine, and exposes high-level actions (start, record, undo…).
@MainActor
final class LooperState: ObservableObject {

    let transport = Transport()
    @Published private(set) var tracks: [LoopTrack]

    @Published var isRunning = false
    @Published var errorMessage: String?

    private let engine = LooperEngine()
    private var playheadTimer: Timer?
    private var tapHistory: [Date] = []

    /// A handful of fixed tracks, created up front so the engine graph is stable.
    static let palette: [Color] = [
        .orange, .pink, .purple, .blue, .teal, .green
    ]

    init(trackCount: Int = 6) {
        tracks = (0..<trackCount).map { LoopTrack(index: $0, color: Self.palette[$0 % Self.palette.count]) }
    }

    var canEditTempo: Bool { !isRunning }

    // MARK: - Lifecycle

    /// Request microphone permission and start the audio engine.
    func start() {
        guard !isRunning else { return }
        requestMicPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.errorMessage = "Permissão de microfone negada. Habilite em Ajustes para gravar."
                return
            }
            do {
                try self.engine.start(transport: self.transport, tracks: self.tracks)
                self.isRunning = true
                self.startPlayheadUpdates()
            } catch {
                self.errorMessage = "Falha ao iniciar o áudio: \(error.localizedDescription)"
            }
        }
    }

    private func requestMicPermission(_ completion: @escaping (Bool) -> Void) {
        let handler: (Bool) -> Void = { granted in
            DispatchQueue.main.async { completion(granted) }
        }
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission(completionHandler: handler)
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission(handler)
        }
    }

    // MARK: - Track actions

    /// Toggle recording/overdub on a track. Only one track records at a time.
    func toggleRecord(_ track: LoopTrack) {
        guard isRunning else { return }

        if track.state == .recording {
            engine.stopRecording()
            track.state = .playing
            track.hasContent = true
            return
        }

        // Stop any other track that was recording.
        for other in tracks where other.state == .recording {
            engine.stopRecording()
            other.state = .playing
            other.hasContent = true
        }

        engine.startRecording(on: track)
        track.state = .recording
        track.objectWillChange.send()   // undo just became available
    }

    func undo(_ track: LoopTrack) {
        engine.undo(on: track)
        track.objectWillChange.send()   // "can undo" may have changed
    }

    func clear(_ track: LoopTrack) {
        if track.state == .recording { engine.stopRecording() }
        engine.clear(track: track)
        track.state = .empty
        track.hasContent = false
    }

    func toggleMute(_ track: LoopTrack) {
        track.isMuted.toggle()
    }

    // MARK: - Transport actions

    func setMetronome(on: Bool) {
        transport.isMetronomeOn = on
        engine.setMetronome(on: on)
    }

    func tapTempo() {
        guard canEditTempo else { return }
        let now = Date()
        // Reset if it's been a while since the last tap.
        if let last = tapHistory.last, now.timeIntervalSince(last) > 2.0 {
            tapHistory.removeAll()
        }
        tapHistory.append(now)
        if tapHistory.count > 4 { tapHistory.removeFirst(tapHistory.count - 4) }
        guard tapHistory.count >= 2 else { return }
        var intervals: [Double] = []
        for i in 1..<tapHistory.count {
            intervals.append(tapHistory[i].timeIntervalSince(tapHistory[i - 1]))
        }
        let avg = intervals.reduce(0, +) / Double(intervals.count)
        guard avg > 0 else { return }
        transport.bpm = transport.clampedBPM((60.0 / avg).rounded())
    }

    // MARK: - Playhead

    private func startPlayheadUpdates() {
        playheadTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updatePlayhead() }
        }
        RunLoop.main.add(timer, forMode: .common)
        playheadTimer = timer
    }

    private func updatePlayhead() {
        let progress = engine.loopProgress()
        transport.playhead = progress
        transport.currentBeat = Int(progress * Double(transport.totalBeats)) % transport.beatsPerBar
    }
}
