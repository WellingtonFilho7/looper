import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var state: LooperState

    private let columns = [GridItem(.adaptive(minimum: 170), spacing: 16)]

    var body: some View {
        VStack(spacing: 16) {
            TransportBarView(transport: state.transport)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(state.tracks) { track in
                        TrackTileView(track: track, transport: state.transport)
                    }
                }
                .padding(.bottom, 24)
            }

            if !state.isRunning {
                Text("Defina o BPM e os compassos, depois toque em Iniciar.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .alert("Áudio", isPresented: Binding(
            get: { state.errorMessage != nil },
            set: { if !$0 { state.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(LooperState())
}
