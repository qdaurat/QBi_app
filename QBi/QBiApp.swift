import SwiftUI

@main
struct QBiApp: App {
    @State private var robot = RobotConnection()

    var body: some Scene {
        #if os(macOS)
        Window("QBi", id: "main") {
            content.frame(minWidth: 820, minHeight: 600)
        }
        .defaultSize(width: 1080, height: 740)
        Settings { SettingsView().environment(robot).frame(width: 420) }
        #else
        WindowGroup { content }
        #endif
    }

    private var content: some View {
        RootView().environment(robot)
    }
}

struct RootView: View {
    @Environment(RobotConnection.self) private var robot
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack { HomeView() }
            .onAppear { robot.start() }
            .onChange(of: scenePhase) { _, phase in
                // iOS freezes a background app's sockets. Closing ours lets
                // the robot know at once rather than after a timeout.
                #if os(iOS)
                if phase == .background { robot.stop() }
                if phase == .active { robot.start() }
                #endif
            }
    }
}
