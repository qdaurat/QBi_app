import SwiftUI

/// Drive the robot, see what it sees, speak through it.
struct TeleopView: View {
    @Environment(RobotConnection.self) private var robot
    @Environment(\.scenePhase) private var scenePhase
    @State private var sticks = Sticks.centred
    @State private var keys = HeldKeys()
    @State private var talkHeld = false

    var body: some View {
        ZStack {
            Backdrop()
            GeometryReader { geometry in
                if geometry.size.width > geometry.size.height {
                    wide
                } else {
                    tall(width: geometry.size.width)
                }
            }
        }
        .navigationTitle("Drive")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .modifier(KeyboardDriver(held: $keys, talking: $talkHeld, onTap: tapped))
        #endif
        .toolbar { ToolbarItem(placement: .primaryAction) { BatteryBadge(battery: robot.status?.battery).padding(.horizontal, 8) } }
        .onAppear { robot.request(.teleop) }
        .onDisappear { robot.leave(.teleop) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { letGo() }
        }
        .task { await sendSticks() }
    }

    /// Centred sticks are sent too: to the robot, silence means the link
    /// died, and it stops on its own.
    private func sendSticks() async {
        while !Task.isCancelled {
            robot.send(.drive(keys.applied(to: sticks)))
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private func letGo() {
        sticks = Sticks(pose: sticks.pose)
        keys.releaseAll()
        talkHeld = false
    }

    private func tapped(_ key: String) {
        switch key {
        case "t": if canStand { robot.send(.stand) }
        case "b": robot.send(.bark)
        // Space only ever stops. Giving power back takes a deliberate click.
        default: robot.send(.runstop(engage: true))
        }
    }

    /// Not while stopped: the robot would remember it, and stand up by
    /// itself on Resume.
    private var canStand: Bool {
        robot.status?.mode == .teleop && robot.status?.phase == .running
            && robot.status?.runstop != .stopped
    }

    // MARK: Layouts

    /// Room the buttons between the two sticks need for their words.
    private static let actionsWidth: CGFloat = 120

    private func tall(width: CGFloat) -> some View {
        let stick = min(132, max(92, (width - 2 * 16 - 2 * 8 - Self.actionsWidth) / 2))
        return VStack(spacing: 14) {
            topLine
            CameraView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottom) { restart.padding(.bottom, 20) }
            ProblemBanner()
            HStack(spacing: 8) {
                walkStick(stick)
                ViewThatFits(in: .horizontal) {
                    VStack(spacing: 10) { actions }
                    VStack(spacing: 10) { actions }.labelStyle(.iconOnly)
                }
                .frame(maxWidth: .infinity)
                turnStick(stick)
            }
            TalkButton(held: $talkHeld)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var wide: some View {
        HStack(spacing: 20) {
            VStack(spacing: 16) {
                topLine
                Spacer()
                walkStick()
                keyHelp
            }
            .frame(maxWidth: .infinity)
            CameraView()
                .overlay(alignment: .bottom) { restart.padding(.bottom, 20) }
            VStack(spacing: 14) {
                ProblemBanner()
                Spacer()
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    HStack(spacing: 10) { actions }.labelStyle(.iconOnly)
                }
                TalkButton(held: $talkHeld)
                turnStick()
            }
            .frame(maxWidth: .infinity)
        }
        .padding(16)
    }

    private var topLine: some View {
        HStack(spacing: 10) {
            StopButton()
            Text(StatusText.summary(robot.status))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            DryRunTag()
        }
    }

    private func walkStick(_ diameter: CGFloat = 132) -> some View {
        Joystick(value: $sticks.left, label: sticks.pose ? "Tilt" : "Walk", diameter: diameter)
    }

    private func turnStick(_ diameter: CGFloat = 132) -> some View {
        Joystick(value: $sticks.right, label: "Turn", horizontalOnly: true, diameter: diameter)
    }

    @ViewBuilder private var actions: some View {
        let standing = robot.status?.robot?.standing == true
        Group {
            Button(standing ? "Sit" : "Stand",
                   systemImage: standing ? "arrow.down.to.line" : "arrow.up.to.line") {
                robot.send(.stand)
            }
            .disabled(!canStand)
            Button("Bark", systemImage: "dog.fill") { robot.send(.bark) }
            Toggle("Pose", systemImage: "figure.cooldown", isOn: $sticks.pose)
                .toggleStyle(.button)
                .help("Feet stay planted; the sticks tilt and turn the body")
        }
        // One line, at its full width: where that does not fit, the layouts
        // above fall back to the icons alone.
        .lineLimit(1)
        .fixedSize()
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .disabled(robot.status?.mode != .teleop || robot.status?.phase != .running)
    }

    /// The script can end without us: a fault, another device, a long
    /// disconnection. Starting a robot again should be somebody's decision.
    @ViewBuilder private var restart: some View {
        if let status = robot.status, status.phase == .idle {
            Button("Start driving", systemImage: "play.fill") { robot.request(.teleop) }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
    }

    @ViewBuilder private var keyHelp: some View {
        #if os(macOS)
        Text("W S walk · A D sidestep · Z C turn\nT stand · B bark · V talk · Space stop")
            .font(.caption)
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
        #endif
    }
}
