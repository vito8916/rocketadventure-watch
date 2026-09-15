import AVFAudio
import OSLog

/// Owns the players so short SwiftUI redraws never restart songs or allocate sounds.
@MainActor
final class GameAudio {
    enum Track: String { case welcome = "welcome-song", journey = "level-1-song" }
    private let logger = Logger(subsystem: "flatsqr.RocketAdventureWatch", category: "Audio")
    private var music: AVAudioPlayer?
    private var fire: AVAudioPlayer?
    private var currentTrack: Track?
    private var sessionActive = false
    private var effectsAllowed = false

    func update(track: Track, musicEnabled: Bool, effectsEnabled: Bool, audible: Bool) {
        effectsAllowed = effectsEnabled && audible && track == .journey
        guard audible && (musicEnabled || effectsAllowed) else {
            suspend()
            return
        }
        do {
            if !sessionActive {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
                try session.setActive(true)
                sessionActive = true
            }
            if !effectsAllowed { fire?.stop() }
            if effectsAllowed && fire == nil {
                fire = try makePlayer(name: "fire-sound", extension: "mp3")
                fire?.volume = 0.65
            }
            guard musicEnabled else { music?.pause(); return }
            if currentTrack != track || music == nil {
                music?.stop()
                music = nil
                music = try makePlayer(name: track.rawValue, extension: track == .welcome ? "mp3" : "wav")
                music?.numberOfLoops = -1
                music?.volume = 0.35
                currentTrack = track
            }
            if music?.isPlaying == false { music?.play() }
        } catch {
            logger.error("Unable to prepare game audio: \(error.localizedDescription, privacy: .public)")
        }
    }

    func playFire() {
        guard sessionActive, effectsAllowed, let fire else { return }
        fire.currentTime = 0
        fire.play()
    }

    func suspend() {
        effectsAllowed = false
        music?.pause()
        fire?.stop()
        guard sessionActive else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            logger.error("Unable to deactivate audio: \(error.localizedDescription, privacy: .public)")
        }
        sessionActive = false
    }

    func restartJourney() {
        if currentTrack == .journey { music?.currentTime = 0 }
    }

    private func makePlayer(name: String, extension suffix: String) throws -> AVAudioPlayer {
        // Xcode's synchronized resource group copies audio into the bundle root.
        guard let url = Bundle.main.url(forResource: name, withExtension: suffix) else {
            throw NSError(domain: "GameAudio", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing bundled audio: \(name).\(suffix)"])
        }
        let player = try AVAudioPlayer(contentsOf: url)
        player.prepareToPlay()
        return player
    }
}
