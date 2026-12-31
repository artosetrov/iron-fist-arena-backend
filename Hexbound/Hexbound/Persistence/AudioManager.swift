@preconcurrency import AVFoundation
import UIKit

/// Where a finished one-shot `AVAudioPlayer` goes instead of being dropped.
///
/// When a sound ends, AVFoundation posts "finished" to the main thread by
/// itself, delegate or not. A player released in that same moment, from
/// another queue or by a timer set to the sound's length, leaves the message
/// addressed to freed memory: `EXC_BAD_ACCESS` in `objc_msgSend` under
/// `__NSThreadPerformPerform`. A device crash of 2026-12-24 has that stack; the
/// race is the likely cause, it was not reproduced. So the player is stopped,
/// kept long enough for the message to land, and let go on main.
enum AudioPlayerRetirement {
    private struct Box: @unchecked Sendable { let players: [AVAudioPlayer] }
    private static let grace: TimeInterval = 2

    static func retire(_ players: [AVAudioPlayer]) {
        guard !players.isEmpty else { return }
        players.forEach { $0.stop() }
        let box = Box(players: players)
        DispatchQueue.main.asyncAfter(deadline: .now() + grace) {
            withExtendedLifetime(box) {}
        }
    }
}

/// Serial queue for audio file I/O and `AVAudioSession` (de)activation —
/// work that blocks and must never run on main during a transition.
/// Serial so a deactivate queued by `stopBGM()` can't land after the
/// activate of the next `playBGM()`.
enum AudioLoadQueue {
    static let shared = DispatchQueue(label: "app.hexbound.audio.load", qos: .userInitiated)
}

@MainActor
final class AudioManager {
    static let shared = AudioManager()

    private var bgmPlayer: AVAudioPlayer?
    private let settings = SettingsManager.shared
    private var currentBGM: String?

    // MARK: - Voice (narration / dialogue over BGM)

    private var voicePlayer: AVAudioPlayer?
    private var currentVoice: String?
    private var voiceFadeTask: Task<Void, Never>?
    /// The voice that is wanted next, read and ready (`prepareVoice`).
    private var readyVoice: (name: String, player: AVAudioPlayer)?
    /// On its way to the audio server and not heard yet (`startVoice`).
    private var startingVoice: AVAudioPlayer?

    // MARK: - BGM ducking

    /// Why the music is currently pulled down. Ducking used to be one
    /// boolean owned by the voice player, which meant the first thing to
    /// finish restored the music while anything else still wanted it quiet.
    /// Held as a set instead: the music stays down until the last reason
    /// lets go, at the deepest fraction any of them asks for.
    enum BGMDuckReason: Hashable {
        /// Narration or NPC dialogue over the track.
        case voice
        /// The duel's end: the loser's card breaks. Its own reason, so the result
        /// screen's sting, which starts as this ends, keeps its duck.
        case finale
        /// The opening film carries its own music (`IntroFilmView`): silence.
        case film
        /// A living dungeon carries its own music too (`LivingSound`).
        case world
        /// A dungeon's card is up on the map: its theme plays instead (`playDungeonTheme`).
        case dungeonTheme
        /// A cinematic beat — a boss reveal, a promotion. Near silence is
        /// the point: the moment lands because the music stepped out of it.
        case ceremony
        /// A one-shot musical sting playing over the track.
        case sting
        /// A strike in the duel: the track steps back so the blow is heard.
        case blow
        /// He Who Remembers roars on the title: the theme gets out of his way.
        case roar

        var fraction: Float {
            switch self {
            case .voice: 0.45
            case .film, .world, .dungeonTheme: 0
            case .finale: 0.15
            case .ceremony: 0.06
            case .sting: 0.15
            case .blow: 0.35
            case .roar: 0.12
            }
        }
    }

    private var duckReasons: Set<BGMDuckReason> = []
    private var isBGMDucked: Bool { !duckReasons.isEmpty }
    private var duckFraction: Float {
        duckReasons.map(\.fraction).min() ?? 1.0
    }

    var isPlaying: Bool { bgmPlayer?.isPlaying ?? false }
    var isVoicePlaying: Bool { voicePlayer.map { $0.isPlaying || $0 === startingVoice } ?? false }

    private init() {
        setupAudioSession()
        listenForSilence()
    }

    // MARK: - Coming back from silence

    /// A call, Siri or an alarm stops every player, and a restart of the system's
    /// audio service kills them: nothing started them again until the player turned
    /// the sound off and on (Art, 2026-12-26).
    private func listenForSilence() {
        let center = NotificationCenter.default
        _ = center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.ended.rawValue else { return }
            MainActor.assumeIsolated { self?.resumeAfterSilence() }
        }
        _ = center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuildAfterReset() }
        }
    }

    /// The app is back on screen, or the interruption is over: wake the session,
    /// then whatever should be sounding.
    func resumeAfterSilence() {
        guard bgmPlayer != nil || AmbientManager.shared.currentZone != nil else { return }
        isSessionActive = true
        AudioLoadQueue.shared.async {
            try? AVAudioSession.sharedInstance().setActive(true)
            DispatchQueue.main.async {
                self.syncVolume()
                AmbientManager.shared.syncVolume()
            }
        }
    }

    /// Every player made before the reset is dead: load the track and the place again.
    private func rebuildAfterReset() {
        setupAudioSession()
        SFXManager.shared.clearCache()
        let track = pendingBGM ?? currentBGM
        bgmLoadGeneration += 1
        pendingBGM = nil
        bgmPlayer = nil
        currentBGM = nil
        isSessionActive = false
        if let track { playBGM(track) }
        if let dungeonId = themeDungeon {
            themePlayer = nil
            themeDungeon = nil
            playDungeonTheme(dungeonId)
        }
        if let zone = AmbientManager.shared.currentZone { AmbientManager.shared.resumeZone(zone) }
    }

    /// No scene of a fight or a dungeon is on screen any more: a duck one of them
    /// forgot must not keep the music down for good.
    func releaseSceneDucks() {
        for reason in [BGMDuckReason.world, .finale, .blow, .roar] { restoreBGM(for: reason) }
    }

    // MARK: - Audio Session

    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        } catch {
            #if DEBUG
            print("[AudioManager] Failed to set audio session: \(error)")
            #endif
        }
    }

    // MARK: - BGM

    /// Track whose player is being created on `AudioLoadQueue`.
    private var pendingBGM: String?
    /// Bumped by every play/stop so a slow load can't start a stale track.
    private var bgmLoadGeneration = 0
    /// `setActive(true)` is a blocking IPC to the audio server. It is done
    /// once per activation, off main, instead of on every track change.
    private var isSessionActive = false

    /// Latency pass (2026-10-15): this used to call `setActive(true)`,
    /// `AVAudioPlayer(contentsOf: mp3)` and `prepareToPlay()` synchronously
    /// on main — from `onAppear` of most screens, i.e. during the push
    /// animation. The load now happens on `AudioLoadQueue`; the swap to the
    /// new track happens back on main when it is ready (typically < 50 ms).
    func playBGM(_ filename: String) {
        // Don't reload if same track already loaded (or loading)
        if currentBGM == filename, bgmPlayer != nil {
            // Back to the track that is still playing while another one was
            // loading: cancel that load, keep this one going.
            if pendingBGM != nil {
                bgmLoadGeneration += 1
                pendingBGM = nil
            }
            syncVolume()
            return
        }
        if pendingBGM == filename { return }

        let name = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension.isEmpty ? "mp3" : (filename as NSString).pathExtension

        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else {
            #if DEBUG
            print("[AudioManager] BGM file not found: \(filename)")
            #endif
            return
        }

        bgmLoadGeneration += 1
        let generation = bgmLoadGeneration
        pendingBGM = filename
        let needsActivation = !isSessionActive
        isSessionActive = true

        AudioLoadQueue.shared.async {
            if needsActivation {
                // Activate audio session only when actually playing
                try? AVAudioSession.sharedInstance().setActive(true)
            }
            let player: AVAudioPlayer?
            do {
                let created = try AVAudioPlayer(contentsOf: url)
                created.numberOfLoops = -1
                created.prepareToPlay()
                player = created
            } catch {
                #if DEBUG
                print("[AudioManager] Failed to load BGM: \(error)")
                #endif
                player = nil
            }
            DispatchQueue.main.async {
                self.finishBGMLoad(player, filename: filename, generation: generation)
            }
        }
    }

    private func finishBGMLoad(_ player: AVAudioPlayer?, filename: String, generation: Int) {
        guard generation == bgmLoadGeneration else { return } // superseded
        pendingBGM = nil
        guard let player else { return }

        bgmPlayer?.stop()
        let baseVol = effectiveVolume
        player.volume = isBGMDucked ? baseVol * duckFraction : baseVol
        bgmPlayer = player
        currentBGM = filename

        if baseVol > 0 { start(player) }
    }

    /// `play()` talks to the audio server and held the main thread for ~20 ms
    /// in the middle of the city's first frames (tech audit 2026-12-22, T1).
    private func start(_ player: AVAudioPlayer) {
        AudioLoadQueue.shared.async {
            player.play()
            DispatchQueue.main.async {
                // Stopped, replaced or muted while it was starting.
                if self.bgmPlayer !== player {
                    player.stop()
                } else if self.effectiveVolume <= 0 {
                    player.pause()
                }
            }
        }
    }

    func stopBGM() {
        bgmLoadGeneration += 1
        pendingBGM = nil
        bgmPlayer?.stop()
        bgmPlayer = nil
        currentBGM = nil
        playDungeonTheme(nil)
        // No track left to duck, so no reason outlives it.
        duckReasons.removeAll()
        stopVoice(fadeOut: false)
        isSessionActive = false
        AudioLoadQueue.shared.async {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// Call this whenever bgmVolume or isMuted changes in settings.
    func syncVolume() {
        // The voice first: a line can be spoken with no music on.
        voicePlayer?.volume = settings.isMuted ? 0 : settings.voiceVolume
        if let theme = themePlayer {
            theme.volume = themeVolume
            if effectiveVolume <= 0 {
                theme.pause()
            } else if !theme.isPlaying {
                theme.play()
            }
        }
        guard let player = bgmPlayer else { return }
        let baseVol = effectiveVolume
        let vol = isBGMDucked ? baseVol * duckFraction : baseVol
        player.volume = vol
        if baseVol > 0 {
            if !player.isPlaying { player.play() }
        } else {
            player.pause()
        }
    }

    /// Returns 0 if muted, otherwise bgmVolume
    private var effectiveVolume: Float {
        settings.isMuted ? 0 : settings.bgmVolume
    }

    // MARK: - A dungeon's theme over the map

    private var themePlayer: AVAudioPlayer?
    /// Whose theme plays, or is being loaded.
    private var themeDungeon: String?
    /// Bumped by every change, so a slow load can't start a theme nobody wants any more.
    private var themeGeneration = 0
    private static let themeFade: TimeInterval = 0.6
    /// The themes are 1 to 3 dB quieter than the map's track; the same lift as in `LivingSound`.
    private static let themeGain: Float = 1.2

    /// Every reason to be quiet but its own: a voice over the card hushes the theme too.
    private var themeVolume: Float {
        let duck = duckReasons.subtracting([.dungeonTheme]).map(\.fraction).min() ?? 1
        return min(1, effectiveVolume * Self.themeGain) * duck
    }

    /// The music of a dungeon whose card is up on the map (Art, 2026-12-30). The
    /// map's track runs on in silence and is back where it was with `nil`. A
    /// dungeon without a theme leaves the map's music alone.
    func playDungeonTheme(_ dungeonId: String?) {
        guard themeDungeon != dungeonId else { return }
        themeDungeon = dungeonId
        themeGeneration += 1
        guard let dungeonId else { return endTheme() }
        let generation = themeGeneration
        let asset = "lw-\(LivingWorlds.art(of: dungeonId))-a-theme"
        let isAudible = effectiveVolume > 0
        let needsActivation = isAudible && !isSessionActive
        if needsActivation { isSessionActive = true }
        AudioLoadQueue.shared.async {
            if needsActivation { try? AVAudioSession.sharedInstance().setActive(true) }
            let player = NSDataAsset(name: asset).flatMap { try? AVAudioPlayer(data: $0.data) }
            player?.numberOfLoops = -1
            player?.volume = 0
            player?.prepareToPlay()
            if isAudible { player?.play() }
            DispatchQueue.main.async {
                self.finishThemeLoad(player, generation: generation)
            }
        }
    }

    private func finishThemeLoad(_ player: AVAudioPlayer?, generation: Int) {
        guard generation == themeGeneration, let player else {
            if let player { AudioPlayerRetirement.retire([player]) }
            if generation == themeGeneration { endTheme() }
            return
        }
        // From one dungeon's card to another's: the two cross.
        fadeOutTheme()
        themePlayer = player
        duckBGM(for: .dungeonTheme)
        // The sliders may have moved while it was loading.
        if effectiveVolume <= 0 {
            player.pause()
        } else if !player.isPlaying {
            player.play()
        }
        player.setVolume(themeVolume, fadeDuration: Self.themeFade)
    }

    private func endTheme() {
        fadeOutTheme()
        restoreBGM(for: .dungeonTheme)
    }

    private func fadeOutTheme() {
        guard let player = themePlayer else { return }
        themePlayer = nil
        player.setVolume(0, fadeDuration: Self.themeFade)
        // Holds the player until it is silent: a cut mid-note clicks.
        Task {
            try? await Task.sleep(for: .seconds(Self.themeFade))
            AudioPlayerRetirement.retire([player])
        }
    }

    // MARK: - Voice

    /// Play a narration/voice track on top of BGM. Automatically ducks BGM while playing.
    /// - Parameters:
    ///   - filename: Bundle resource filename (with or without extension; defaults to mp3)
    ///   - onFinish: Called on main actor when playback completes naturally (not on stop).
    func playVoice(_ filename: String, onFinish: (@MainActor @Sendable () -> Void)? = nil) {
        // Don't restart same voice track if already playing. One that is fading out
        // is on its way to silence: asked for again, it has to start again.
        if currentVoice == filename, voiceFadeTask == nil, isVoicePlaying { return }

        stopVoice(fadeOut: false)

        guard !settings.isMuted else {
            // Still fire completion so flow continues
            onFinish?()
            return
        }

        guard let url = Self.voiceURL(filename) else {
            #if DEBUG
            print("[AudioManager] Voice file not found: \(filename)")
            #endif
            onFinish?()
            return
        }

        do {
            if !isSessionActive {
                isSessionActive = true
                // Through the queue so it orders after any pending
                // deactivate from `stopBGM()`. Voice lines are rare, so the
                // short synchronous wait here is acceptable.
                AudioLoadQueue.shared.sync {
                    try? AVAudioSession.sharedInstance().setActive(true)
                }
            }
            let player = try takeReadyVoice(filename) ?? AVAudioPlayer(contentsOf: url)
            // Speech has its own level; BGM is ducked underneath it
            player.volume = settings.voiceVolume
            player.numberOfLoops = 0
            voicePlayer = player
            currentVoice = filename
            duckBGM(for: .voice)
            startVoice(player, onFinish: onFinish)
        } catch {
            #if DEBUG
            print("[AudioManager] Failed to load voice: \(error)")
            #endif
            onFinish?()
        }
    }

    /// `play()` waits for the audio server, some 20 ms: a hero's shout comes with a blow, and on the main
    /// thread it took the blow's frame.
    private func startVoice(_ player: AVAudioPlayer, onFinish: (@MainActor @Sendable () -> Void)?) {
        startingVoice = player
        AudioLoadQueue.shared.async {
            if !player.play() {
                // The session was taken away while we thought it was ours: take it back, once.
                try? AVAudioSession.sharedInstance().setActive(true)
                if !player.play() {
                    #if DEBUG
                    print("[AudioManager] Voice would not start: \(player.url?.lastPathComponent ?? "")")
                    #endif
                }
            }
            DispatchQueue.main.async { self.voiceStarted(player, onFinish: onFinish) }
        }
    }

    private func voiceStarted(_ player: AVAudioPlayer, onFinish: (@MainActor @Sendable () -> Void)?) {
        if startingVoice === player { startingVoice = nil }
        // Stopped or replaced while it was starting.
        guard voicePlayer === player else { return player.stop() }
        // Always un-duck BGM when the line ends naturally — previously this
        // only happened when a completion handler was passed, so a voice
        // played without one left the music quiet until the next stop.
        let duration = player.duration
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(duration))
            // Only if this exact player is still the active track
            if self.voicePlayer === player {
                self.restoreBGM(for: .voice)
                self.currentVoice = nil
                self.voicePlayer = nil
                AudioPlayerRetirement.retire([player])
                onFinish?()
            }
        }
    }

    /// "NPC/npc_merchant_ab12cd34.m4a" → subdirectory "NPC" (folder reference).
    private static func voiceURL(_ filename: String) -> URL? {
        let path = filename as NSString
        let dir = path.deletingLastPathComponent
        let name = (path.lastPathComponent as NSString).deletingPathExtension
        let ext = path.pathExtension.isEmpty ? "mp3" : path.pathExtension
        return Bundle.main.url(forResource: name, withExtension: ext, subdirectory: dir.isEmpty ? nil : dir)
    }

    /// Reads a voice and makes its player off the main thread, for a line that must come with a blow
    /// and not cost it a frame. One at a time: the next takes the place of one never played.
    func prepareVoice(_ filename: String) {
        guard readyVoice?.name != filename, let url = Self.voiceURL(filename) else { return }
        AudioLoadQueue.shared.async {
            let player = try? AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            DispatchQueue.main.async {
                guard let player else { return }
                if let old = self.readyVoice { AudioPlayerRetirement.retire([old.player]) }
                self.readyVoice = (filename, player)
            }
        }
    }

    private func takeReadyVoice(_ filename: String) -> AVAudioPlayer? {
        guard let ready = readyVoice, ready.name == filename else { return nil }
        readyVoice = nil
        return ready.player
    }

    /// Stop voice playback. If `fadeOut` is true, fades over 200ms.
    func stopVoice(fadeOut: Bool = false) {
        voiceFadeTask?.cancel()
        voiceFadeTask = nil
        guard let player = voicePlayer else {
            restoreBGM(for: .voice)
            currentVoice = nil
            return
        }

        if fadeOut && player.isPlaying {
            let startVol = player.volume
            voiceFadeTask = Task { @MainActor in
                let steps = 8
                let stepDuration: UInt64 = 25_000_000 // 25ms
                for i in 1...steps {
                    guard !Task.isCancelled else { return }
                    let frac = Float(steps - i) / Float(steps)
                    player.volume = startVol * frac
                    try? await Task.sleep(nanoseconds: stepDuration)
                }
                // Cancelled on the last step: the next voice is already on the player.
                guard !Task.isCancelled else { return }
                self.voiceFadeTask = nil
                AudioPlayerRetirement.retire([player])
                self.voicePlayer = nil
                self.currentVoice = nil
                self.restoreBGM(for: .voice)
            }
        } else {
            AudioPlayerRetirement.retire([player])
            voicePlayer = nil
            currentVoice = nil
            restoreBGM(for: .voice)
        }
    }

    // MARK: - Narration (a downloaded recording: a page of the Book)

    /// The narration on the voice player, and whether its listener paused it.
    private var narration: UUID?
    private var isNarrationPaused = false

    /// Play a sound file from disk as a voice, with pause. Takes the voice over from
    /// whoever is talking, and any later voice takes it over in turn; `onEnd` is called
    /// once in every case. The player asked for it, so the NPC switch does not apply.
    /// Returns false when the file cannot be played; `onEnd` is not called then.
    func playNarration(_ file: URL, id: UUID, onEnd: @escaping @MainActor @Sendable () -> Void) -> Bool {
        guard let player = try? AVAudioPlayer(contentsOf: file) else { return false }
        stopVoice(fadeOut: false)
        if !isSessionActive {
            isSessionActive = true
            AudioLoadQueue.shared.sync {
                try? AVAudioSession.sharedInstance().setActive(true)
            }
        }
        player.volume = settings.voiceVolume
        guard player.play() else { return false }
        voicePlayer = player
        currentVoice = id.uuidString
        narration = id
        isNarrationPaused = false
        duckBGM(for: .voice)

        // Asked, not timed: a pause moves the end. A call or an alarm stops the
        // player as well, and that ends the narration too.
        Task { @MainActor in
            while self.voicePlayer === player, player.isPlaying || self.isNarrationPaused {
                try? await Task.sleep(for: .milliseconds(250))
            }
            if self.voicePlayer === player { self.stopVoice() }
            if self.narration == id { self.narration = nil }
            onEnd()
        }
        return true
    }

    func pauseNarration(_ id: UUID) {
        guard narration == id, currentVoice == id.uuidString else { return }
        isNarrationPaused = true
        voicePlayer?.pause()
        restoreBGM(for: .voice)
    }

    func resumeNarration(_ id: UUID) {
        guard narration == id, currentVoice == id.uuidString else { return }
        duckBGM(for: .voice)
        voicePlayer?.play()
        isNarrationPaused = false
    }

    /// Stops this narration only: a page that closes must not cut off the next voice.
    func stopNarration(_ id: UUID) {
        guard narration == id, currentVoice == id.uuidString else { return }
        stopVoice(fadeOut: true)
    }

    // MARK: - Stings (one-shot music over the track)

    private var stingPlayer: AVAudioPlayer?

    /// Play a short musical sting over the running track, ducking it for the
    /// duration. Not SFX: a fanfare is music and belongs at `bgmVolume`, not
    /// at the effects slider.
    ///
    /// `victory-fanfare.mp3` and `defeat-sting.mp3` were generated for the
    /// result screen (M4 and M5 in SOUND_CATALOG.md), shipped in the bundle,
    /// and then referenced by nothing for months. This is how they play.
    ///
    /// `offset` starts it further in, for a scene the player skipped ahead.
    func playSting(_ filename: String, from offset: TimeInterval = 0) {
        guard !settings.isMuted, settings.bgmVolume > 0 else { return }

        let path = filename as NSString
        let name = path.deletingPathExtension
        let ext = path.pathExtension.isEmpty ? "mp3" : path.pathExtension
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else {
            #if DEBUG
            print("[AudioManager] Sting not found: \(filename)")
            #endif
            return
        }

        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        stopSting(fade: 0.15)
        stingPlayer = player
        player.volume = settings.bgmVolume
        player.currentTime = offset
        player.prepareToPlay()
        player.play()

        duckBGM(for: .sting)
        // Released on a timer rather than a delegate: AVAudioPlayerDelegate
        // would need a non-isolated shim here, and the sting's length is
        // known the moment it starts.
        let seconds = player.duration - offset
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, self.stingPlayer === player else { return }
            self.stingPlayer = nil
            AudioPlayerRetirement.retire([player])
            self.restoreBGM(for: .sting)
        }
    }

    // MARK: - One win, one fanfare

    /// When the victory emblem last blew its horn (`DuelFinaleOverlay`).
    private var victoryHornAt: Date?
    /// How long after the horn a card that opens still belongs to the same win.
    private static let victoryHornReach: TimeInterval = 45

    /// The emblem's horn is the sound of a won fight on the table. Say so as it starts.
    func victoryHornSounded() { victoryHornAt = Date() }

    /// True while the win the horn was for is still on screen. The cards that
    /// open after it (the arena's result, a boss's spoils) used to play the old
    /// fanfare and the musical sting over the same win: three brass pieces for
    /// one victory, two of them with nothing new on screen (Art, 2026-12-26:
    /// "trumpets where nothing is happening").
    var victoryHasJustSounded: Bool {
        victoryHornAt.map { Date().timeIntervalSince($0) < Self.victoryHornReach } ?? false
    }

    /// The fanfare of a card that opens after a win. Silent when the emblem's
    /// horn has only just sounded for it; it plays where a fight ended without
    /// the emblem.
    func playVictorySting() {
        guard !victoryHasJustSounded else { return }
        playSting("victory-fanfare.mp3")
    }

    // MARK: - One loss, one knell

    /// When the defeat emblem last sounded its knell (`DuelFinaleOverlay`).
    private var defeatKnellAt: Date?

    /// The emblem's knell is the sound of a lost fight on the table. Say so as it starts.
    func defeatKnellSounded() { defeatKnellAt = Date() }

    /// True while the loss the knell was for is still on screen: the card that opens
    /// after the coffin's lid says nothing over it. The same rule as for a win.
    var defeatHasJustSounded: Bool {
        defeatKnellAt.map { Date().timeIntervalSince($0) < Self.victoryHornReach } ?? false
    }

    /// Fades the running sting out and lets the track back up.
    func stopSting(fade: TimeInterval = 0.6) {
        guard let player = stingPlayer else { return }
        stingPlayer = nil
        player.setVolume(0, fadeDuration: fade)
        restoreBGM(for: .sting)
        // Holds the player until it is silent: a cut mid-note clicks.
        Task {
            try? await Task.sleep(for: .seconds(fade))
            AudioPlayerRetirement.retire([player])
        }
    }

    /// Pull the music down for `reason`, and keep it down until that same
    /// reason is released. Calling twice for one reason is a no-op.
    func duckBGM(for reason: BGMDuckReason) {
        guard duckReasons.insert(reason).inserted else { return }
        applyDuck(fadeDuration: reason == .ceremony ? 0.5 : reason == .dungeonTheme ? Self.themeFade : reason == .blow ? 0.1 : 0.25)
    }

    /// Release one reason. The music comes back only once none are left.
    func restoreBGM(for reason: BGMDuckReason) {
        guard duckReasons.remove(reason) != nil else { return }
        applyDuck(fadeDuration: reason == .ceremony ? 0.8 : reason == .dungeonTheme ? Self.themeFade : 0.25)
    }

    private func applyDuck(fadeDuration: TimeInterval) {
        themePlayer?.setVolume(themeVolume, fadeDuration: fadeDuration)
        guard let player = bgmPlayer else { return }
        let target = isBGMDucked ? effectiveVolume * duckFraction : effectiveVolume
        player.setVolume(target, fadeDuration: fadeDuration)
    }
}
