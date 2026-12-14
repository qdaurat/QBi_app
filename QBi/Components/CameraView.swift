import SwiftUI

/// The robot's live picture. Portrait, because the camera is on its side.
struct CameraView: View {
    @Environment(RobotConnection.self) private var robot
    @State private var camera = CameraStream()

    private static let aspect = 9.0 / 16.0

    var body: some View {
        ZStack {
            Color.black
            if let image = camera.image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                VStack(spacing: 12) {
                    if robot.cameraURL != nil { ProgressView().tint(.white) }
                    Image(systemName: "video.fill").font(.title)
                    Text(robot.cameraURL == nil ? "Camera off" : "Waiting for the camera")
                        .font(.callout)
                }
                .foregroundStyle(.white.opacity(0.6))
            }
        }
        .aspectRatio(Self.aspect, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 22))
        .onChange(of: robot.cameraURL, initial: true) { _, url in camera.show(url) }
        .onDisappear { camera.show(nil) }
        .accessibilityElement()
        .accessibilityLabel("Robot camera")
    }
}
