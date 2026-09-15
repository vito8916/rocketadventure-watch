import AVFAudio
import OSLog

/// Owns the players so short SwiftUI redraws never restart songs or allocate sounds.
@MainActor
final class GameAudio {
    enum Track: String {
        case welcome = "welcome-song"
        case candy = "level-1-song"
        case frozen = "level-2-song"
        case magma = "level-3-song"

        static func forRoute(_ route: MissionRoute) -> Track {
            switch route {
            case .candy: .candy
            case .frozen: .frozen
            case .magma: .magma
            }
        }
        var fileExtension: String {
            switch self {
            case .welcome, .frozen: "mp3"
            case .candy, .magma: "wav"
            }
        }
    }
    enum Effect: String { case fire = "fire-sound", impact, explosion, shield, upgrade, confirm }
    private let logger = Logger(subsystem: "flatsqr.RocketAdventureWatch", category: "Audio")
    private var music: AVAudioPlayer?
    private var effects: [Effect: AVAudioPlayer] = [:]
    private var currentTrack: Track?
    private var sessionActive = false
    private var effectsAllowed = false
    private var effectVolume: Float = 0.65

    func update(track: Track, musicEnabled: Bool, effectsEnabled: Bool,
                musicVolume: Double, effectVolume: Double, audible: Bool) {
        effectsAllowed = effectsEnabled && audible
        self.effectVolume = Float(max(0, min(1, effectVolume)))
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
            if !effectsAllowed { effects.values.forEach { $0.stop() } }
            effects.values.forEach { $0.volume = self.effectVolume }
            guard musicEnabled else { music?.pause(); return }
            if currentTrack != track || music == nil {
                music?.stop()
                music = nil
                music = try makePlayer(name: track.rawValue, extension: track.fileExtension)
                music?.numberOfLoops = -1
                currentTrack = track
            }
            music?.volume = Float(max(0, min(1, musicVolume)))
            if music?.isPlaying == false { music?.play() }
        } catch {
            logger.error("Unable to prepare game audio: \(error.localizedDescription, privacy: .public)")
        }
    }

    func play(_ effect: Effect) {
        guard sessionActive, effectsAllowed else { return }
        do {
            let player: AVAudioPlayer
            if let cached = effects[effect] {
                player = cached
            } else {
                player = try makePlayer(name: effect.rawValue, extension: effect == .fire ? "mp3" : "wav")
                effects[effect] = player
            }
            player.volume = effectVolume
            player.currentTime = 0
            player.play()
        } catch {
            logger.error("Unable to play \(effect.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    func suspend() {
        effectsAllowed = false
        music?.pause()
        effects.values.forEach { $0.stop() }
        guard sessionActive else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            logger.error("Unable to deactivate audio: \(error.localizedDescription, privacy: .public)")
        }
        sessionActive = false
    }

    func restartJourney(for route: MissionRoute) {
        if currentTrack == .forRoute(route) { music?.currentTime = 0 }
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
