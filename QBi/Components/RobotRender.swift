import SwiftUI

/// The robot, with live eyes on its two displays.
///
/// The displays are blank in the picture itself; everything lit is drawn
/// here, at positions measured on the picture.
struct RobotRender: View {
    var mood: EyeAnimator.Mood
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let aspect = 1340.0 / 955.0

    /// One display, in fractions of the picture's width and height.
    private struct Eye {
        var x, y, width, height: Double
    }
    private static let eyes = [
        Eye(x: 0.2031, y: 0.2792, width: 0.0240, height: 0.0716),
        Eye(x: 0.2775, y: 0.2902, width: 0.0252, height: 0.0728),
    ]
    /// The face is turned, so what is level on it slopes down to the right.
    private static let slope = 0.10

    var body: some View {
        Image("Robot")
            .resizable()
            .aspectRatio(Self.aspect, contentMode: .fit)
            .overlay { eyes }
            .background { shadow }
            .accessibilityElement()
            .accessibilityLabel("QBi, a four-legged robot")
    }

    @ViewBuilder private var eyes: some View {
        if reduceMotion {
            lit(mood == .asleep ? EyeAnimator.pose(at: 0, mood: .asleep) : EyeAnimator.still,
                glow: 0.8)
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                lit(EyeAnimator.pose(at: t, mood: mood), glow: 0.8 + 0.2 * sin(t * 1.6))
            }
        }
    }

    private func lit(_ pose: EyeAnimator.Pose, glow: Double) -> some View {
        Canvas { context, size in
            for eye in Self.eyes {
                let w = eye.width * size.width, h = eye.height * size.height
                var eyeContext = context
                eyeContext.translateBy(x: eye.x * size.width, y: eye.y * size.height)
                eyeContext.concatenate(CGAffineTransform(a: 1, b: Self.slope, c: 0, d: 1, tx: 0, ty: 0))

                let open = max(0.06, pose.open)
                let white = Path(roundedRect: CGRect(x: -w / 2, y: -h * open / 2,
                                                     width: w, height: h * open),
                                 cornerRadius: w * 0.46)
                let strength = glow * (0.35 + 0.65 * pose.open)
                for (radius, opacity) in [(w * 1.1, 0.55), (w * 0.35, 0.8)] {
                    var halo = eyeContext
                    halo.addFilter(.blur(radius: radius))
                    halo.opacity = opacity * strength
                    halo.fill(white, with: .color(Palette.eyeGlow))
                }
                eyeContext.fill(white, with: .color(Palette.eye))

                // The lids close over the pupil rather than squashing it.
                eyeContext.clip(to: white)
                let pw = w * 0.5, ph = h * 0.33
                let center = CGPoint(x: pose.gazeX * (w - pw) * 0.42,
                                     y: -pose.gazeY * (h - ph) * 0.35)
                eyeContext.fill(Path(ellipseIn: CGRect(x: center.x - pw / 2, y: center.y - ph / 2,
                                                       width: pw, height: ph)),
                                with: .color(Palette.pupil))
            }
        }
        .allowsHitTesting(false)
    }

    /// Where the feet touch the floor, in fractions of the picture.
    private static let feet = [(0.122, 0.865), (0.449, 0.762), (0.504, 0.958), (0.821, 0.843)]

    private var shadow: some View {
        Canvas { context, size in
            func pool(x: Double, y: Double, width: Double, height: Double, darkness: Double) {
                var pool = context
                pool.translateBy(x: x * size.width, y: y * size.height)
                pool.scaleBy(x: 1, y: height * size.height / (width * size.width))
                let radius = width * size.width / 2
                pool.fill(
                    Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius)),
                    with: .radialGradient(
                        Gradient(colors: [.black.opacity(darkness), .black.opacity(darkness * 0.35), .clear]),
                        center: .zero, startRadius: 0, endRadius: radius))
            }
            pool(x: 0.48, y: 0.86, width: 1.0, height: 0.27, darkness: 0.20)
            for foot in Self.feet {
                pool(x: foot.0, y: foot.1, width: 0.2, height: 0.07, darkness: 0.5)
            }
        }
    }
}

enum Palette {
    /// Something that is on. The body's brown in light and dark alike,
    /// because the dark accent is too pale under white text.
    static let active = Color(red: 0.62, green: 0.37, blue: 0.24)
    static let eye = Color(red: 0.84, green: 0.96, blue: 1.0)
    static let eyeGlow = Color(red: 0.45, green: 0.82, blue: 1.0)
    static let pupil = Color(red: 0.11, green: 0.18, blue: 0.30)
}

/// A quiet studio backdrop, in the robot's own warm tones.
struct Backdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        RadialGradient(
            colors: dark
                ? [Color(red: 0.22, green: 0.19, blue: 0.17), Color(red: 0.08, green: 0.07, blue: 0.07)]
                : [Color(red: 0.99, green: 0.98, blue: 0.96), Color(red: 0.89, green: 0.86, blue: 0.82)],
            center: .center, startRadius: 60, endRadius: 640)
        .ignoresSafeArea()
    }
}

#Preview {
    ZStack {
        Backdrop()
        RobotRender(mood: .awake).padding()
    }
}
