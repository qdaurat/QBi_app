import AVFoundation

/// Captures the microphone as what the robot plays: 16 kHz, mono, signed
/// 16-bit samples.
@MainActor
final class Microphone {
    enum Failure: LocalizedError {
        case notAllowed, unavailable

        var errorDescription: String? {
            switch self {
            case .notAllowed: "Allow QBi to use the microphone in Settings to talk."
            case .unavailable: "No microphone is available."
            }
        }
    }

    private var engine: AVAudioEngine?

    static func allowed() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start(onAudio: @escaping @Sendable (Data) -> Void) throws {
        stop()
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .default)
        try session.setActive(true)
        #endif
        let engine = AVAudioEngine()
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let converter = PCMConverter(from: format) else { throw Failure.unavailable }
        Self.tap(engine.inputNode, format: format, converter: converter, onAudio: onAudio)
        try engine.start()
        self.engine = engine
    }

    func stop() {
        guard let engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.engine = nil
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    /// Outside the main actor, because the tap runs on the audio thread and a
    /// closure written in an isolated method would inherit its isolation.
    nonisolated private static func tap(_ node: AVAudioInputNode, format: AVAudioFormat,
                                        converter: PCMConverter,
                                        onAudio: @escaping @Sendable (Data) -> Void) {
        node.installTap(onBus: 0, bufferSize: AVAudioFrameCount(format.sampleRate / 20),
                        format: format) { buffer, _ in
            if let data = converter.convert(buffer), !data.isEmpty { onAudio(data) }
        }
    }
}

/// Only ever used from one thread at a time, the audio tap's.
final class PCMConverter: @unchecked Sendable {
    static let sampleRate = 16_000.0

    private let converter: AVAudioConverter
    private let output: AVAudioFormat

    init?(from input: AVAudioFormat) {
        guard let output = AVAudioFormat(commonFormat: .pcmFormatInt16,
                                         sampleRate: Self.sampleRate,
                                         channels: 1, interleaved: true),
              let converter = AVAudioConverter(from: input, to: output) else { return nil }
        self.output = output
        self.converter = converter
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> Data? {
        let ratio = output.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity)
        else { return nil }
        // One buffer in, then "no more for now": not end of stream, which
        // would stop the resampler for good.
        var handedOver = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if handedOver {
                status.pointee = .noDataNow
                return nil
            }
            handedOver = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, let samples = out.int16ChannelData else { return nil }
        // Little-endian, like every Apple device and the Pi.
        return Data(bytes: samples[0], count: Int(out.frameLength) * 2)
    }
}
