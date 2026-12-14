import Foundation
import Testing
@testable import QBi

/// Against a running server. In QBi_Core:
///     python3 -m qbi_app_server.qbi_app_server --sim
/// then here:
///     TEST_RUNNER_QBI_SERVER=localhost xcodebuild test -scheme QBi -destination 'platform=macOS'
/// Skipped without QBI_SERVER. It starts modes, so never point it at a robot
/// that is free to move.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["QBI_SERVER"] != nil))
struct LiveServerTests {
    private func until(_ what: String, seconds: Double = 15,
                       _ condition: () -> Bool) async throws {
        let deadline = Date.now.addingTimeInterval(seconds)
        while !condition() {
            guard Date.now < deadline else {
                Issue.record("timed out waiting for \(what)")
                throw CancellationError()
            }
            try await Task.sleep(for: .milliseconds(30))
        }
    }

    @Test func driveWatchTalkAndHunt() async throws {
        let server = try #require(ProcessInfo.processInfo.environment["QBI_SERVER"])
        let before = UserDefaults.standard.string(forKey: RobotConnection.addressKey)
        UserDefaults.standard.set(server, forKey: RobotConnection.addressKey)
        defer { UserDefaults.standard.set(before, forKey: RobotConnection.addressKey) }

        let robot = RobotConnection()
        robot.start()
        defer { robot.stop() }
        try await until("a status") { robot.status != nil }

        robot.request(.teleop)
        try await until("teleop") { robot.status?.phase == .running && robot.status?.mode == .teleop }
        robot.send(.stand)
        try await until("standing") { robot.status?.robot?.standing == true }

        let camera = CameraStream()
        camera.show(robot.cameraURL)
        try await until("a picture") { camera.image != nil }
        #expect(camera.image?.width == 360 && camera.image?.height == 640)
        var frames = 0
        var last = camera.image
        for _ in 0..<200 {
            if camera.image !== last { frames += 1; last = camera.image }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(frames > 40, "only \(frames) frames in about 2 s")

        robot.send(.talk(true))
        robot.audioSink()?(Data(count: 3200))
        try await until("talking") { robot.status?.talking == true }
        robot.send(.talk(false))
        try await until("silence") { robot.status?.talking == false }

        // A stop leaves the mode and the picture alone.
        robot.send(.runstop(engage: true))
        try await until("the stop") { robot.status?.runstop == .stopped }
        #expect(robot.status?.mode == .teleop && robot.cameraURL != nil)
        let stopped = camera.image
        try await until("a picture while stopped") { camera.image != nil && camera.image !== stopped }
        robot.send(.runstop(engage: false))
        try await until("the resume") { robot.status?.runstop == .run }
        camera.show(nil)

        // What the Drive screen does when the hunt button is pressed before
        // it has finished closing.
        robot.request(.hunt)
        robot.leave(.teleop)
        try await until("the hunt") { robot.status?.mode == .hunt && robot.status?.robot != nil }
        #expect(robot.cameraURL == nil, "the hunt should not stream")
        robot.request(.idle)
        try await until("idle") { robot.status?.phase == .idle }
    }
}
