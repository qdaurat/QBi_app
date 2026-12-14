import SwiftUI

enum Screen: Hashable {
    case teleop
}

struct HomeView: View {
    @Environment(RobotConnection.self) private var robot
    @State private var showSettings = false

    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 0) {
                header
                Spacer(minLength: 8)
                RobotRender(mood: mood)
                    .frame(maxWidth: 760)
                    .padding(.horizontal, 16)
                Spacer(minLength: 8)
                ProblemBanner().padding(.bottom, 14)
                buttons
            }
            .padding(.vertical, 20)
        }
        .animation(.default, value: robot.status)
        .animation(.default, value: robot.problem)
        .navigationTitle("QBi")
        #if os(iOS)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .sheet(isPresented: $showSettings) {
            NavigationStack { SettingsView() }.environment(robot)
                .presentationDetents([.medium, .large])
        }
        #endif
        .navigationDestination(for: Screen.self) { screen in
            switch screen {
            case .teleop: TeleopView()
            }
        }
    }

    private var mood: EyeAnimator.Mood {
        guard let status = robot.status else { return .asleep }
        return status.mode == .hunt ? .searching : .awake
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("QBi").font(.largeTitle.weight(.semibold))
            HStack(spacing: 12) {
                BatteryBadge(battery: robot.status?.battery)
                Text(StatusText.summary(robot.status)).foregroundStyle(.secondary)
                DryRunTag()
            }
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) { settingsButton.padding(.trailing, 20) }
    }

    @ViewBuilder private var settingsButton: some View {
        #if os(iOS)
        Button { showSettings = true } label: {
            Image(systemName: "gearshape").font(.title3).frame(width: 44, height: 44)
        }
        .accessibilityLabel("Settings")
        #else
        SettingsLink { Image(systemName: "gearshape").font(.title3) }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        #endif
    }

    private var buttons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                huntButton(width: 300)
                driveLink(width: 300)
                StopButton()
            }
            VStack(spacing: 12) {
                huntButton(width: nil)
                driveLink(width: nil)
                StopButton().padding(.top, 4)
            }
        }
        .padding(.horizontal, 20)
        .disabled(robot.status == nil)
    }

    /// Hunting, or about to be.
    private var hunting: Bool {
        robot.status?.mode == .hunt && robot.status?.phase != .stopping
    }

    private func huntButton(width: CGFloat?) -> some View {
        Button { robot.request(hunting ? .idle : .hunt) } label: {
            MenuCard(title: hunting ? "End the hunt" : "Find & follow",
                     symbol: hunting ? "xmark" : "figure.walk.motion",
                     detail: hunting ? "QBi stops and sits down" : "Look for someone, follow, bark",
                     highlighted: hunting, width: width)
        }
        .buttonStyle(.plain)
        // Stopped, it would load for ten seconds and then just lie there.
        .disabled(!hunting && robot.status?.runstop == .stopped)
    }

    private func driveLink(width: CGFloat?) -> some View {
        NavigationLink(value: Screen.teleop) {
            MenuCard(title: "Drive", symbol: "gamecontroller.fill",
                     detail: hunting ? "Ends the hunt first" : "See, walk and talk as QBi",
                     opensScreen: true, width: width)
        }
        .buttonStyle(.plain)
    }
}

private struct MenuCard: View {
    var title: String
    var symbol: String
    var detail: String
    var highlighted = false
    var opensScreen = false
    var width: CGFloat?
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(highlighted ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).opacity(0.7)
            }
            Spacer(minLength: 0)
            if opensScreen {
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
        }
        .foregroundStyle(highlighted ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .frame(width: width)
        .background(highlighted ? AnyShapeStyle(Palette.active.gradient) : AnyShapeStyle(.regularMaterial),
                    in: .rect(cornerRadius: 20))
        .contentShape(.rect(cornerRadius: 20))
        .opacity(enabled ? 1 : 0.5)
    }
}
