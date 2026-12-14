import SwiftUI

enum Screen: Hashable {
    case teleop, hunt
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
            case .hunt: HuntView()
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
            HStack(spacing: 14) { links(width: 320) }
            VStack(spacing: 12) { links(width: nil) }
        }
        .padding(.horizontal, 20)
        .disabled(robot.status == nil)
    }

    @ViewBuilder private func links(width: CGFloat?) -> some View {
        MenuLink(screen: .hunt, title: "Find & follow", symbol: "figure.walk.motion",
                 detail: robot.status?.mode == .hunt ? "On the hunt now" : "Look for someone, follow, bark",
                 width: width)
        MenuLink(screen: .teleop, title: "Drive", symbol: "gamecontroller.fill",
                 detail: "See, walk and talk as QBi", width: width)
    }
}

private struct MenuLink: View {
    var screen: Screen
    var title: String
    var symbol: String
    var detail: String
    var width: CGFloat?
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        NavigationLink(value: screen) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .frame(width: width)
            .background(.regularMaterial, in: .rect(cornerRadius: 20))
            .contentShape(.rect(cornerRadius: 20))
            .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
    }
}
