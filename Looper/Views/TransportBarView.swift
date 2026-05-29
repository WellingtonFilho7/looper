import SwiftUI

/// Top bar: start the engine, set BPM / bars (only before starting), tap tempo,
/// toggle the metronome and show a beat indicator.
struct TransportBarView: View {
    @EnvironmentObject private var state: LooperState
    @ObservedObject var transport: Transport

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                if !state.isRunning {
                    Button(action: state.start) {
                        Label("Iniciar", systemImage: "power")
                            .font(.headline.bold())
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(.green))
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(.plain)
                } else {
                    beatIndicator
                }

                Spacer()

                metronomeButton
            }

            HStack(spacing: 18) {
                stepperBlock(title: "BPM", value: "\(Int(transport.bpm))",
                             onMinus: { transport.bpm = transport.clampedBPM(transport.bpm - 1) },
                             onPlus:  { transport.bpm = transport.clampedBPM(transport.bpm + 1) })

                stepperBlock(title: "Compassos", value: "\(transport.bars)",
                             onMinus: { transport.bars = max(1, transport.bars - 1) },
                             onPlus:  { transport.bars = min(16, transport.bars + 1) })

                Button {
                    state.tapTempo()
                } label: {
                    Text("TAP")
                        .font(.headline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .disabled(!state.canEditTempo)
                .opacity(state.canEditTempo ? 1 : 0.4)
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.04)))
    }

    private var metronomeButton: some View {
        Button {
            state.setMetronome(on: !transport.isMetronomeOn)
        } label: {
            Image(systemName: "metronome.fill")
                .font(.title2)
                .foregroundStyle(transport.isMetronomeOn ? .green : .secondary)
                .padding(12)
                .background(Circle().fill(Color.white.opacity(0.08)))
        }
        .buttonStyle(.plain)
    }

    private var beatIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<transport.beatsPerBar, id: \.self) { beat in
                Circle()
                    .fill(beat == transport.currentBeat ? Color.green : Color.white.opacity(0.2))
                    .frame(width: 14, height: 14)
            }
        }
    }

    private func stepperBlock(title: String, value: String,
                              onMinus: @escaping () -> Void, onPlus: @escaping () -> Void) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button(action: onMinus) { Image(systemName: "minus.circle.fill") }
                    .buttonStyle(.plain)
                Text(value).font(.title3.bold().monospacedDigit()).frame(minWidth: 44)
                Button(action: onPlus) { Image(systemName: "plus.circle.fill") }
                    .buttonStyle(.plain)
            }
            .font(.title3)
        }
        .disabled(!state.canEditTempo)
        .opacity(state.canEditTempo ? 1 : 0.4)
    }
}
