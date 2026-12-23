import AVFoundation
import Desk

/// Plays the game's sounds over whatever else is playing, and stays quiet when the device is silenced.
@MainActor
final class Sounds {
    private var players: [Cue: AVAudioPlayer] = [:]

    func play(_ cue: Cue) {
        #if os(iOS)
            if players.isEmpty { try? AVAudioSession.sharedInstance().setCategory(.ambient) }
        #endif
        if players[cue] == nil { players[cue] = try? AVAudioPlayer(data: Tones.wave(for: cue)) }
        players[cue]?.currentTime = 0
        players[cue]?.play()
    }
}
