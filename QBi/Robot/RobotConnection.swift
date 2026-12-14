import Foundation
import Observation

/// The WebSocket to the robot: keeps it open, holds the latest status, sends
/// commands. Views read `link` and `status` and never deal with the socket.
@MainActor @Observable
final class RobotConnection {
    enum Link: Equatable {
        case searching
        case connected
    }

    static let addressKey = "robotAddress"

    private(set) var link = Link.searching
    /// Nil whenever there is no connection: an old battery level or mode
    /// must not look like a live one.
    private(set) var status: RobotStatus?
    /// The last thing the robot refused to do. Clears itself.
    private(set) var problem: String?
    private(set) var address: RobotAddress?

    /// The last mode asked for here, which the robot may not have reached yet.
    @ObservationIgnored private var requested: RobotMode?
    @ObservationIgnored private var socket: URLSessionWebSocketTask?
    @ObservationIgnored private var runner: Task<Void, Never>?
    @ObservationIgnored private var problemTimer: Task<Void, Never>?
    @ObservationIgnored private let session = URLSession(configuration: .ephemeral)

    /// The robot says something at least every second, so this much silence
    /// is a dead link even when TCP has not noticed yet.
    private static let silenceLimit = Duration.seconds(4)

    var cameraURL: URL? {
        guard let status, status.camera.running else { return nil }
        return address?.cameraURL(status.camera)
    }

    // MARK: Lifecycle

    func start() {
        guard runner == nil else { return }
        runner = Task { [weak self] in
            while !Task.isCancelled {
                await self?.connectOnce()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func stop() {
        runner?.cancel()
        runner = nil
        dropped()
    }

    /// Start over, for when the address setting changed.
    func reconnect() {
        stop()
        start()
    }

    private func connectOnce() async {
        let typed = UserDefaults.standard.string(forKey: Self.addressKey) ?? ""
        let target: RobotAddress
        if let address = RobotAddress(typed) {
            target = address
        } else {
            target = await RobotDiscovery.find() ?? .fallback
        }
        guard !Task.isCancelled, let url = target.webSocketURL else { return }

        let socket = session.webSocketTask(with: url)
        self.socket = socket
        address = target
        socket.resume()
        await receive(from: socket)
        socket.cancel(with: .goingAway, reason: nil)
        // After stop() and a fresh start() this belongs to a newer socket.
        if self.socket === socket { dropped() }
    }

    private func receive(from socket: URLSessionWebSocketTask) async {
        while !Task.isCancelled {
            let watchdog = Task {
                try await Task.sleep(for: Self.silenceLimit)
                socket.cancel(with: .abnormalClosure, reason: nil)
            }
            defer { watchdog.cancel() }
            guard let message = try? await socket.receive(),
                  self.socket === socket else { return }
            if case .string(let text) = message { handle(text) }
        }
    }

    private func handle(_ text: String) {
        do {
            switch try ServerMessage.decode(text) {
            case .status(let new):
                link = .connected
                if new != status { status = new }
            case .error(let message):
                report(message)
            case nil:
                break
            }
        } catch {
            report("This app and the robot's software don't match. Update both.")
        }
    }

    private func dropped() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        link = .searching
        status = nil
    }

    func report(_ message: String) {
        problem = message
        problemTimer?.cancel()
        problemTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { self?.problem = nil }
        }
    }

    // MARK: Commands

    /// Switch modes. The robot stops the old one completely, and sits down,
    /// before it starts the new one.
    func request(_ mode: RobotMode) {
        requested = mode
        send(.mode(mode))
    }

    /// End `mode`, unless something else has been asked for since. A screen
    /// disappears a moment after the user has left it, and by then the next
    /// mode may already be on its way.
    func leave(_ mode: RobotMode) {
        if requested == mode { request(.idle) }
    }

    func send(_ message: ClientMessage) {
        // A failed send means the link is gone, which receive() notices.
        socket?.send(.string(message.json)) { _ in }
    }

    /// Takes microphone audio from any thread. Bound to the current socket:
    /// after a reconnect the robot no longer considers us the one talking.
    func audioSink() -> (@Sendable (Data) -> Void)? {
        guard let socket else { return nil }
        return { data in socket.send(.data(data)) { _ in } }
    }
}
