import AVFoundation

final class SilentAudio {
    static let shared = SilentAudio()

    private var player: AVAudioPlayer?

    private init() {}

    func begin() {
        guard player == nil else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: [.mixWithOthers])
            try session.setActive(true)
            let candidate = try AVAudioPlayer(data: Self.silence())
            candidate.numberOfLoops = -1
            candidate.prepareToPlay()
            candidate.play()
            player = candidate
        } catch {
            player = nil
        }
    }

    func end() {
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private static func silence(rate: Int = 8000) -> Data {
        let audioBytes = rate * 2
        var wave = Data()

        func text(_ value: String) { wave.append(contentsOf: Array(value.utf8)) }
        func word(_ value: UInt16) { withUnsafeBytes(of: value.littleEndian) { wave.append(contentsOf: $0) } }
        func long(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { wave.append(contentsOf: $0) } }

        text("RIFF"); long(UInt32(36 + audioBytes)); text("WAVE")
        text("fmt "); long(16); word(1); word(1); long(UInt32(rate)); long(UInt32(rate * 2)); word(2); word(16)
        text("data"); long(UInt32(audioBytes))
        wave.append(Data(count: audioBytes))
        return wave
    }
}
