import Foundation
import Network

/// Where the server is: a host name or IPv4 address, and its WebSocket port.
struct RobotAddress: Equatable, Sendable {
    static let defaultPort = 8765
    static let fallback = RobotAddress(host: "QBi-2.local")

    var host: String
    var port = defaultPort

    init(host: String, port: Int = defaultPort) {
        self.host = host
        self.port = port
    }

    /// "robot.local", "192.168.1.20" or "localhost:9000". Nil if unusable.
    init?(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard let host = parts.first, !host.isEmpty, parts.count <= 2,
              !host.contains(where: { $0.isWhitespace || $0 == "/" }) else { return nil }
        self.host = String(host)
        if parts.count == 2 {
            guard let port = Int(parts[1]), (1...65535).contains(port) else { return nil }
            self.port = port
        }
    }

    var webSocketURL: URL? { URL(string: "ws://\(host):\(port)/") }

    func cameraURL(_ camera: RobotStatus.Camera) -> URL? {
        URL(string: "http://\(host):\(camera.port)\(camera.path)")
    }
}

/// Finds the robot through Bonjour, so nobody has to type an address.
enum RobotDiscovery {
    /// The first robot that answers, or nil after `timeout` seconds.
    static func find(timeout: Double = 3) async -> RobotAddress? {
        await withTaskGroup(of: RobotAddress?.self) { group in
            group.addTask {
                guard let service = await firstService() else { return nil }
                return await resolve(service)
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(timeout))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private static func firstService() async -> NWEndpoint? {
        let browser = NWBrowser(for: .bonjour(type: "_qbi._tcp", domain: nil), using: .tcp)
        let found = AsyncStream<NWEndpoint> { continuation in
            browser.browseResultsChangedHandler = { results, _ in
                if let endpoint = results.first?.endpoint {
                    continuation.yield(endpoint)
                    continuation.finish()
                }
            }
            browser.stateUpdateHandler = { state in
                if case .failed = state { continuation.finish() }
            }
            continuation.onTermination = { _ in browser.cancel() }
            browser.start(queue: .global())
        }
        return await found.first { _ in true }
    }

    /// Bonjour gives a service name; URLSession wants a host. Connecting once
    /// is how Network.framework turns one into the other. IPv4 only, because a
    /// link-local IPv6 address needs an interface suffix URLs handle badly.
    private static func resolve(_ service: NWEndpoint) async -> RobotAddress? {
        let parameters = NWParameters.tcp
        if let ip = parameters.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options {
            ip.version = .v4
        }
        let connection = NWConnection(to: service, using: parameters)
        let resolved = AsyncStream<RobotAddress> { continuation in
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if case .hostPort(.ipv4(let ip), let port)? = connection.currentPath?.remoteEndpoint {
                        // "192.168.1.20%en0" -> "192.168.1.20"
                        let host = "\(ip)".split(separator: "%")[0]
                        continuation.yield(RobotAddress(host: String(host), port: Int(port.rawValue)))
                    }
                    continuation.finish()
                case .failed, .cancelled:
                    continuation.finish()
                default:
                    break
                }
            }
            continuation.onTermination = { _ in connection.cancel() }
            connection.start(queue: .global())
        }
        return await resolved.first { _ in true }
    }
}
