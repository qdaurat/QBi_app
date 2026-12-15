import AVFoundation
import Testing
@testable import QBi

struct MessageTests {
    /// Copied from PROTOCOL.md: if this stops decoding, the app and the robot
    /// have drifted apart.
    static let example = """
    {"type": "status", "protocol": 1,
     "mode": "teleop", "phase": "running", "hardware": true,
     "battery": {"percent": 79, "voltage": 7.9},
     "camera": {"running": true, "port": 8080, "path": "/view/stream.mjpg"},
     "robot": {"standing": true, "torque": true, "fault": "", "activity": "driving"},
     "runstop": "run", "speaker": true, "talking": false, "notice": ""}
    """

    @Test func decodesTheProtocolExample() throws {
        guard case .status(let status)? = try ServerMessage.decode(Self.example) else {
            Issue.record("not a status"); return
        }
        #expect(status.mode == .teleop && status.battery?.percent == 79)
        #expect(StatusText.summary(status) == "Standing")
        #expect(status.soundNames == ["bark"], "an older server can only bark")
    }

    @Test func missingBatteryAndRobotAreFine() throws {
        let text = Self.example
            .replacingOccurrences(of: #"{"percent": 79, "voltage": 7.9}"#, with: "null")
            .replacingOccurrences(of: #"{"standing": true, "torque": true, "fault": "", "activity": "driving"}"#, with: "null")
        guard case .status(let status)? = try ServerMessage.decode(text) else {
            Issue.record("not a status"); return
        }
        #expect(status.battery == nil && status.robot == nil)
    }

    @Test func readsTheSoundList() throws {
        let text = Self.example.replacingOccurrences(
            of: #""notice": """#, with: #""notice": "", "sounds": ["bark", "quack"]"#)
        guard case .status(let status)? = try ServerMessage.decode(text) else {
            Issue.record("not a status"); return
        }
        #expect(status.soundNames == ["bark", "quack"])
        #expect(ClientMessage.sound("quack").json == #"{"name":"quack","type":"sound"}"#)
        #expect(SoundButtons.sound("whistle") == ("Whistle", "speaker.wave.2.fill"))
    }

    @Test func unknownMessageTypesAreIgnored() throws {
        #expect(try ServerMessage.decode(#"{"type": "confetti"}"#) == nil)
    }

    @Test func driveUsesTheGamepadsNames() throws {
        let sticks = Sticks(left: CGPoint(x: -0.5, y: 1), right: CGPoint(x: 0.25, y: 0), pose: true)
        let json = ClientMessage.drive(sticks).json
        let object = try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        #expect(object["left_x"] as? Double == -0.5 && object["left_y"] as? Double == 1)
        #expect(object["right_x"] as? Double == 0.25 && object["pose"] as? Bool == true)
    }
}

struct AddressTests {
    @Test func parsesWhatPeopleType() {
        #expect(RobotAddress(" QBi-2.local ") == RobotAddress(host: "QBi-2.local"))
        #expect(RobotAddress("localhost:9000") == RobotAddress(host: "localhost", port: 9000))
        for bad in ["", "  ", ":80", "a:b", "a:0", "http://x", "two words"] {
            #expect(RobotAddress(bad) == nil, "\(bad)")
        }
    }
}

struct ControlTests {
    @Test func pushingUpIsForward() {
        let up = Joystick.stick(offset: CGSize(width: 0, height: -40), travel: 40, horizontalOnly: false)
        #expect(up == CGPoint(x: 0, y: 1))
    }

    @Test func stickStaysInsideItsCircle() {
        let far = Joystick.stick(offset: CGSize(width: 400, height: 400), travel: 40, horizontalOnly: false)
        #expect(abs(hypot(far.x, far.y) - 1) < 1e-9)
    }

    @Test func turnStickIgnoresVertical() {
        #expect(Joystick.stick(offset: CGSize(width: 0, height: 40), travel: 40, horizontalOnly: true) == .zero)
    }

    @Test func keysDriveLikeTheTerminalTeleop() {
        var keys = HeldKeys()
        for letter in ["w", "a", "z"] { keys.press(HeldKeys.key(for: letter)!) }
        let sticks = keys.applied(to: .centred)
        #expect(sticks.left == CGPoint(x: -1, y: 1) && sticks.right.x == -1)
        keys.releaseAll()
        #expect(keys.applied(to: .centred) == .centred)
    }

    @Test func oppositeKeysCancel() {
        var keys = HeldKeys()
        keys.press(.forward)
        keys.press(.back)
        #expect(keys.applied(to: .centred).left.y == 0)
    }
}

struct EyeTests {
    @Test func eyesStayInRangeAndNeverJump() {
        for mood in [EyeAnimator.Mood.awake, .searching, .asleep] {
            var last = EyeAnimator.pose(at: 0, mood: mood)
            var blinked = false
            for step in 1...60_000 {
                let pose = EyeAnimator.pose(at: Double(step) / 1000, mood: mood)
                #expect(abs(pose.gazeX) <= 1 && abs(pose.gazeY) <= 1 && (0...1).contains(pose.open))
                #expect(abs(pose.gazeX - last.gazeX) < 0.05 && abs(pose.open - last.open) < 0.05)
                if pose.open < 0.1 { blinked = true }
                last = pose
            }
            #expect(blinked == (mood != .asleep))
        }
    }
}

struct AudioTests {
    /// 48 kHz float stereo in, 16 kHz mono 16-bit out: a third of the samples,
    /// and still the same tone.
    @Test func convertsToWhatTheRobotPlays() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
        let converter = try #require(PCMConverter(from: format))
        var samples: [Int16] = []
        var phase = 0.0
        for _ in 0..<20 {
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 2400))
            buffer.frameLength = 2400
            for i in 0..<2400 {
                let value = Float(0.5 * sin(phase))
                phase += 2 * .pi * 440 / 48_000
                buffer.floatChannelData![0][i] = value
                buffer.floatChannelData![1][i] = value
            }
            let data = try #require(converter.convert(buffer))
            #expect(data.count % 2 == 0)
            samples += data.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        }
        #expect(abs(samples.count - 16_000) < 400, "\(samples.count)")
        let crossings = zip(samples, samples.dropFirst()).filter { ($0 < 0) != ($1 < 0) }.count
        #expect(abs(crossings - 880) < 30, "\(crossings)")
        #expect((samples.map { abs(Int($0)) }.max() ?? 0) > 12_000)
    }
}
