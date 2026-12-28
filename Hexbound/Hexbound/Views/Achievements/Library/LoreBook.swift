import SwiftUI

// MARK: - The Book (lore)
//
// The same book the site shows at hexboundapp.com/wiki, read inside the game.
// It loads the site's `book-full.json` (`book-full-ru.json` in Russian), which carries
// the text of every entry with the level that opens it. The rest of the game is in
// English; the language is chosen in Settings (`GameLanguage`). The gate is here: an entry opens when the hero's level
// reaches the entry's level. Pictures come from the site too, and only the entries
// marked `pic` have one.
//
// This file is the text and its rules; the screen is `LoreLibraryView`, the places the
// text leads to are `LoreTrail`. The text of sealed
// entries does reach the device, so this gate hides, it does not protect. When the
// game server starts serving the book per hero, only `LoreBookSource` changes.

/// The faces of the Library, one for each alphabet.
extension GameLanguage {
    var textFont: Font { self == .en ? DarkFantasyTheme.loreText : DarkFantasyTheme.loreTextCyrillic }
    var italicFont: Font { self == .en ? DarkFantasyTheme.loreItalic : DarkFantasyTheme.loreItalicCyrillic }
    var initialFont: Font { self == .en ? DarkFantasyTheme.loreInitial : DarkFantasyTheme.loreInitialCyrillic }
    var spineFont: Font { self == .en ? DarkFantasyTheme.loreSpine : DarkFantasyTheme.loreSpineCyrillic }
    var rowFont: Font { self == .en ? DarkFantasyTheme.loreRow : DarkFantasyTheme.loreRowCyrillic }
    var questActFont: Font { self == .en ? DarkFantasyTheme.questAct : DarkFantasyTheme.questActCyrillic }
}

struct LoreBook: Decodable {
    let cats: [LoreCategory]
    let entries: [LoreEntry]
}

struct LoreCategory: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let intro: String
}

struct LoreEntry: Decodable, Hashable {
    let id: String?
    let cat: String
    let level: Int
    let title: String?
    let lead: String?
    let text: [String]?
    let quote: [String]?
    /// Whether the site has a picture for this entry. The older file had no such field and a picture for every entry.
    let pic: Bool?
    /// The entries it points at, when the links are not marked in the text.
    let links: [String]?

    /// An entry whose text was sent.
    var isWritten: Bool { id != nil && title != nil }
    var hasPicture: Bool { pic ?? true }

    /// The reader may open it: the text is there, and the hero has reached the entry's level
    /// or has come by it in the world (stood at the place, heard it from a resident).
    func isOpen(atLevel heroLevel: Int) -> Bool {
        guard isWritten, let id else { return false }
        return heroLevel >= level || LoreKnown.all.contains(id)
    }
}

/// Entries the hero came by in the world. Kept on the device.
enum LoreKnown {
    private static let key = "lore.known"

    static var all: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    static func learn(_ id: String) {
        var known = all
        guard known.insert(id).inserted else { return }
        UserDefaults.standard.set(known.sorted(), forKey: key)
    }

    /// The Book's id of the entry with this English title: "The Giant's Sword" is `the-giants-sword`.
    static func entryId(title: String) -> String {
        let plain = title.lowercased()
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\u{2019}", with: "")
        let parts = plain.split(whereSeparator: { !($0.isASCII && ($0.isLetter || $0.isNumber)) })
        return parts.joined(separator: "-")
    }
}

/// Which open pages the reader has already turned to. Kept on the device. A page that opens
/// later is new ink: a count on its volume, a mark in the contents.
enum LoreRead {
    private static let key = "lore.read"

    /// nil before the Library was first opened.
    static var all: Set<String>? {
        UserDefaults.standard.stringArray(forKey: key).map(Set.init)
    }

    /// The first visit: what the level had opened long ago is not news. What the hero came by
    /// in the world is.
    static func begin(open: Set<String>) {
        guard all == nil else { return }
        UserDefaults.standard.set(open.subtracting(LoreKnown.all).sorted(), forKey: key)
    }

    static func mark(_ id: String) {
        var read = all ?? []
        guard read.insert(id).inserted else { return }
        UserDefaults.standard.set(read.sorted(), forKey: key)
    }
}

/// A place in the Book to open it at.
struct LoreLink: Identifiable {
    let id: String
}

enum LoreBookSource {
    private static let base = "https://www.hexboundapp.com/assets/v3/wiki"

    static func pictureURL(_ id: String) -> URL? {
        URL(string: "\(base)/e/\(id).webp")
    }

    static func load(_ language: GameLanguage) async throws -> LoreBook {
        if language == .ru { return try await load(file: "book-full-ru.json") }
        // The first-level file is the fallback while the full one is not on the site.
        do {
            return try await load(file: "book-full.json")
        } catch {
            return try await load(file: "book.json")
        }
    }

    private static func load(file: String) async throws -> LoreBook {
        guard let url = URL(string: "\(base)/\(file)") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        // The site caches /assets for a year; the book changes, so always ask the server.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(LoreBook.self, from: data)
    }

    /// Text links are written `[[entry-id|words]]`. The words stay in the sentence.
    static func plain(_ text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "\\[\\[[^|\\]]+\\|([^\\]]+)\\]\\]") else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: "$1")
    }

    /// The ids of the entries a text points at, in order, without repeats.
    static func linkedIds(_ texts: [String]) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "\\[\\[([^|\\]]+)\\|") else { return [] }
        var ids: [String] = []
        for text in texts {
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                guard let r = Range(match.range(at: 1), in: text) else { continue }
                let id = String(text[r])
                if !ids.contains(id) { ids.append(id) }
            }
        }
        return ids
    }
}

// MARK: - Art the game already has

/// For pages the site has no picture of: the dungeons and the beasts, drawn with the game's own figures.
enum LoreArt {
    private static let places: [String: String] = [
        "dungeons": "building-dungeon",
        "the-ten-trials": "building-dungeon",
        "training-camp": "building-dungeon-training-camp",
        "catacombs": "building-dungeon-catacombs",
        "volcanic-forge": "building-dungeon-volcanic-forge",
        "fungal-grotto": "building-dungeon-fungal-grotto",
        "scorched-mines": "building-dungeon-scorched-mines",
        "frozen-abyss": "building-dungeon-frozen-abyss",
        "clockwork-citadel": "building-dungeon-clockwork-citadel",
        "realm-of-light": "building-dungeon-realm-of-light",
        "shadow-realm": "building-dungeon-shadow-depths",
        // The flooded skull cave is painted under the throne's name; it is the sea temple here.
        "abyssal-depths": "building-dungeon-infernal-throne",
        "infernal-throne": "boss-the-throne-guardian-full",
    ]

    static func figure(for entry: LoreEntry) -> String? {
        guard let id = entry.id else { return nil }
        let name = entry.cat == "beasts" ? "boss-\(id)-full" : places[id]
        guard let name, UIImage(named: name) != nil else { return nil }
        return name
    }
}

// MARK: - A picture from the site

struct LorePicture: View {
    let id: String

    var body: some View {
        AsyncImage(url: LoreBookSource.pictureURL(id)) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
            } else {
                Color.clear
            }
        }
        .accessibilityHidden(true)
    }
}
