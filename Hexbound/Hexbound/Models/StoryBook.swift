import Foundation
import Observation

// MARK: - The quest book

/// Where a hero stands in the story (`/api/quests/story`, Art 2026-12-28). The server knows the
/// order and what makes each quest done; the words of the pages are here, by its ids
/// (`QuestPage`). The book pays nothing: every step is paid where it happens.
struct StoryProgress: Decodable, Equatable {
    struct Quest: Decodable, Equatable {
        let id: String
        let act: Int
        let level: Int
        /// The hero's level has reached it.
        let open: Bool
        let have: Int
        let need: Int
    }

    struct Act: Decodable, Equatable {
        /// 0 is the prologue.
        let act: Int
        /// The level its seal breaks at.
        let level: Int
        /// How many quests it has; none while it is not written.
        let quests: Int
    }

    /// Quests behind the hero, from the first.
    let done: [String]
    /// The one quest to do now; nil when the written acts are over.
    let current: Quest?
    let acts: [Act]
    let heard: [String]
}

/// The story of the hero on the screen.
@MainActor @Observable
final class StoryStore {
    static let shared = StoryStore()

    /// What leaves no trace on the server: a talk, a look at the season or the board of names.
    enum Heard: String { case velmor, grotmund, herald, season, names }

    private var story: StoryProgress?
    private var heroId: String?
    /// Told to the server already, so that a second look is not sent again.
    private var told: Set<String> = []

    private struct Answer: Decodable {
        /// False: the book is not open to this account yet.
        let open: Bool
        let story: StoryProgress?
    }

    private struct HeardRequest: Encodable {
        let characterId: String
        let heard: String
    }

    /// nil while unknown or while the book is shut to the account: then it does not lie on the table.
    func story(of hero: Character?) -> StoryProgress? {
        guard let hero, hero.id == heroId else { return nil }
        return story
    }

    /// What the hero did since is counted by this very call. A failure keeps what was known.
    func load(for hero: Character?) async {
        guard let hero else { return }
        guard let answer: Answer = try? await APIClient.shared.get(
            APIEndpoints.story, params: ["character_id": hero.id]) else { return }
        take(answer, of: hero)
    }

    func hear(_ what: Heard, for hero: Character?) async {
        // Nobody waits for it while the book is shut to this account.
        guard let hero, story(of: hero) != nil else { return }
        let key = hero.id + what.rawValue
        guard !told.contains(key), story(of: hero)?.heard.contains(what.rawValue) != true else { return }
        told.insert(key)
        guard let answer: Answer = try? await APIClient.shared.post(
            APIEndpoints.story, body: HeardRequest(characterId: hero.id, heard: what.rawValue)) else {
            told.remove(key)
            return
        }
        take(answer, of: hero)
    }

    private func take(_ answer: Answer, of hero: Character) {
        heroId = hero.id
        story = answer.open ? answer.story : nil
    }

    #if DEBUG
    /// Pictures only (`LibraryPreviewView`).
    func pretend(_ progress: StoryProgress, for hero: Character?) {
        heroId = hero?.id
        story = progress
    }
    #endif
}

// MARK: - What was read

/// On the device, for each hero: the sheets he has opened, the outcomes that were written
/// before his eyes, the title cards he has seen.
struct StoryRead {
    let heroId: String

    private enum Kind: String { case sheet, end, card }

    private func key(_ kind: Kind) -> String { "story.\(kind.rawValue).\(heroId)" }
    private func all(_ kind: Kind) -> Set<String> { Set(UserDefaults.standard.stringArray(forKey: key(kind)) ?? []) }

    private func add(_ ids: [String], _ kind: Kind) {
        let known = all(kind)
        let more = known.union(ids)
        if more != known { UserDefaults.standard.set(more.sorted(), forKey: key(kind)) }
    }

    /// The first look at the book: what was done before it is read already.
    func begin(_ story: StoryProgress) {
        guard UserDefaults.standard.object(forKey: key(.sheet)) == nil else { return }
        UserDefaults.standard.set(story.done.sorted(), forKey: key(.sheet))
        add(story.done, .end)
        let acts = Set(story.done.compactMap { QuestPage.of($0)?.act })
        add(acts.filter { $0 != story.current?.act }.map(String.init), .card)
    }

    func isNew(sheet id: String) -> Bool { !all(.sheet).contains(id) }
    func isNew(end id: String) -> Bool { !all(.end).contains(id) }
    func isNew(card act: Int) -> Bool { !all(.card).contains(String(act)) }
    func open(sheet id: String) { add([id], .sheet) }
    func write(end id: String) { add([id], .end) }
    func show(card act: Int) { add([String(act)], .card) }
}
