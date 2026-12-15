// The messages of qbi_app_server. The contract is PROTOCOL.md in QBi_Core
// (qbi_app_server/PROTOCOL.md): change both sides together.

import Foundation

enum RobotMode: String, Codable {
    case idle, teleop, hunt
}

struct RobotStatus: Decodable, Equatable {
    struct Battery: Decodable, Equatable {
        var percent: Int
        var voltage: Double
    }
    struct Camera: Decodable, Equatable {
        var running: Bool
        var port: Int
        var path: String
    }
    struct Robot: Decodable, Equatable {
        var standing: Bool
        var torque: Bool
        var fault: String
        var activity: String
    }
    enum Phase: String, Decodable {
        case idle, starting, running, stopping
    }
    enum Runstop: String, Decodable {
        case run, stopped, shutdown, unavailable
    }

    var mode: RobotMode
    var phase: Phase
    /// False when the server runs dry: everything works except the servos.
    var hardware: Bool
    var battery: Battery?
    var camera: Camera
    /// Nil until the running script has reported once.
    var robot: Robot?
    var runstop: Runstop
    var speaker: Bool
    var talking: Bool
    /// Why a script ended by itself. Empty when nothing went wrong.
    var notice: String
    /// Older servers do not say, and could only bark.
    private var sounds: [String]?

    /// What the sound buttons can play, in the order to show them.
    var soundNames: [String] { sounds ?? ["bark"] }
}

enum ServerMessage: Equatable {
    case status(RobotStatus)
    case error(String)

    /// Nil for a type this app does not know, which a newer server may send.
    static func decode(_ text: String) throws -> ServerMessage? {
        struct Envelope: Decodable {
            var type: String
            var message: String?
        }
        let data = Data(text.utf8)
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        switch envelope.type {
        case "status":
            return .status(try JSONDecoder().decode(RobotStatus.self, from: data))
        case "error":
            return .error(envelope.message ?? "Unknown error")
        default:
            return nil
        }
    }
}

/// Thumbsticks, -1...1, up and right positive, exactly like the gamepad.
struct Sticks: Equatable {
    /// x strafes, y walks.
    var left = CGPoint.zero
    /// x turns.
    var right = CGPoint.zero
    /// Feet planted; the sticks tilt and turn the body instead.
    var pose = false

    static let centred = Sticks()
}

enum ClientMessage {
    case mode(RobotMode)
    case drive(Sticks)
    case stand
    case sound(String)
    case talk(Bool)
    case runstop(engage: Bool)

    var json: String {
        let object: [String: Any]
        switch self {
        case .mode(let mode):
            object = ["type": "mode", "mode": mode.rawValue]
        case .drive(let sticks):
            object = ["type": "drive",
                      "left_x": sticks.left.x, "left_y": sticks.left.y,
                      "right_x": sticks.right.x, "pose": sticks.pose]
        case .stand:
            object = ["type": "button", "name": "stand"]
        case .sound(let name):
            object = ["type": "sound", "name": name]
        case .talk(let on):
            object = ["type": "talk", "on": on]
        case .runstop(let engage):
            object = ["type": "runstop", "engage": engage]
        }
        // Cannot fail: only strings, booleans and finite numbers above.
        let data = try! JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
        return String(decoding: data, as: UTF8.self)
    }
}
