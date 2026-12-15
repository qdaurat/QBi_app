import SwiftUI

/// Keys held down -> sticks. The letters are qbi_keyboard_teleop's, so
/// driving from the app and from a terminal feel the same.
struct HeldKeys: Equatable {
    enum Key: Hashable {
        case forward, back, strafeLeft, strafeRight, turnLeft, turnRight
    }

    private(set) var keys: Set<Key> = []

    /// Nil for a key that does not drive.
    static func key(for character: String) -> Key? {
        switch character {
        case "w", "\u{F700}": .forward       // F70x: the arrow keys
        case "s", "\u{F701}": .back
        case "a": .strafeLeft
        case "d": .strafeRight
        case "z", "\u{F702}": .turnLeft
        case "c", "\u{F703}": .turnRight
        default: nil
        }
    }

    mutating func press(_ key: Key) { keys.insert(key) }
    mutating func release(_ key: Key) { keys.remove(key) }
    mutating func releaseAll() { keys = [] }

    private func axis(_ plus: Key, _ minus: Key) -> Double {
        (keys.contains(plus) ? 1 : 0) - (keys.contains(minus) ? 1 : 0)
    }

    /// What to send: the keys win over an untouched on-screen stick.
    func applied(to sticks: Sticks) -> Sticks {
        guard !keys.isEmpty else { return sticks }
        var result = sticks
        result.left = CGPoint(x: axis(.strafeRight, .strafeLeft), y: axis(.forward, .back))
        result.right = CGPoint(x: axis(.turnRight, .turnLeft), y: 0)
        return result
    }
}

#if os(macOS)
import AppKit

/// Real key-down and key-up events while the view is on screen.
struct KeyboardDriver: ViewModifier {
    @Binding var held: HeldKeys
    @Binding var talking: Bool
    /// "t", "b", a digit or " ", once per press.
    var onTap: (String) -> Void
    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onAppear {
                monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
                    handle(event) ? nil : event
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
                letGo()
            }
            // The key-up goes to whichever app is in front by then, so a
            // Cmd-Tab with W down would otherwise walk the robot for ever.
            .onReceive(NotificationCenter.default.publisher(
                for: NSApplication.didResignActiveNotification)) { _ in letGo() }
            .onReceive(NotificationCenter.default.publisher(
                for: NSWindow.didResignKeyNotification)) { _ in letGo() }
    }

    private func letGo() {
        held.releaseAll()
        talking = false
    }

    private func handle(_ event: NSEvent) -> Bool {
        // Typing in a text field, the Settings window's say, is not driving.
        if event.window?.firstResponder is NSText { return false }
        let down = event.type == .keyDown
        guard let character = event.charactersIgnoringModifiers?.lowercased() else { return false }
        // Shortcuts stay shortcuts, but a release always counts.
        if down, !event.modifierFlags.isDisjoint(with: [.command, .control, .option]) { return false }
        if let key = HeldKeys.key(for: character) {
            if down { held.press(key) } else { held.release(key) }
            return true
        }
        switch character {
        case "v":
            talking = down
            return true
        case "t", "b", " ", "1", "2", "3", "4", "5", "6", "7", "8", "9":
            if down, !event.isARepeat { onTap(character) }
            return true
        default:
            return false
        }
    }
}
#endif
