import AVFoundation
import Foundation

/// Plays an in-memory silent 16-bit PCM WAV loop mixed with other audio
/// so iOS keeps the app awake in the background for CarPlay Live Activity updates
/// without interrupting or ducking Spotify playback.
final class BackgroundAudioKeeper {
    private var player: AVAudioPlayer?
    private var observers: [NSObjectProtocol] = []
    private(set) var isRunning: Bool = false

    init() {
        let center = NotificationCenter.default

        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleInterruption(notification)
        })

        // Resume silent loop after CarPlay connects/disconnects or Bluetooth route switches
        observers.append(center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.ensurePlayingIfActive()
        })

        // Rebuild audio player if iOS resets media services
        observers.append(center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.isRunning else { return }
            self.player = nil
            self.isRunning = false
            self.start()
        })
    }

    deinit {
        stop()
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func start() {
        guard !isRunning else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let wavData = Self.makeSilentWAVData(sampleRate: 8_000, durationSeconds: 1)
            let audioPlayer = try AVAudioPlayer(data: wavData)
            audioPlayer.numberOfLoops = -1
            audioPlayer.volume = 0.0
            audioPlayer.prepareToPlay()
            audioPlayer.play()

            self.player = audioPlayer
            self.isRunning = true
        } catch {
            self.isRunning = false
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isRunning = false

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func handleInterruption(_ notification: Notification) {
        guard isRunning,
              let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }

        if type == .ended {
            ensurePlayingIfActive()
        }
    }

    private func ensurePlayingIfActive() {
        guard isRunning else { return }
        if player?.isPlaying != true {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            player?.play()
        }
    }

    /// Synthesizes a valid mono 16-bit PCM WAV buffer containing pure silence.
    private static func makeSilentWAVData(sampleRate: UInt32, durationSeconds: UInt32) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate: UInt32 = sampleRate * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign: UInt16 = numChannels * (bitsPerSample / 8)
        let dataSize: UInt32 = byteRate * durationSeconds
        let chunkSize: UInt32 = 36 + dataSize

        var data = Data(capacity: Int(44 + dataSize))
        data.append(contentsOf: "RIFF".utf8)
        data.append(littleEndian: chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        data.append(littleEndian: UInt32(16))       // PCM subchunk size
        data.append(littleEndian: UInt16(1))        // AudioFormat = PCM
        data.append(littleEndian: numChannels)
        data.append(littleEndian: sampleRate)
        data.append(littleEndian: byteRate)
        data.append(littleEndian: blockAlign)
        data.append(littleEndian: bitsPerSample)
        data.append(contentsOf: "data".utf8)
        data.append(littleEndian: dataSize)
        data.append(Data(count: Int(dataSize)))     // Zero-filled PCM silence
        return data
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { bytes in
            append(contentsOf: bytes)
        }
    }
}
