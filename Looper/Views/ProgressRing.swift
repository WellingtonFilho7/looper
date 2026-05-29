import SwiftUI

/// The "color ring" around a loop tile: a colored ring whose filled arc shows
/// the loop's progress through the current bar/loop.
struct ProgressRing: View {
    var progress: Double          // 0...1
    var color: Color
    var isActive: Bool            // dim the ring when the track is empty
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.18), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(
                    color.opacity(isActive ? 1 : 0.35),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
    }
}

#Preview {
    ProgressRing(progress: 0.4, color: .orange, isActive: true)
        .frame(width: 120, height: 120)
        .padding()
        .background(.black)
}
