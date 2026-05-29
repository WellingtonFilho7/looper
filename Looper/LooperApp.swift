import SwiftUI

@main
struct LooperApp: App {
    @StateObject private var state = LooperState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
        }
    }
}
