import SwiftUI

/// Find someone, follow them, bark. Starts on a button, because it stands
/// the robot up and walks it off; keeps going when you leave the screen.
struct HuntView: View {
    @Environment(RobotConnection.self) private var robot

    private var hunting: Bool {
        robot.status?.mode == .hunt && robot.status?.phase != .stopping
    }

    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 16) {
                HStack(spacing: 10) {
                    Text(StatusText.summary(robot.status))
                        .font(.title3.weight(.medium))
                        .contentTransition(.opacity)
                    DryRunTag()
                }
                CameraView().frame(maxWidth: .infinity, maxHeight: .infinity)
                ProblemBanner()
                HStack(spacing: 14) {
                    StopButton()
                    Button {
                        robot.send(.mode(hunting ? .idle : .hunt))
                    } label: {
                        Label(hunting ? "Sit down" : "Start the hunt",
                              systemImage: hunting ? "arrow.down.to.line" : "figure.walk.motion")
                            .font(.headline)
                            .frame(minWidth: 140)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(robot.status == nil || robot.status?.phase == .stopping)
                }
                Text("QBi can't see furniture. Clear the floor first.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
        .animation(.default, value: robot.status)
        .navigationTitle("Find & follow")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { ToolbarItem(placement: .primaryAction) { BatteryBadge(battery: robot.status?.battery).padding(.horizontal, 8) } }
    }
}
