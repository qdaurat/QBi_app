import CoreGraphics
import Foundation
import ImageIO
import Observation

/// The robot's MJPEG camera stream, as the latest picture.
@MainActor @Observable
final class CameraStream {
    private(set) var image: CGImage?

    @ObservationIgnored private var url: URL?
    @ObservationIgnored private var runner: Task<Void, Never>?

    /// Show `url`, or nothing. Retries until told otherwise, because the
    /// camera starts a few seconds after the robot says it is running.
    func show(_ url: URL?) {
        guard url != self.url else { return }
        self.url = url
        runner?.cancel()
        runner = nil
        image = nil
        guard let url else { return }
        runner = Task { [weak self] in
            while !Task.isCancelled {
                for await frame in Self.frames(from: url) {
                    guard !Task.isCancelled else { return }
                    self?.image = frame
                }
                // Dropped: a frozen picture would look live.
                guard !Task.isCancelled else { return }
                self?.image = nil
                try? await Task.sleep(for: .milliseconds(700))
            }
        }
    }

    /// Frames until the connection ends. Only the newest is kept, so a slow
    /// screen shows fewer frames, never older ones.
    nonisolated private static func frames(from url: URL) -> AsyncStream<CGImage> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let receiver = MJPEGReceiver(onFrame: { continuation.yield($0) },
                                         onEnd: { continuation.finish() })
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 5
            let session = URLSession(configuration: configuration, delegate: receiver,
                                     delegateQueue: nil)
            session.dataTask(with: url).resume()
            session.finishTasksAndInvalidate()
            continuation.onTermination = { _ in session.invalidateAndCancel() }
        }
    }
}

/// URLSession takes multipart/x-mixed-replace apart itself: it delivers one
/// response per JPEG, then that JPEG's bytes. Runs on URLSession's serial
/// delegate queue, which is what makes the unchecked Sendable true.
private final class MJPEGReceiver: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let onFrame: @Sendable (CGImage) -> Void
    private let onEnd: @Sendable () -> Void
    private var jpeg = Data()
    private var expected = 0

    init(onFrame: @escaping @Sendable (CGImage) -> Void,
         onEnd: @escaping @Sendable () -> Void) {
        self.onFrame = onFrame
        self.onEnd = onEnd
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                    didReceive response: URLResponse) async -> URLSession.ResponseDisposition {
        flush()
        expected = Int(max(0, response.expectedContentLength))
        return .allow
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        jpeg.append(data)
        // Complete already: don't hold it back until the next one starts.
        if expected > 0, jpeg.count >= expected { flush() }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    didCompleteWithError error: Error?) {
        onEnd()
    }

    private func flush() {
        defer { jpeg.removeAll(keepingCapacity: true) }
        guard !jpeg.isEmpty,
              let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(
                source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        else { return }
        onFrame(image)
    }
}
