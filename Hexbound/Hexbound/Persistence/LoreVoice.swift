import CryptoKit
import Foundation

/// A page of the Book read aloud. Recorded ahead of time and served by the site next to the
/// book itself; the app never calls a speech service. Pipeline: `scripts/lore_voice/README.md`.
///
/// A recording is found by the text it reads (`key(for:)`), so a page that was rewritten has no
/// recording until it is voiced again, and its Listen button is not there.
///
/// One per open page. Playback goes through `AudioManager`, which lowers the music under it.
@MainActor @Observable
final class LoreVoice {
    struct Recording: Decodable {
        let file: String
        let seconds: Int
    }

    enum State: Equatable {
        case idle, loading, playing, paused, failed
    }

    private(set) var recording: Recording?
    private(set) var state: State = .idle

    /// The narration this page started. Another page's, or a stopped one's, end is not ours.
    private var session: UUID?

    private static let base = "https://www.hexboundapp.com/assets/v3/wiki"
    private static var manifest: [String: [String: Recording]]?

    // MARK: - Finding the recording

    func find(for entry: LoreEntry, in language: LoreLanguage) async {
        if Self.manifest == nil {
            Self.manifest = await Self.loadManifest()
        }
        recording = Self.manifest?[language.rawValue]?[Self.key(for: entry)]
    }

    /// nil when it could not be loaded: the next page asks again.
    private static func loadManifest() async -> [String: [String: Recording]]? {
        guard let url = URL(string: "\(base)/voice.json") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        // The site caches /assets for a year; this list changes with every new recording.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return try? JSONDecoder().decode([String: [String: Recording]].self, from: data)
    }

    /// The page as it is read out. Must match `spoken` in `scripts/lore_voice/lore_voice.py`.
    nonisolated static func spoken(_ entry: LoreEntry) -> String {
        let parts = [entry.title ?? "", entry.lead ?? ""] + (entry.text ?? []) + (entry.quote ?? [])
        return parts.map(LoreBookSource.plain).joined(separator: "\n")
    }

    nonisolated static func key(for entry: LoreEntry) -> String {
        let digest = SHA256.hash(data: Data(spoken(entry).utf8))
        return digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - The button

    func toggle() {
        switch state {
        case .idle, .failed:
            Task { await start() }
        case .playing:
            guard let session else { return }
            AudioManager.shared.pauseNarration(session)
            state = .paused
        case .paused:
            guard let session else { return }
            AudioManager.shared.resumeNarration(session)
            state = .playing
        case .loading:
            break
        }
    }

    /// The page closed.
    func stop() {
        if let session { AudioManager.shared.stopNarration(session) }
        session = nil
        state = .idle
    }

    private func start() async {
        guard let recording else { return }
        let id = UUID()
        session = id
        state = .loading
        let file = await Self.localFile(for: recording)
        // The page was closed while the file was on its way.
        guard session == id else { return }
        guard let file else {
            session = nil
            state = .failed
            return
        }
        let started = AudioManager.shared.playNarration(file, id: id) { [weak self] in
            guard let self, self.session == id else { return }
            self.session = nil
            self.state = .idle
        }
        if started {
            state = .playing
        } else {
            // Not a sound file: the next tap downloads it anew.
            try? FileManager.default.removeItem(at: file)
            session = nil
            state = .failed
        }
    }

    /// The recording on the device, downloaded on the first listen. A new take has a new file
    /// name, so a kept file never goes stale; iOS clears Caches by itself.
    private static func localFile(for recording: Recording) async -> URL? {
        guard let remote = URL(string: "\(base)/voice/\(recording.file)"),
              let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        else { return nil }
        let folder = caches.appendingPathComponent("LoreVoice", isDirectory: true)
        let local = folder.appendingPathComponent(remote.lastPathComponent)
        if FileManager.default.fileExists(atPath: local.path) { return local }
        guard let (data, response) = try? await URLSession.shared.data(from: remote),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: local, options: .atomic)
            return local
        } catch {
            return nil
        }
    }
}
