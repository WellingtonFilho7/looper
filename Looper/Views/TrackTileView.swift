import SwiftUI

/// One big, stage-friendly loop tile: progress ring + record/overdub button,
/// plus mute / undo / clear and a volume slider.
struct TrackTileView: View {
    @EnvironmentObject private var state: LooperState
    @ObservedObject var track: LoopTrack
    @ObservedObject var transport: Transport

    private var ringProgress: Double {
        track.hasContent || track.state == .recording ? transport.playhead : 0
    }

    private var centerLabel: String {
        switch track.state {
        case .recording: return "REC"
        case .playing:   return "DUB"     // tap again to overdub
        case .empty:     return "REC"
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                ProgressRing(
                    progress: ringProgress,
                    color: track.color,
                    isActive: track.hasContent || track.state == .recording
                )

                Button {
                    state.toggleRecord(track)
                } label: {
                    Circle()
                        .fill(centerColor)
                        .overlay(
                            Text(centerLabel)
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                        )
                        .padding(18)
                }
                .buttonStyle(.plain)
            }
            .frame(height: 130)

            Text("Pista \(track.index + 1)")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 14) {
                iconButton(track.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           tint: track.isMuted ? .red : .secondary) {
                    state.toggleMute(track)
                }
                iconButton("arrow.uturn.backward", tint: track.canUndo ? .primary : Color.secondary.opacity(0.3)) {
                    state.undo(track)
                }
                .disabled(!track.canUndo)

                iconButton("trash", tint: track.hasContent ? .primary : Color.secondary.opacity(0.3)) {
                    state.clear(track)
                }
                .disabled(!track.hasContent && track.state != .recording)
            }

            Slider(value: $track.volume, in: 0...1)
                .tint(track.color)
                .disabled(!track.hasContent)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(track.state == .recording ? Color.red : .clear, lineWidth: 2)
        )
    }

    private var centerColor: Color {
        switch track.state {
        case .recording: return .red
        case .playing:   return track.color
        case .empty:     return track.color.opacity(0.55)
        }
    }

    private func iconButton(_ systemName: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
    }
}
