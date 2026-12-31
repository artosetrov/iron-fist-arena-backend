import AVFoundation

/// Manages sound effect playback for the app.
///
/// Latency pass (2026-10-15): the main thread only reads settings and
/// enqueues. Reading the WAV, creating the `AVAudioPlayer` and
/// `prepareToPlay()` all used to run on main on EVERY button touch-down
/// (a fresh player per play), which cost a few ms per tap and much more on
/// the first play of each file. They now live on a private serial queue
/// that keeps a small pool of prepared players per file, so a repeat play
/// is "rewind + play" on an already-prepared player.
@MainActor
final class SFXManager {
    static let shared = SFXManager()

    private let settings = SettingsManager.shared
    private let engine = SFXPlaybackEngine()

    /// Sounds every screen hits within the first seconds — warmed at launch
    /// so the very first tap is as fast as the hundredth.
    static let uiWarmSet: [SFX] = [
        .uiTap, .uiTapHeavy, .uiOpen, .uiClose, .uiConfirm, .uiCancel,
        .uiError, .uiToggle, .uiEquip, .uiUnequip, .uiPurchase, .uiRewardClaim,
    ]

    private init() {}

    // MARK: - Public API

    /// Play a sound effect by SFX enum case (with paired haptic feedback).
    /// If the SFX has variations, picks one at random for variety.
    /// `level` (0…1) quietens one playback: a die that barely taps the board.
    func play(_ sfx: SFX, level: Float = 1) {
        let count = sfx.variationCount
        if count > 1 {
            let pick = Int.random(in: 1...count)
            if pick == 1 {
                play(filename: sfx.filename, gain: sfx.gain * level)
            } else {
                // e.g. "hit_physical_2.caf"
                play(filename: sfx.rawValue + "_\(pick).caf", gain: sfx.gain * level)
            }
        } else {
            play(filename: sfx.filename, gain: sfx.gain * level)
        }
        // Fire paired haptic if haptics enabled
        if settings.hapticsEnabled {
            sfx.haptic?()
        }
    }

    /// Play a sound effect by filename (looks in bundle). Never blocks main.
    /// `gain` lifts a sound over the slider level; the result is capped at full volume.
    func play(filename: String, gain: Float = 1) {
        guard !settings.isMuted else { return }
        let vol = settings.sfxVolume
        guard vol > 0 else { return }
        engine.play(filename: filename, volume: min(1, vol * gain))
    }

    /// Quiet a long sound that has outlived its scene (a chase cut short by ENTER).
    func fadeOut(_ sfx: SFX, over seconds: Double = 0.25) {
        engine.fadeOut(filename: sfx.filename, over: seconds)
    }

    /// Preload SFX (and their variations) into prepared players off the
    /// main thread, so the first playback has no file I/O. For short lists:
    /// every prepared player holds an audio queue.
    func preload(_ sfxList: [SFX]) {
        engine.preload(filenames: filenames(of: sfxList))
    }

    /// Read the files into memory without preparing players. For long lists
    /// (a fight has 40+ takes): no file I/O on the hit, no audio queues held.
    func preloadData(_ sfxList: [SFX]) {
        engine.preloadData(filenames: filenames(of: sfxList))
    }

    private func filenames(of sfxList: [SFX]) -> [String] {
        var filenames: [String] = []
        for sfx in sfxList {
            for i in 1...max(1, sfx.variationCount) {
                filenames.append(i == 1 ? sfx.filename : sfx.rawValue + "_\(i).caf")
            }
        }
        return filenames
    }

    /// Warm the UI tap / confirm sounds. Called once at launch.
    func preloadUI() {
        preload(Self.uiWarmSet)
    }

    /// Clear all cached audio data.
    func clearCache() {
        engine.clear()
    }
}

// MARK: - Playback engine (off main)

/// Owns every `AVAudioPlayer` used for SFX. All state is confined to
/// `queue`, which is why the class can be `@unchecked Sendable`.
final class SFXPlaybackEngine: @unchecked Sendable {
    private let queue = DispatchQueue(label: "app.hexbound.sfx", qos: .userInteractive)
    private var dataCache: [String: Data] = [:]
    private var pools: [String: [AVAudioPlayer]] = [:]
    private var missing: Set<String> = []

    /// Overlapping copies of one sound allowed at once. A fifth rapid tap
    /// restarts the oldest copy instead of allocating more players.
    private let maxPlayersPerFile = 4

    /// Players kept across all files. Past this, idle ones are let go before
    /// a new one is made, so a long fight does not pile up audio queues.
    private let maxPooledPlayers = 24

    #if DEBUG
    /// How long a sound took from the call to its start, ms (the battle bench asks).
    nonisolated(unsafe) static var onStart: (@Sendable (Double) -> Void)?
    #endif

    func play(filename: String, volume: Float) {
        #if DEBUG
        let asked = DispatchTime.now().uptimeNanoseconds
        #endif
        queue.async { [self] in
            guard let player = dequeuePlayer(for: filename) else { return }
            player.volume = volume
            player.currentTime = 0
            let hasStarted = player.play()
            #if DEBUG
            Self.onStart?(Double(DispatchTime.now().uptimeNanoseconds - asked) / 1e6)
            #endif
            if hasStarted { return }

            // The system refused this player. Free the idle ones and try once
            // more with a fresh copy: a blow must not go silent.
            #if DEBUG
            print("[SFXManager] play() refused, retrying: \(filename)")
            #endif
            pools[filename]?.removeAll { $0 === player }
            AudioPlayerRetirement.retire([player])
            releaseIdlePlayers()
            guard let fresh = makePlayer(for: filename) else { return }
            fresh.volume = volume
            if fresh.play() {
                pools[filename, default: []].append(fresh)
            } else {
                AudioPlayerRetirement.retire([fresh])
                #if DEBUG
                print("[SFXManager] play() refused twice: \(filename)")
                #endif
            }
        }
    }

    func fadeOut(filename: String, over seconds: Double) {
        queue.async { [self] in
            // It runs out in silence; the next `play` sets the volume again.
            for player in pools[filename] ?? [] where player.isPlaying {
                player.setVolume(0, fadeDuration: seconds)
            }
        }
    }

    func preloadData(filenames: [String]) {
        queue.async { [self] in
            for filename in filenames { _ = loadData(filename) }
        }
    }

    func preload(filenames: [String]) {
        queue.async { [self] in
            for filename in filenames where (pools[filename] ?? []).isEmpty {
                if let player = makePlayer(for: filename) {
                    pools[filename] = [player]
                }
            }
        }
    }

    func clear() {
        queue.async { [self] in
            AudioPlayerRetirement.retire(pools.values.flatMap { $0 })
            pools.removeAll()
            dataCache.removeAll()
            missing.removeAll()
        }
    }

    // MARK: Queue-confined helpers

    /// "Idle" may mean "ended this very moment", so the players are retired,
    /// not dropped (see `AudioPlayerRetirement`).
    private func releaseIdlePlayers() {
        var idle: [AVAudioPlayer] = []
        for (name, pool) in pools {
            // Asked once: a player can end between two questions.
            var busy: [AVAudioPlayer] = []
            for player in pool {
                if player.isPlaying { busy.append(player) } else { idle.append(player) }
            }
            pools[name] = busy.isEmpty ? nil : busy
        }
        AudioPlayerRetirement.retire(idle)
    }

    private func dequeuePlayer(for filename: String) -> AVAudioPlayer? {
        var pool = pools[filename] ?? []
        if let idle = pool.first(where: { !$0.isPlaying }) {
            return idle
        }
        if pool.count >= maxPlayersPerFile, let oldest = pool.first {
            // Rotate so the next overflow restarts a different copy.
            pool.removeFirst()
            pool.append(oldest)
            pools[filename] = pool
            oldest.stop()
            return oldest
        }
        if pools.values.reduce(0, { $0 + $1.count }) >= maxPooledPlayers {
            releaseIdlePlayers()
        }
        guard let player = makePlayer(for: filename) else { return nil }
        pool.append(player)
        pools[filename] = pool
        return player
    }

    private func makePlayer(for filename: String) -> AVAudioPlayer? {
        guard let data = loadData(filename) else { return nil }
        guard let player = try? AVAudioPlayer(data: data) else {
            #if DEBUG
            print("[SFXManager] Failed to create player for: \(filename)")
            #endif
            return nil
        }
        player.prepareToPlay()
        return player
    }

    private func loadData(_ filename: String) -> Data? {
        if let cached = dataCache[filename] { return cached }
        guard !missing.contains(filename) else { return nil }

        let name = (filename as NSString).deletingPathExtension
        let rawExt = (filename as NSString).pathExtension
        let ext = rawExt.isEmpty ? "caf" : rawExt
        // Shipped SFX are ALAC `.caf` (lossless, ~half the size of WAV). A
        // newly dropped-in `.wav` under the same name still plays.
        let found = Bundle.main.url(forResource: name, withExtension: ext)
            ?? (ext == "caf" ? Bundle.main.url(forResource: name, withExtension: "wav") : nil)
        guard let url = found, let loaded = try? Data(contentsOf: url) else {
            #if DEBUG
            print("[SFXManager] File not found or unreadable: \(filename)")
            #endif
            missing.insert(filename)
            return nil
        }
        dataCache[filename] = loaded
        return loaded
    }
}
