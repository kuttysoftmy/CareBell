import AVFoundation
import Foundation

@MainActor
public protocol SoundPlaying: AnyObject {
    var isPlaying: Bool { get }
    var currentlyPlayingSound: SoundChoice? { get }
    func soundURL(for choice: SoundChoice) -> URL?
    func play(_ choice: SoundChoice, volume: Double)
    func playLoopingAlarm(_ choice: SoundChoice, volume: Double)
    func stop()
    func updateVolume(_ volume: Double)
}

@MainActor
public final class SoundManager: NSObject, SoundPlaying, AVAudioPlayerDelegate {
    public private(set) var isPlaying: Bool = false
    public private(set) var currentlyPlayingSound: SoundChoice?
    private var player: AVAudioPlayer?

    public override init() {
        super.init()
    }

    public func soundURL(for choice: SoundChoice) -> URL? {
        if let modURL = Bundle.module.url(forResource: choice.rawValue, withExtension: "wav", subdirectory: "Sounds") {
            return modURL
        }
        if let modFlat = Bundle.module.url(forResource: choice.rawValue, withExtension: "wav") {
            return modFlat
        }
        if let mainSub = Bundle.main.url(forResource: choice.rawValue, withExtension: "wav", subdirectory: "Sounds") {
            return mainSub
        }
        return Bundle.main.url(forResource: choice.rawValue, withExtension: "wav")
    }

    public func play(_ choice: SoundChoice, volume: Double) {
        startPlayback(choice, volume: volume, loops: 0)
    }

    public func playLoopingAlarm(_ choice: SoundChoice, volume: Double) {
        startPlayback(choice, volume: volume, loops: -1)
    }

    private func startPlayback(_ choice: SoundChoice, volume: Double, loops: Int) {
        stop()
        guard let url = soundURL(for: choice) else { return }
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.volume = Float(max(0.0, min(1.0, volume)))
            p.numberOfLoops = loops
            p.delegate = self
            if p.prepareToPlay() && p.play() {
                player = p
                currentlyPlayingSound = choice
                isPlaying = true
            }
        } catch {
            player = nil
            isPlaying = false
            currentlyPlayingSound = nil
        }
    }

    public func stop() {
        player?.stop()
        player = nil
        isPlaying = false
        currentlyPlayingSound = nil
    }

    public func updateVolume(_ volume: Double) {
        player?.volume = Float(max(0.0, min(1.0, volume)))
    }

    public nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let current = self.player, ObjectIdentifier(current) == finishedID {
                self.player = nil
                self.isPlaying = false
                self.currentlyPlayingSound = nil
            }
        }
    }
}
