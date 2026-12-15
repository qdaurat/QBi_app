import SwiftUI

/// One button per sound the robot has.
struct SoundButtons: View {
    /// Whether there is height to spare for a second row of names.
    var twoRows = true
    @Environment(RobotConnection.self) private var robot

    var body: some View {
        let names = robot.status?.soundNames ?? []
        // Words if they fit, else two rows of words, else icons alone.
        ViewThatFits(in: .horizontal) {
            row(names)
            if twoRows {
                VStack(spacing: 8) {
                    row(Array(names.prefix((names.count + 1) / 2)))
                    row(Array(names.dropFirst((names.count + 1) / 2)))
                }
            }
            row(names).labelStyle(.iconOnly)
        }
        .frame(maxWidth: .infinity)
    }

    private func row(_ names: [String]) -> some View {
        HStack(spacing: 8) {
            ForEach(names, id: \.self) { name in
                let sound = Self.sound(name)
                Button(sound.title, systemImage: sound.symbol) { robot.send(.sound(name)) }
                    .lineLimit(1)
                    .fixedSize()
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .accessibilityLabel("Play \(sound.title)")
            }
        }
    }

    /// How a sound looks. One the app has never heard of still gets a button.
    static func sound(_ name: String) -> (title: String, symbol: String) {
        switch name {
        case "bark": ("Bark", "dog.fill")
        case "faah": ("FAAHHH", "megaphone.fill")
        case "stomp": ("Stomp", "shoeprints.fill")
        case "quack": ("Quack", "bird.fill")
        default: (name.capitalized, "speaker.wave.2.fill")
        }
    }
}
