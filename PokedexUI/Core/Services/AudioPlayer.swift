import AVFoundation

/// Audio playback for pokemon cries. Shared via `AppContainer.audioPlayer`.
protocol AudioPlaying: Sendable {
    /// Whether audio is currently playing.
    var isPlaying: Bool { get async }
    /// Play audio from a URL string, stopping any current playback.
    func play(from url: String) async
    /// Stop playback and reset to the beginning.
    func stop() async
}

/// Plays Pokémon cries. An actor, so loading a cry never blocks the main thread
/// and `play` and `stop` never race on `player`.
actor AudioPlayer {
    private var player: AVPlayer?

    init() {
        // `.playback` so cries are audible with the silent switch on;
        // `.mixWithOthers` so they don't stop the user's music.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .mixWithOthers)
    }
}

// MARK: - AudioPlaying

extension AudioPlayer: AudioPlaying {
    var isPlaying: Bool {
        guard let player else { return false }
        return player.timeControlStatus == .playing
    }

    func play(from url: String) {
        guard let url = URL(string: url) else { return }

        if isPlaying {
            stop()
        }

        let playerItem = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: playerItem)
        player?.play()
    }

    func stop() {
        player?.pause()
        player?.seek(to: .zero)
    }
}
