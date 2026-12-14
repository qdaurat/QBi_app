import SwiftUI

/// A thumbstick: -1...1 each way, up and right positive, back to the centre
/// when let go.
struct Joystick: View {
    @Binding var value: CGPoint
    var label: String
    /// A stick that only turns has no use for up and down.
    var horizontalOnly = false
    var diameter: CGFloat = 132

    private var knob: CGFloat { diameter * 0.42 }
    private var travel: CGFloat { (diameter - knob) / 2 }

    var body: some View {
        ZStack {
            Circle().fill(.ultraThinMaterial)
            Circle().strokeBorder(.primary.opacity(0.15))
            arrows.foregroundStyle(.secondary)
            Circle()
                .fill(Color.accentColor.gradient)
                .shadow(radius: 4, y: 2)
                .frame(width: knob, height: knob)
                .offset(x: value.x * travel, y: -value.y * travel)
                .animation(.snappy(duration: 0.12), value: value)
        }
        .frame(width: diameter, height: diameter)
        .contentShape(.circle)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value = position(for: $0.location) }
                .onEnded { _ in value = .zero })
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var arrows: some View {
        ZStack {
            Image(systemName: horizontalOnly ? "arrow.counterclockwise" : "chevron.left")
                .offset(x: -diameter * 0.39)
            Image(systemName: horizontalOnly ? "arrow.clockwise" : "chevron.right")
                .offset(x: diameter * 0.39)
            if !horizontalOnly {
                Image(systemName: "chevron.up").offset(y: -diameter * 0.39)
                Image(systemName: "chevron.down").offset(y: diameter * 0.39)
            }
        }
        .font(.caption.weight(.bold))
    }

    private func position(for point: CGPoint) -> CGPoint {
        Self.stick(offset: CGSize(width: point.x - diameter / 2, height: point.y - diameter / 2),
                   travel: travel, horizontalOnly: horizontalOnly)
    }

    /// Screen offset from the centre -> stick value, held inside the circle.
    static func stick(offset: CGSize, travel: CGFloat, horizontalOnly: Bool) -> CGPoint {
        var x = offset.width / travel
        var y = horizontalOnly ? 0 : -offset.height / travel
        let length = hypot(x, y)
        if length > 1 { x /= length; y /= length }
        // A resting thumb is not a command.
        if length < 0.08 { return .zero }
        return CGPoint(x: x, y: y)
    }
}
