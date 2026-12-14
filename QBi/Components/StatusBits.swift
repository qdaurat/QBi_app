import SwiftUI

struct BatteryBadge: View {
    var battery: RobotStatus.Battery?

    var body: some View {
        Label {
            Text(battery.map { "\($0.percent)%" } ?? "–")
                .monospacedDigit()
                .contentTransition(.numericText())
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(color)
        }
        // A toolbar on iOS would drop the number.
        .labelStyle(.titleAndIcon)
        .font(.headline)
        .accessibilityElement()
        .accessibilityLabel(battery.map { "Battery \($0.percent) percent" } ?? "Battery unknown")
    }

    private var symbol: String {
        guard let percent = battery?.percent else { return "battery.0percent" }
        switch percent {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }

    /// The robot warns at 20% and stops at 10%.
    private var color: Color {
        guard let percent = battery?.percent else { return .secondary }
        return percent <= 10 ? .red : percent <= 20 ? .orange : .green
    }
}

/// What the robot is doing, in a few words.
enum StatusText {
    static func summary(_ status: RobotStatus?) -> String {
        guard let status else { return "Looking for QBi…" }
        switch status.runstop {
        case .stopped: return "Stopped"
        case .shutdown: return "Shutting down"
        case .run, .unavailable: break
        }
        switch status.phase {
        case .idle: return "Ready"
        case .starting: return status.mode == .hunt ? "Waking up…" : "Starting…"
        case .stopping: return "Sitting down…"
        case .running: return activity(status)
        }
    }

    private static func activity(_ status: RobotStatus) -> String {
        guard let robot = status.robot else { return "Running" }
        if !robot.fault.isEmpty { return "Resting after a fault" }
        switch robot.activity {
        case "driving": return robot.standing ? "Standing" : "Sitting"
        case "searching": return "Looking for someone…"
        case "approaching": return "Found someone!"
        case "arrived": return "Caught up"
        case "backing off": return "Backing off"
        case "lost": return "Where did they go?"
        default: return robot.activity.capitalized
        }
    }
}

/// Anything the user should know that went wrong, one thing at a time.
struct ProblemBanner: View {
    @Environment(RobotConnection.self) private var robot

    var body: some View {
        if let text {
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.callout)
                .lineLimit(3)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.regularMaterial, in: .rect(cornerRadius: 14))
                .transition(.opacity)
        }
    }

    private var text: String? {
        if let problem = robot.problem { return problem }
        guard let status = robot.status else { return nil }
        if let fault = status.robot?.fault, !fault.isEmpty { return fault }
        if !status.notice.isEmpty { return status.notice }
        if status.hardware, status.runstop == .unavailable {
            return "The robot's runstop service isn't running, so the servos won't move."
        }
        return nil
    }
}

struct DryRunTag: View {
    @Environment(RobotConnection.self) private var robot

    var body: some View {
        if robot.status?.hardware == false {
            Text("Dry run")
                .lineLimit(1)
                .fixedSize()
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(.orange.opacity(0.22), in: .capsule)
                .help("The robot's server is running without the servos.")
        }
    }
}

/// Its own style because the system's goes grey in a window that is not in
/// front, and this has to be findable in a hurry.
private struct StopStyle: ButtonStyle {
    var color: Color
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(.white)
            .frame(minWidth: 84)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(color.gradient, in: .capsule)
            .contentShape(.capsule)
            .opacity(!enabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
    }
}

/// Cuts the servos' torque at once, or gives it back.
struct StopButton: View {
    @Environment(RobotConnection.self) private var robot

    var body: some View {
        let stopped = robot.status?.runstop == .stopped
        Button {
            robot.send(.runstop(engage: !stopped))
        } label: {
            Label(stopped ? "Resume" : "Stop",
                  systemImage: stopped ? "play.fill" : "octagon.fill")
        }
        .buttonStyle(StopStyle(color: stopped ? .green : .red))
        .disabled(robot.status == nil)
        .help(stopped ? "Let the servos move again" : "Cut servo power. The robot drops.")
    }
}
