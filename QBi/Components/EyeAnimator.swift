import Foundation

/// Where the eyes are at a moment in time. A pure function of the clock, so
/// there is no state to keep and any moment can be tested.
///
/// Same habits as the robot's own OLED eyes (qbi_eyes/idle_life.py): a blink
/// every few seconds, sometimes double, and a glance somewhere in between.
enum EyeAnimator {
    struct Pose: Equatable {
        /// -1...1. Right and up, as seen on screen.
        var gazeX = 0.0
        var gazeY = 0.0
        /// 1 open, 0 shut.
        var open = 1.0
    }

    enum Mood {
        case awake
        /// Not connected: half-shut, barely moving.
        case asleep
        /// Hunting: wide sweeps from side to side.
        case searching
    }

    static let still = Pose()

    static func pose(at time: Double, mood: Mood) -> Pose {
        switch mood {
        case .awake:
            let gaze = glance(at: time)
            return Pose(gazeX: gaze.x, gazeY: gaze.y, open: blink(at: time))
        case .asleep:
            return Pose(gazeX: 0, gazeY: -0.5, open: 0.16 + 0.05 * sin(time * 1.1))
        case .searching:
            return Pose(gazeX: sin(time * 1.5), gazeY: 0, open: blink(at: time))
        }
    }

    // MARK: Glances

    private static let glancePeriod = 2.6
    private static let glanceMove = 0.14

    private static func glance(at time: Double) -> (x: Double, y: Double) {
        let slot = (time / glancePeriod).rounded(.down)
        let into = time - slot * glancePeriod
        let from = target(slot - 1), to = target(slot)
        let t = smooth(into / glanceMove)
        return (from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t)
    }

    /// Half the time straight ahead, at you.
    private static func target(_ slot: Double) -> (x: Double, y: Double) {
        guard random(slot, 1) > 0.5 else { return (0, 0) }
        let side = random(slot, 2) < 0.5 ? -1.0 : 1.0
        return (side * (0.5 + 0.5 * random(slot, 3)), (random(slot, 4) - 0.5) * 0.8)
    }

    // MARK: Blinks

    private static let blinkPeriod = 4.2
    private static let blinkLength = 0.2

    private static func blink(at time: Double) -> Double {
        let slot = (time / blinkPeriod).rounded(.down)
        let start = random(slot, 5) * (blinkPeriod - 1)
        let into = time - slot * blinkPeriod - start
        var open = lid(into)
        if random(slot, 6) < 0.2 { open = min(open, lid(into - 0.28)) }
        return open
    }

    private static func lid(_ t: Double) -> Double {
        guard t > 0, t < blinkLength else { return 1 }
        return abs(2 * smooth(t / blinkLength) - 1)
    }

    // MARK: Helpers

    private static func smooth(_ t: Double) -> Double {
        let t = min(1, max(0, t))
        return t * t * (3 - 2 * t)
    }

    /// The same 0..<1 every time for the same slot.
    private static func random(_ slot: Double, _ salt: Double) -> Double {
        let x = sin(slot * 127.1 + salt * 311.7) * 43758.5453
        return x - x.rounded(.down)
    }
}
