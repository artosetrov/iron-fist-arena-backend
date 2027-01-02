import AVFoundation
import Foundation

/// Voice-over for NPC speech (tutorial guide, merchant, arena master, Finch,
/// Lady Fortuna, contextual hints…).
///
/// Lines are pre-generated and shipped in the bundle under `NPC/` (a folder
/// reference). `NPC/npc_voice_manifest.json` maps a *normalized* line text to
/// the audio file name, so any view that already shows NPC text can voice it
/// with `NPCVoice.shared.speak(text)` — no per-screen line ids to keep in sync.
///
/// Normalization = lowercase ASCII letters and digits only. It must match
/// `scripts/npc_voice/build_catalog.py`, which produced the manifest.
/// A line with no recording (new copy, server text) is simply silent.
/// What heroes shout in a duel is listed beside it, in `hero_shouts_manifest.json`
/// (`scripts/npc_voice/hero_shouts.py`): the voice's name stands before the line.
///
/// Playback goes through `AudioManager.playVoice`, so BGM is ducked while the
/// NPC talks and the existing mute switch applies.
@MainActor
final class NPCVoice {
    static let shared = NPCVoice()

    private let settings = SettingsManager.shared
    private lazy var manifest: [String: String] = Self.loadManifest()
    /// Key of the line currently voiced — lets `stop(_:)` ignore a stale
    /// onDisappear from the widget that is being replaced.
    private var currentKey: String?
    /// Lines that should be voiced once per app launch (persistent banners).
    private var spokenThisLaunch: Set<String> = []
    /// What `prepare` has asked for last.
    private var coming: (file: String, track: Task<VoiceTrack?, Never>)?

    private init() {}

    // MARK: - Public API

    /// Voice `text` if a recording exists. Re-calling with the line that is
    /// already playing is a no-op; a different line interrupts the current one.
    func speak(_ text: String) {
        speak([text])
    }

    /// The same line in another language: `text` stays the English one.
    func speak(_ text: String, in language: GameLanguage) {
        start([Self.key(text, in: language)])
    }

    /// Several recordings, one after another, as one line. For copy with
    /// numbers in it: the screen shows them, the voice says the parts it has.
    func speak(_ parts: [String]) {
        speak(parts, in: .en)
    }

    func speak(_ parts: [String], in language: GameLanguage) {
        start(parts.map { Self.key($0, in: language) })
    }

    /// These words will be wanted in a moment: their player is made and their `track` read off the
    /// main thread, so that `speak` costs the picture no frame.
    func prepare(_ parts: [String], in language: GameLanguage) {
        guard let file = parts.compactMap({ manifest[Self.key($0, in: language)] }).first else { return }
        if coming?.file != file { coming = (file, Self.read(file)) }
        guard settings.npcVoiceEnabled, !settings.isMuted else { return }
        AudioManager.shared.prepareVoice("NPC/\(file)")
    }

    /// How loud the recording is from moment to moment, played or not; nil for a line without one.
    func track(of parts: [String], in language: GameLanguage) async -> VoiceTrack? {
        guard let file = parts.compactMap({ manifest[Self.key($0, in: language)] }).first else { return nil }
        if let coming, coming.file == file { return await coming.track.value }
        return await Self.read(file).value
    }

    private static func read(_ file: String) -> Task<VoiceTrack?, Never> {
        let name = file as NSString
        let url = Bundle.main.url(forResource: name.deletingPathExtension, withExtension: name.pathExtension, subdirectory: "NPC")
        return Task.detached(priority: .userInitiated) { url.flatMap { VoiceTrack(reading: $0) } }
    }

    private func start(_ wanted: [String]) {
        guard settings.npcVoiceEnabled, !settings.isMuted else { return }
        let keys = wanted.filter { manifest[$0] != nil }
        guard !keys.isEmpty else { return }
        let line = keys.joined()
        if currentKey == line, AudioManager.shared.isVoicePlaying { return }
        currentKey = line
        play(keys[...], of: line)
    }

    private func play(_ keys: ArraySlice<String>, of line: String) {
        guard let key = keys.first, let file = manifest[key] else {
            currentKey = nil
            return
        }
        AudioManager.shared.playVoice("NPC/\(file)") { [weak self] in
            // Another line took over while this one was playing.
            guard let self, self.currentKey == line else { return }
            self.play(keys.dropFirst(), of: line)
        }
    }

    /// Voice `text` only the first time it appears this launch — for banners
    /// that stay on screen and re-render (e.g. the tutorial quest banner).
    ///
    /// Silent while the guided tutorial runs: the guide does the talking, and a
    /// shopkeeper's greeting would cut it off.
    func speakOnce(_ text: String, in language: GameLanguage = .en) {
        guard !GuideManager.shared.isRunning else { return }
        let key = Self.normalize(text)
        guard !spokenThisLaunch.contains(key) else { return }
        spokenThisLaunch.insert(key)
        speak(text, in: language)
    }

    /// Stop the NPC line — but only if it is `text` (or any line when nil).
    /// Widgets call this from `onDisappear`; during a crossfade the old
    /// widget disappears after the new one started talking, and must not
    /// cut it off.
    func stop(_ text: String? = nil) {
        guard let current = currentKey else { return }
        if let text, !GameLanguage.allCases.contains(where: { Self.key(text, in: $0) == current }) { return }
        currentKey = nil
        AudioManager.shared.stopVoice(fadeOut: true)
    }

    /// How long the recording of these parts lasts, if it is what is being said right now;
    /// nil for a silent line. The bubble types in its time (`NPCTyping`).
    func seconds(ofPlaying parts: [String], in language: GameLanguage = .en) async -> Double? {
        let keys = parts.map { Self.key($0, in: language) }.filter { manifest[$0] != nil }
        guard !keys.isEmpty, currentKey == keys.joined() else { return nil }
        let files = keys.compactMap { manifest[$0] }.compactMap { file -> URL? in
            let name = file as NSString
            return Bundle.main.url(forResource: name.deletingPathExtension, withExtension: name.pathExtension, subdirectory: "NPC")
        }
        // Read off the main thread: opening a file is not for a tap.
        let total = await Task.detached(priority: .userInitiated) {
            files.reduce(0.0) { sum, url in
                guard let file = try? AVAudioFile(forReading: url), file.processingFormat.sampleRate > 0 else { return sum }
                return sum + Double(file.length) / file.processingFormat.sampleRate
            }
        }.value
        return total > 0 ? total : nil
    }

    /// Stop the line `speak(_: [String])` started, unless another took over.
    func stop(parts: [String], in language: GameLanguage = .en) {
        let line = parts.map { Self.key($0, in: language) }.filter { manifest[$0] != nil }.joined()
        guard !line.isEmpty, currentKey == line else { return }
        stop()
    }

    /// Who voices `text` — read from the recording name (`npc_<speaker>_<hash>`),
    /// so the face on screen always matches the voice. nil for silent lines.
    func speaker(for text: String) -> NPCSpeaker? {
        guard let file = manifest[Self.normalize(text)] else { return nil }
        let parts = file.split(separator: "_")
        guard parts.count >= 3, parts[0] == "npc" else { return nil }
        return NPCSpeaker(rawValue: String(parts[1]))
    }

    // MARK: - Internals

    /// Where a recording is filed. A translated one goes under the English line, so
    /// the letters the normalization drops (all of Cyrillic) do not matter.
    nonisolated static func key(_ text: String, in language: GameLanguage) -> String {
        language == .en ? normalize(text) : "\(language.rawValue):\(normalize(text))"
    }

    nonisolated static func normalize(_ text: String) -> String {
        // Built scalar by scalar rather than filter().map(Character.init):
        // filtering a UnicodeScalarView yields [Unicode.Scalar], and the
        // unapplied `Character.init` over that array does not resolve — the
        // compiler gives up on the surrounding String(...) and suggests
        // String(describing:), which would have stringified the array.
        var kept = String.UnicodeScalarView()
        for scalar in text.lowercased().unicodeScalars
        where scalar.isASCII && CharacterSet.alphanumerics.contains(scalar) {
            kept.append(scalar)
        }
        return String(kept)
    }

    private static func loadManifest() -> [String: String] {
        ["npc_voice_manifest", "hero_shouts_manifest"].reduce(into: [:]) { lines, name in
            guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "NPC"),
                  let data = try? Data(contentsOf: url),
                  let map = try? JSONDecoder().decode([String: String].self, from: data) else {
                #if DEBUG
                print("[NPCVoice] \(name) is missing: its lines will be silent")
                #endif
                return
            }
            lines.merge(map) { first, _ in first }
        }
    }
}

// MARK: - How loud it is

/// How loud a voice is from moment to moment: what stands in a shout's bubble and the face of the
/// one who shouts shake with it (`HeroCryBubble.swift`).
struct VoiceTrack: Equatable, Sendable {
    /// Levels a second.
    static let rate = 30.0

    let seconds: Double
    /// 0…1; his loud moments are 1.
    let levels: [Double]

    init(seconds: Double, levels: [Double]) {
        self.seconds = seconds
        self.levels = levels
    }

    /// Reads the whole recording: not on the main thread.
    init?(reading url: URL) {
        guard let file = try? AVAudioFile(forReading: url), file.length > 0,
              let sound = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: sound)) != nil, let samples = sound.floatChannelData?[0] else { return nil }
        let count = Int(sound.frameLength), rate = file.processingFormat.sampleRate, step = Int(rate / Self.rate)
        guard step > 0, count >= step else { return nil }
        let loudness = (0..<count / step).map { index -> Double in
            var sum: Float = 0
            for place in index * step..<(index + 1) * step { sum += samples[place] * samples[place] }
            return Double((sum / Float(step)).squareRoot())
        }
        // Against his loud moments, not against one lucky peak.
        let loud = loudness.sorted()[(loudness.count - 1) * 92 / 100]
        guard loud > 0 else { return nil }
        self.init(seconds: Double(count) / rate, levels: loudness.map { pow(min(1, $0 / loud), 1.3) })
    }

    func level(at time: Double) -> Double {
        let place = time * Self.rate
        guard place >= 0, place < Double(levels.count - 1) else { return 0 }
        let index = Int(place)
        return levels[index] + (levels[index + 1] - levels[index]) * (place - Double(index))
    }
}

// MARK: - Cast

/// One NPC per voice. `rawValue` is the speaker slug used by the voice catalog
/// (`scripts/npc_voice/catalog.json`) and by recording names; each speaker has
/// a waist-up portrait and a head crop in `Assets.xcassets/NPC/`
/// (prompts: `docs/08_prompts/NPC_PORTRAITS_PROMPTS.md`).
enum NPCSpeaker: String, CaseIterable {
    case tavern, arena, merchant, sage, healer, medic, smith
    case dungeon, mine, herald, chronicler, finch, fortuna
    case scavenger

    /// Waist-up portrait — the big avatar that peeks over the speech card.
    var portrait: String { "npc-\(rawValue)" }
    /// Head-and-shoulders crop for round avatars (mini button, hint bar, banner).
    var face: String { "npc-\(rawValue)-face" }

    /// Mirrors `SPEAKER` in `scripts/npc_voice/build_catalog.py`.
    init?(npcName: String) {
        switch npcName {
        case "Tavern Keeper", "Tavern Keeper Grotmund", "Guide": self = .tavern
        case "Arena Master": self = .arena
        case "Merchant": self = .merchant
        case "Sage": self = .sage
        case "Healer": self = .healer
        case "Field Medic": self = .medic
        case "Blacksmith": self = .smith
        case "Dungeon Guide", "Dungeon Keeper": self = .dungeon
        case "Mine Foreman": self = .mine
        case "Herald": self = .herald
        case "Chronicler": self = .chronicler
        case "Trickster", "Finch": self = .finch
        case "Lady Fortuna": self = .fortuna
        case "The Scavenger", "Scavenger": self = .scavenger
        default: return nil
        }
    }
}
