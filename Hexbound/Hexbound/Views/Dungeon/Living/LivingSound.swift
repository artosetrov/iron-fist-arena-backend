@preconcurrency import AVFoundation
import UIKit

// MARK: - The sound of a living dungeon

/// Its own music in two takes that run side by side (calm and danger, the
/// scripts fade one into the other), loops that belong to places, and effects
/// with a side, a pitch and a delay: more than `AudioManager`, `AmbientManager`
/// and `SFXManager` do, so a world brings its own small engine. What plays and
/// how loud is decided by the scripts (`SND` in host.js); the player's sliders
/// come on top. While a world sounds, `AudioManager` is ducked for `.world`.
///
/// Effects are the game's own files; a world adds a few of its own.
final class LivingSound: @unchecked Sendable {
    // Everything below is touched on `queue` only.
    private let queue = DispatchQueue(label: "app.hexbound.living.sound", qos: .userInitiated)
    private let engine = AVAudioEngine()
    private let sum = AVAudioMixerNode()
    private let format: AVAudioFormat
    private let world: String
    private var voices: [Voice] = []
    private var loops: [String: Loop] = [:]
    private var decoded: [String: AVAudioPCMBuffer] = [:]
    private var pitched: [String: AVAudioPCMBuffer] = [:]
    private var missing: Set<String> = []
    private var heartbeat: AVAudioPCMBuffer?
    private var fader: DispatchSourceTimer?
    private var music: Float = 0
    private var effects: Float = 0
    private var isAwake = false
    private var isClosed = false
    private var observer: NSObjectProtocol?

    private final class Voice {
        let node = AVAudioPlayerNode()
        var busyUntil: TimeInterval = 0
    }

    private final class Loop {
        let node = AVAudioPlayerNode()
        let file: AVAudioFile
        let isMusic: Bool
        /// What brings the file to the level of the others.
        let lift: Float
        var now: Float = 0
        var goal: Float = 0
        var seconds: Double = 0.1
        var isRunning = false
        init(file: AVAudioFile, isMusic: Bool, lift: Float) {
            self.file = file
            self.isMusic = isMusic
            self.lift = lift
        }
    }

    /// Loops the game already has, and what lifts them to the level of the
    /// worlds' own (measured, 2026-12-24).
    private static let shared: [String: (file: String, lift: Float)] = [
        "drip": ("amb_cave_drip", 1.2), "wind": ("amb_wind_cave", 1.27), "crackle": ("amb_torch_crackle", 1.48),
        "forgefire": ("amb_forge_fire", 3.4), "hall": ("amb_hall_echo", 1.86), "rumble": ("amb_ominous_rumble", 2),
        "gale": ("amb_wind_heavy", 1.46), "crowd": ("amb_crowd_roar", 2.5),
    ]

    /// How the three kinds sit together, and next to the rest of the game.
    private enum Level {
        static let music: Float = 1.2, places: Float = 1.35, own: Float = 1.5, effects: Float = 1, heart: Float = 1.2
    }

    /// `world` is the folder of its art: "training-camp".
    init(world: String) {
        self.world = world
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)
            ?? AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44_100, channels: 2, interleaved: false)!
        queue.async { self.build() }
    }

    private func build() {
        let limiter = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
            componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_PeakLimiter,
            componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0
        ))
        engine.attach(sum)
        engine.attach(limiter)
        engine.connect(sum, to: limiter, format: format)
        engine.connect(limiter, to: engine.mainMixerNode, format: format)
        for _ in 0..<16 {
            let voice = Voice()
            engine.attach(voice.node)
            engine.connect(voice.node, to: sum, format: format)
            voices.append(voice)
        }
        // Headphones in or out, a call: the engine stops itself.
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
            self?.queue.async { self?.start() }
        }
    }

    // MARK: Life

    /// The player's sliders; zero for both when muted.
    func setVolumes(music: Float, effects: Float) {
        queue.async { [self] in
            self.music = music
            self.effects = effects
            loops.values.forEach(applyLevel)
        }
    }

    func wake() {
        queue.async { [self] in
            isAwake = true
            start()
        }
    }

    /// Another screen lies over the world, or the app is in the background.
    func sleep() {
        queue.async { [self] in
            isAwake = false
            voices.forEach { $0.node.stop() }
            engine.pause()
        }
    }

    func close() {
        queue.async { [self] in
            isClosed = true
            isAwake = false
            fader?.cancel()
            fader = nil
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            loops.values.forEach { $0.node.stop() }
            voices.forEach { $0.node.stop() }
            engine.stop()
            loops = [:]
            decoded = [:]
            pitched = [:]
        }
    }

    private func start() {
        guard isAwake, !isClosed else { return }
        if !engine.isRunning {
            engine.prepare()
            do {
                try engine.start()
            } catch {
                #if DEBUG
                print("[LivingSound] \(error)")
                #endif
                return
            }
        }
        // `play()` on an engine that has just stopped itself (a call, headphones out) brings
        // the app down. So the voices run all the time and an effect only lays its sound down;
        // `play()` is called here, a moment after the engine has started, and not per effect.
        for voice in voices where !voice.node.isPlaying {
            voice.node.stop()
            voice.node.play()
        }
        for loop in loops.values where loop.isRunning && !loop.node.isPlaying { loop.node.play() }
    }

    // MARK: Loops

    /// `gain` is reached little by little: `seconds` is the time constant, as in Web Audio.
    func loop(_ name: String, gain: Double, seconds: Double) {
        queue.async { [self] in
            guard !isClosed, !name.isEmpty else { return }
            // The two takes of the music start together, or the fade between them would not fit.
            if name == "theme" || name == "tension" {
                for take in ["theme", "tension"] { run(take) }
            } else if gain > 0 {
                run(name)
            }
            guard let loop = loops[name] else { return }
            loop.goal = Float(gain)
            loop.seconds = max(0.01, seconds)
            startFader()
        }
    }

    private func run(_ name: String) {
        if loops[name] == nil {
            let known = Self.shared[name]
            let found: URL? = if let known { Self.bundled(known.file) } else { own(name) }
            guard let found, let file = try? AVAudioFile(forReading: found), file.length > 8000 else {
                if missing.insert(name).inserted {
                    #if DEBUG
                    print("[LivingSound] no loop \(name)")
                    #endif
                }
                return
            }
            let loop = Loop(file: file, isMusic: name == "theme" || name == "tension", lift: known?.lift ?? 1)
            loops[name] = loop
            engine.attach(loop.node)
            engine.connect(loop.node, to: sum, format: file.processingFormat)
            loop.node.volume = 0
        }
        guard let loop = loops[name], !loop.isRunning else { return }
        loop.isRunning = true
        // Two ahead: the next one is always laid down before this one ends.
        lay(loop)
        lay(loop)
        if engine.isRunning { loop.node.play() }
    }

    /// Once round, without the silence an MP3 has at both ends.
    private func lay(_ loop: Loop) {
        let rate = loop.file.processingFormat.sampleRate
        let from = AVAudioFramePosition(0.04 * rate)
        let count = AVAudioFrameCount(max(1, Double(loop.file.length) - 0.1 * rate))
        loop.node.scheduleSegment(loop.file, startingFrame: from, frameCount: count, at: nil,
                                  completionCallbackType: .dataConsumed) { [weak self, weak loop] _ in
            self?.queue.async {
                guard let self, let loop, loop.isRunning, !self.isClosed else { return }
                self.lay(loop)
            }
        }
    }

    private func applyLevel(_ loop: Loop) {
        let level = loop.isMusic ? music * Level.music : effects * Level.places * loop.lift
        loop.node.volume = min(1, loop.now * level)
    }

    private func startFader() {
        guard fader == nil else { return }
        let step = 0.02
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: step)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            var isMoving = false
            for loop in self.loops.values where loop.now != loop.goal {
                loop.now += (loop.goal - loop.now) * Float(1 - exp(-step / loop.seconds))
                if abs(loop.now - loop.goal) < 0.002 { loop.now = loop.goal } else { isMoving = true }
                self.applyLevel(loop)
                // A place nobody hears any more stops; the music runs on in silence.
                if loop.now == 0, loop.goal == 0, !loop.isMusic {
                    loop.isRunning = false
                    loop.node.stop()
                }
            }
            if !isMoving {
                self.fader?.cancel()
                self.fader = nil
            }
        }
        fader = timer
        timer.resume()
    }

    // MARK: Effects

    func warm(_ names: [String]) {
        queue.async { [self] in
            guard !isClosed else { return }
            for name in names { _ = sound(name) }
        }
    }

    func play(_ name: String, volume: Double, pan: Double, rate: Double, delay: Double) {
        queue.asyncAfter(deadline: .now() + max(0, delay)) { [self] in
            guard isAwake, !isClosed, effects > 0, engine.isRunning, let buffer = sound(name, rate: rate) else { return }
            let level = Self.bundled(name) == nil ? Level.own : Level.effects
            sing(buffer, volume: Float(volume) * level * effects, pan: Float(pan))
        }
    }

    /// The heart of the thing below, made on the spot: two soft blows.
    func thud(force: Double, pitch: Double) {
        queue.async { [self] in
            guard isAwake, !isClosed, effects > 0, engine.isRunning else { return }
            if heartbeat == nil { heartbeat = Self.beat(format) }
            guard let heartbeat else { return }
            sing(abs(pitch - 58) < 1 ? heartbeat : Self.resample(heartbeat, speed: pitch / 58, format) ?? heartbeat,
                 volume: Float(min(1, force)) * Level.heart * effects, pan: 0)
        }
    }

    private func sing(_ buffer: AVAudioPCMBuffer, volume: Float, pan: Float) {
        let now = CACurrentMediaTime()
        // The one that has been free the longest; if all are busy, the one that ends first.
        // None of them runs when the engine has stopped: `start()` brings them back.
        guard let voice = voices.filter(\.node.isPlaying).min(by: { $0.busyUntil < $1.busyUntil }) else { return }
        voice.busyUntil = now + Double(buffer.frameLength) / format.sampleRate
        voice.node.volume = min(1, max(0, volume))
        voice.node.pan = min(1, max(-1, pan))
        voice.node.scheduleBuffer(buffer, at: nil, options: .interrupts)
    }

    /// Unpacked, two channels, 44.1 kHz, at the pitch asked for.
    private func sound(_ name: String, rate: Double = 1) -> AVAudioPCMBuffer? {
        guard !missing.contains(name) else { return nil }
        let speed = min(4, max(0.25, rate))
        let key = "\(name)@\(Int((speed * 50).rounded()))"
        if let ready = pitched[key] { return ready }
        if decoded[name] == nil {
            guard let url = Self.bundled(name) ?? own(name), let file = try? AVAudioFile(forReading: url),
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
                  (try? file.read(into: buffer)) != nil, buffer.frameLength > 0
            else {
                missing.insert(name)
                #if DEBUG
                print("[LivingSound] no sound \(name)")
                #endif
                return nil
            }
            decoded[name] = buffer
        }
        guard let source = decoded[name],
              let ready = Self.resample(source, speed: speed * source.format.sampleRate / format.sampleRate, format) else { return nil }
        // The random pitches of footsteps would pile up.
        if pitched.count > 90 { pitched = [:] }
        pitched[key] = ready
        return ready
    }

    private static func resample(_ source: AVAudioPCMBuffer, speed: Double, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let length = Int(source.frameLength), count = Int(Double(length) / speed)
        guard count > 1, let from = source.floatChannelData,
              let result = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let to = result.floatChannelData else { return nil }
        result.frameLength = AVAudioFrameCount(count)
        let step = source.stride
        for channel in 0..<2 {
            let input = from[min(channel, Int(source.format.channelCount) - 1)], output = to[channel]
            if channel == 1, source.format.channelCount == 1 {
                output.update(from: to[0], count: count)
                continue
            }
            if speed == 1, step == 1 {
                output.update(from: input, count: count)
                continue
            }
            for index in 0..<count {
                let at = Double(index) * speed, first = Int(at), next = min(first + 1, length - 1)
                let part = Float(at - Double(first))
                output[index] = input[first * step] * (1 - part) + input[next * step] * part
            }
        }
        return result
    }

    private static func beat(_ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate, count = Int(0.62 * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let channels = buffer.floatChannelData else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for index in 0..<count { channels[0][index] = 0 }
        for (start, force) in [(0.0, 0.8), (0.26, 0.5)] {
            var phase = 0.0
            for index in 0..<Int(0.34 * rate) {
                let t = Double(index) / rate, at = Int(start * rate) + index
                guard at < count else { break }
                // Falls almost an octave in a sixth of a second and fades out.
                phase += 2 * Double.pi * 58 * pow(0.52, min(1, t / 0.16)) / rate
                let level = t < 0.012 ? t / 0.012 : pow(0.001 / force, min(1, (t - 0.012) / 0.288))
                channels[0][at] += Float(sin(phase) * level * force)
            }
        }
        channels[1].update(from: channels[0], count: count)
        return buffer
    }

    // MARK: Files

    private static func bundled(_ name: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "caf") ?? Bundle.main.url(forResource: name, withExtension: "wav")
    }

    /// A world's own sounds lie in its art pack; an audio file has to be a file.
    private func own(_ name: String) -> URL? {
        let asset = "lw-\(world)-a-\(name)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(asset).appendingPathExtension("mp3")
        guard let data = NSDataAsset(name: asset)?.data else { return nil }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int
        if size == data.count { return url }
        return (try? data.write(to: url, options: .atomic)) == nil ? nil : url
    }
}
