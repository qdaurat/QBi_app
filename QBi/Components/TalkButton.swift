import SwiftUI

/// Hold to speak through the robot.
struct TalkButton: View {
    /// Also driven from the keyboard, on the Mac.
    @Binding var held: Bool
    @Environment(RobotConnection.self) private var robot
    @State private var microphone = Microphone()
    @State private var talking = false

    var body: some View {
        Label(talking ? "Talking…" : "Hold to talk", systemImage: talking ? "waveform" : "mic.fill")
            .font(.headline)
            .symbolEffect(.variableColor.iterative, isActive: talking)
            .lineLimit(1)
            .fixedSize()
            .frame(minWidth: 140)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(talking ? AnyShapeStyle(Palette.active) : AnyShapeStyle(.regularMaterial),
                        in: .capsule)
            .foregroundStyle(talking ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .contentShape(.capsule)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in if !held { held = true } }
                .onEnded { _ in held = false })
            .onChange(of: held) { _, down in
                if down { Task { await begin() } } else { end() }
            }
            .onChange(of: robot.link) { _, link in
                // The robot forgot who was talking; make it an honest stop.
                if link != .connected { end() }
            }
            .onDisappear { held = false; end() }
            .accessibilityElement()
            .accessibilityLabel("Talk through the robot")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { held.toggle() }
    }

    private func begin() async {
        guard await Microphone.allowed() else {
            robot.report(Microphone.Failure.notAllowed.localizedDescription)
            return
        }
        // The permission question takes a while: still held, still connected?
        guard held, !talking, let sink = robot.audioSink() else { return }
        robot.send(.talk(true))
        do {
            try microphone.start(onAudio: sink)
            talking = true
        } catch {
            robot.send(.talk(false))
            robot.report(Microphone.Failure.unavailable.localizedDescription)
        }
    }

    private func end() {
        guard talking else { return }
        talking = false
        microphone.stop()
        robot.send(.talk(false))
    }
}
