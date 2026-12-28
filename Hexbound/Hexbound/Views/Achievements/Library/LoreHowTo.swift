import SwiftUI

// MARK: - How it is played
//
// Art, 2026-12-27: the Book must explain every game step by step, with pictures: what goes
// where, the stages of a game, how to win. So the page of a place that has a game carries
// its rules under the story: the goal, the steps, the tricks, what is a win and a loss.
//
// The words and the pictures lie beside each other in the bundle, keyed by the Book's entry id:
//   `Resources/HowTo`         the app's own games: the dice duel, the Runaway Cart;
//   `Resources/Deeds/howto`   the deeds beyond the wall.
// The pictures are taken from the games by `scripts/howto_pictures.py`, never drawn by hand:
// a game that changes needs its pictures taken again and its words read again.

/// The rules of one game.
struct LoreHowTo: Decodable {
    struct Words: Decodable {
        let en: String
        let ru: String

        func callAsFunction(_ language: GameLanguage) -> String { language(en, ru) }
    }

    struct Step: Decodable {
        /// The picture's name. One with words in it is there twice, `-en` and `-ru`.
        let pic: String
        let words: Bool?
        /// Width ÷ height, so that the page does not jump when the picture comes.
        let ratio: CGFloat
        let head: Words
        let text: Words
    }

    let goal: Words
    let steps: [Step]
    let tips: [Words]
    let win: Words
    let lose: Words

    /// Where the duel's rules come to the runes (`scripts/check_howto.py` holds it to `duel-5`).
    static let runesStep = 5

    /// The dice duel is followed by the list of all runes.
    var hasRunes: Bool { steps.contains { $0.pic == "duel-5" } }

    /// Where its pictures lie; not in the file.
    private(set) var folder = ""

    private enum CodingKeys: String, CodingKey { case goal, steps, tips, win, lose }

    func picture(_ step: Step, in language: GameLanguage) -> String? {
        let name = step.words == true ? "\(step.pic)-\(language.rawValue)" : step.pic
        return Bundle.main.path(forResource: name, ofType: "webp", inDirectory: folder)
    }

    // MARK: The rules by the page

    private static let folders = ["HowTo", "Deeds/howto"]

    static func of(_ entryId: String) async -> LoreHowTo? {
        await Task.detached(priority: .userInitiated) {
            // A fight beyond the wall is the arena's duel, wherever it is fought.
            if entryId == "the-crossroads" { return WorldDeed.isAvailable ? all["arena"] : nil }
            return all[entryId]
        }.value
    }

    private static let all: [String: LoreHowTo] = {
        var found: [String: LoreHowTo] = [:]
        for folder in folders {
            guard let url = Bundle.main.url(forResource: "howto", withExtension: "json", subdirectory: folder),
                  let data = try? Data(contentsOf: url),
                  let games = try? JSONDecoder().decode([String: LoreHowTo].self, from: data) else { continue }
            for (id, game) in games {
                var game = game
                game.folder = folder
                found[id] = game
            }
        }
        return found
    }()
}

// MARK: - On the page

/// The way down to the rules, near the top of the page: the story may be long.
struct LoreHowToLink: View {
    let language: GameLanguage
    let action: () -> Void

    var body: some View {
        Button {
            SFXManager.shared.play(.scrollUnfurl)
            HapticManager.light()
            action()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image("lore-book")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 54, height: 54)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.45), radius: 3, y: 2)
                VStack(alignment: .leading, spacing: 0) {
                    Text(language("How It Is Played", "Как играть"))
                        .font(language.rowFont)
                        .foregroundStyle(DarkFantasyTheme.loreRubric)
                    Text(language("Step by step, with pictures", "По шагам, с картинками"))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image("ui-arrow-down")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
            }
            .padding(.vertical, LayoutConstants.spaceXS)
            .padding(.trailing, LayoutConstants.spaceSM)
            .background(
                DarkFantasyTheme.loreCandle.opacity(0.22),
                in: RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                    .stroke(DarkFantasyTheme.loreInkSoft.opacity(0.45), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// The rules themselves.
struct LoreHowToSection: View {
    let game: LoreHowTo
    let language: GameLanguage

    /// Where the page scrolls to: 0 is the heading, then the steps from 1.
    static func anchor(_ step: Int) -> String { "howto-\(step)" }

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                LoreRule()
                Text(language("How It Is Played", "Как играть"))
                    .font(language.titleFont)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, LayoutConstants.spaceSM)
                Text(game.goal(language))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            }
            .id(Self.anchor(0))

            ForEach(Array(game.steps.enumerated()), id: \.offset) { index, item in
                step(index + 1, item).id(Self.anchor(index + 1))
            }

            tricks
            ending
            if game.hasRunes { LoreRuneList(language: language) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, LayoutConstants.spaceMD)
    }

    private func step(_ number: Int, _ item: LoreHowTo.Step) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                Text("\(number)")
                    .font(language.initialFont)
                    .foregroundStyle(DarkFantasyTheme.loreRubric)
                Text(item.head(language))
                    .font(language.rowFont)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            LoreHowToPicture(path: game.picture(item, in: language), ratio: item.ratio)
            Text(item.text(language))
                .font(language.textFont)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .lineSpacing(3)
        }
    }

    private var tricks: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            label(language("HOW TO WIN", "КАК ВЫИГРАТЬ"))
            ForEach(Array(game.tips.enumerated()), id: \.offset) { _, tip in
                HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
                    Image(decorative: "lore-die-1")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                    Text(tip(language))
                        .font(language.textFont)
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .lineSpacing(3)
                }
            }
        }
    }

    private var ending: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            result(language("WIN", "ПОБЕДА"), game.win(language))
            result(language("LOSS", "ПОРАЖЕНИЕ"), game.lose(language))
        }
    }

    private func result(_ name: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            label(name)
            Text(text)
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
        }
        .accessibilityElement(children: .combine)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.loreLabel)
            .foregroundStyle(DarkFantasyTheme.loreRubric)
    }
}

/// A picture torn out and laid on the page. Read off the disk away from the main thread.
private struct LoreHowToPicture: View {
    let path: String?
    let ratio: CGFloat
    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .aspectRatio(ratio, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .shadow(color: DarkFantasyTheme.loreInkSoft.opacity(0.5), radius: 5, y: 4)
                }
            }
            // The step's words say what it shows.
            .accessibilityHidden(true)
            .task(id: path) {
                guard let path else { return }
                image = await Task.detached(priority: .userInitiated) {
                    UIImage(contentsOfFile: path)?.preparingForDisplay()
                }.value
            }
    }
}

// MARK: - All the runes

/// One rune of the Book's list: `Resources/HowTo/runes.json`, written by `scripts/howto_runes.py`
/// out of the server's catalogue.
struct LoreRune: Decodable, Identifiable {
    let asset: String
    let role: String
    let tier: String
    let die: String
    let name: LoreHowTo.Words
    let text: LoreHowTo.Words

    var id: String { asset }

    private enum CodingKeys: String, CodingKey { case asset, role = "class", tier, die, name, text }

    static func all() async -> [LoreRune] {
        await Task.detached(priority: .userInitiated) { catalogue }.value
    }

    private static let catalogue: [LoreRune] = {
        guard let url = Bundle.main.url(forResource: "runes", withExtension: "json", subdirectory: "HowTo"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([LoreRune].self, from: data)) ?? []
    }()

    func kind(_ language: GameLanguage) -> String {
        let rank = switch tier {
        case "great": language("Great", "Великая")
        case "path": language("Path", "Руна Пути")
        default: language("Lesser", "Малая")
        }
        return rank + ", " + (die == "atk" ? language("attack die", "кость атаки") : language("guard die", "кость защиты"))
    }
}

/// All 36 runes, a class at a time (Art, 2026-12-28): the stone, its name, what it does.
/// Opens on the reader's own class.
struct LoreRuneList: View {
    let language: GameLanguage
    @Environment(AppState.self) private var appState: AppState?
    @State private var runes: [LoreRune] = []
    @State private var picked: CharacterClass?

    private var shown: CharacterClass { picked ?? appState?.currentCharacter?.characterClass ?? .warrior }

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                LoreRule()
                Text(language("All the Runes", "Все руны"))
                    .font(language.titleFont)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, LayoutConstants.spaceSM)
                Text(language("Nine for each class, and each there is only one of.", "По девять на класс, и каждая у героя одна."))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            }
            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(CharacterClass.allCases) { tab($0) }
            }
            ForEach(runes.filter { $0.role == shown.rawValue }) { row($0) }
        }
        .task { runes = await LoreRune.all() }
    }

    private func name(_ role: CharacterClass) -> String {
        switch role {
        case .warrior: language("Warrior", "Воин")
        case .rogue: language("Assassin", "Ассасин")
        case .mage: language("Warlock", "Варлок")
        case .tank: language("Guardian", "Страж")
        }
    }

    private func tab(_ role: CharacterClass) -> some View {
        let isShown = role == shown
        return Button {
            guard !isShown else { return }
            SFXManager.shared.play(.uiTap)
            HapticManager.selection()
            picked = role
        } label: {
            VStack(spacing: 0) {
                Image(DiceLook.standard(role).emblemAsset(.head))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 48)
                    .opacity(isShown ? 1 : 0.55)
                Text(name(role))
                    .font(DarkFantasyTheme.loreLabel)
                    .foregroundStyle(isShown ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.loreInkSoft)
                    .lineLimit(1)
                    .fixedSize()
                Rectangle()
                    .fill(isShown ? DarkFantasyTheme.loreRubric : .clear)
                    .frame(height: 2)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name(role))
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    private func row(_ rune: LoreRune) -> some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceSM) {
            Image(decorative: rune.asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 68, height: 72)
                .shadow(color: DarkFantasyTheme.loreInkSoft.opacity(0.55), radius: 3, y: 2)
            VStack(alignment: .leading, spacing: 0) {
                Text(rune.name(language))
                    .font(language.rowFont)
                    .foregroundStyle(DarkFantasyTheme.loreRubric)
                Text(rune.kind(language))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                Text(rune.text(language))
                    .font(language.textFont)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
