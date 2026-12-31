import SwiftUI

private struct NameAvailabilityResponse: Decodable {
    let available: Bool
}

private struct CharacterCreateRequest: Encodable {
    let characterName: String
    let characterClass: String
    let origin: String
    let gender: String
    let avatar: String

    private enum CodingKeys: String, CodingKey {
        case characterName = "character_name"
        case characterClass = "class"
        case origin
        case gender
        case avatar
    }
}

private struct CharacterCreateResponse: Decodable {
    let character: Character

    private enum CodingKeys: String, CodingKey {
        case character
        case data
    }

    private struct NestedCharacterResponse: Decodable {
        let character: Character
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let character = try container.decodeIfPresent(Character.self, forKey: .character) {
            self.character = character
            return
        }

        if let nested = try container.decodeIfPresent(NestedCharacterResponse.self, forKey: .data) {
            self.character = nested.character
            return
        }

        if let character = try? Character(from: decoder) {
            self.character = character
            return
        }

        throw DecodingError.dataCorrupted(
            .init(codingPath: decoder.codingPath, debugDescription: "Expected character create response")
        )
    }
}

// MARK: - Creation options (GET /api/characters/creation-options)

/// Starting-stat rules as the server applies them. Fetched so the Forge Stage
/// never advertises a bonus the server doesn't grant (2026-10-16: class
/// bonuses became real on the server; origin numbers on the client had drifted).
struct CreationOptions: Decodable {
    struct ClassOption: Decodable {
        let bonus: [String: Int]
        let mainStat: String
    }

    /// What a hero stands at on level 1, before any gear: the numbers on the
    /// back of the Forge card. Counted by the server (`creation-preview.ts`);
    /// the client keeps no formula of them.
    struct Vitals: Decodable, Equatable {
        let maxHp: Int
        let armor: Int
        let magicResist: Int
        /// A blow before dice, armor and talents. `nil` until a class is chosen.
        let strike: Int?
    }

    /// The key of an origin's row in `preview` while no class is chosen.
    static let noClass = "none"

    let baseStat: Int
    let origins: [String: [String: Int]]
    let classes: [String: ClassOption]
    /// origin → class (or `noClass`) → vitals. `nil` from a server that does
    /// not send them yet, and in the bundled fallback.
    let preview: [String: [String: Vitals]]?

    /// Mirror of backend/src/lib/game/creation-stats.ts — used until (or if)
    /// the request fails. Keep in sync with the server file.
    static let fallback = CreationOptions(
        baseStat: 10,
        origins: [
            "human": ["cha": 2, "wis": 1],
            "orc": ["str": 3, "int": -1],
            "skeleton": ["end": 2, "agi": 1],
            "demon": ["int": 2, "wis": 2, "cha": -1],
            "dogfolk": ["agi": 2, "luk": 1],
        ],
        classes: [
            "warrior": .init(bonus: ["str": 3, "vit": 2], mainStat: "str"),
            "rogue": .init(bonus: ["agi": 3, "luk": 2], mainStat: "agi"),
            "mage": .init(bonus: ["int": 3, "wis": 2], mainStat: "int"),
            "tank": .init(bonus: ["vit": 3, "end": 2], mainStat: "vit"),
        ],
        preview: nil
    )
}

/// One stat change shown as a chip ("Strength +3").
struct StatBonus: Identifiable, Equatable {
    let key: String
    let value: Int
    var id: String { key }
    var label: String { ForgeStat.name(key) }
}

/// Stat key helpers shared by the Forge Stage views.
enum ForgeStat {
    static let order = ["str", "agi", "vit", "end", "int", "wis", "luk", "cha"]

    static func name(_ key: String) -> String {
        switch key {
        case "str": tr("Strength", "Сила")
        case "agi": tr("Agility", "Ловкость")
        case "vit": tr("Vitality", "Живучесть")
        case "end": tr("Endurance", "Стойкость")
        case "int": tr("Intellect", "Интеллект")
        case "wis": tr("Wisdom", "Мудрость")
        case "luk": tr("Luck", "Удача")
        case "cha": tr("Charisma", "Харизма")
        default: key.uppercased()
        }
    }

    /// The stat behind a server key: its painted sign and what a point of it buys.
    static func type(_ key: String) -> StatType? {
        StatType.allCases.first { $0.apiKey == key }
    }

    static func value(_ key: String, of character: Character) -> Int? {
        switch key {
        case "str": character.strength
        case "agi": character.agility
        case "vit": character.vitality
        case "end": character.endurance
        case "int": character.intelligence
        case "wis": character.wisdom
        case "luk": character.luck
        case "cha": character.charisma
        default: nil
        }
    }
}

@MainActor @Observable
final class OnboardingViewModel {
    // Forge Stage: 0 = Origin (race + gender + look), 1 = Class, 2 = Name.
    // Then the in-view ceremony: forging → reveal.
    var step = 0
    var selectedClass: CharacterClass? = .warrior
    var selectedOrigin: CharacterOrigin? = .human
    var selectedGender: CharacterGender = .male
    var selectedSkinKey: String?

    enum Phase: Equatable {
        case editing
        case forging
        case revealed
    }
    var phase: Phase = .editing
    /// The hero returned by the server — the reveal shows its real stats.
    var createdCharacter: Character?

    var avatarIndex: Int = 0
    var characterName = ""
    var errorMessage = ""
    var isCreating = false

    // Skins fetched from API
    var allSkins: [AppearanceSkin] = []
    var isLoadingSkins = false

    // Server starting-stat rules
    var options: CreationOptions = .fallback
    private var optionsTask: Task<Void, Never>?

    // Name availability check
    enum NameAvailability: Equatable {
        case idle
        case checking
        case available
        case taken
        case invalid
    }
    var nameAvailability: NameAvailability = .idle
    private var nameCheckTask: Task<Void, Never>?
    private var skinsTask: Task<Void, Never>?
    /// Local cache: lowercased name → (result, timestamp). Entries expire after 30s.
    private var nameCache: [String: (result: NameAvailability, at: Date)] = [:]
    private let nameCacheTTL: TimeInterval = 30

    /// The Chronicler reads at least this long before his verdict, even when the
    /// server answers at once (`ForgeChroniclerDesk`). Cached answers stay instant.
    static let minNameCheck: Duration = .milliseconds(700)
    static let totalSteps = 3

    // MARK: - Can Proceed

    var canProceed: Bool {
        switch step {
        case 0: selectedOrigin != nil && selectedSkinKey != nil
        case 1: selectedClass != nil
        case 2: characterName.count >= 3 && characterName.count <= 16 && isValidName && nameAvailability == .available
        default: false
        }
    }

    // MARK: - Skins

    /// Looks offered in the Forge. Only free skins: the server accepts nothing
    /// else at creation (`POST /api/characters` falls back to the default skin),
    /// so offering a paid look made the hero silently change face after forging
    /// (QA 2026-12-16: picked Skeleton look 10/12, got a different portrait).
    var availableSkins: [AppearanceSkin] {
        allSkins.filter { skin in
            let matchesOrigin = selectedOrigin.map { skin.origin == $0.rawValue } ?? true
            let matchesGender = skin.gender == selectedGender.rawValue
            return matchesOrigin && matchesGender && Self.isFree(skin)
        }
    }

    private static func isFree(_ skin: AppearanceSkin) -> Bool {
        skin.isDefault || (skin.priceGold <= 0 && skin.priceGems <= 0)
    }

    /// Currently selected skin object (portrait on the stage)
    var selectedSkin: AppearanceSkin? {
        guard let key = selectedSkinKey else { return nil }
        return allSkins.first { $0.skinKey == key }
    }

    var lookLabel: String {
        let count = availableSkins.count
        guard count > 1 else { return "" }
        return tr("Look \(avatarIndex + 1) of \(count)", "Облик \(avatarIndex + 1) из \(count)")
    }

    func fetchSkins() {
        skinsTask?.cancel()
        skinsTask = Task {
            isLoadingSkins = true
            do {
                let response: AppearancesResponse = try await APIClient.shared.get(APIEndpoints.appearances)
                guard !Task.isCancelled else { return }
                allSkins = response.skins
                isLoadingSkins = false
                if selectedSkinKey == nil, selectedOrigin != nil {
                    selectedSkinKey = availableSkins.first?.skinKey
                }
                // Prefetch the looks that can be picked here, so switching is
                // instant. The paid ones (most of the catalogue) load in the
                // wardrobe: all 120 used to be fetched on this screen.
                for skin in response.skins where Self.isFree(skin) {
                    Task {
                        _ = await AssetManager.shared.fetchIfNeeded(key: skin.resolvedImageKey, url: skin.imageUrl)
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                isLoadingSkins = false
            }
        }
    }

    // MARK: - Creation options

    func fetchCreationOptions() {
        optionsTask?.cancel()
        optionsTask = Task {
            do {
                let fetched: CreationOptions = try await APIClient.shared.get(APIEndpoints.creationOptions)
                guard !Task.isCancelled else { return }
                options = fetched
            } catch {
                // Keep the bundled fallback (same numbers as the server file).
            }
        }
    }

    var originBonuses: [StatBonus] {
        guard let origin = selectedOrigin else { return [] }
        return bonusList(options.origins[origin.rawValue] ?? [:])
    }

    var classBonuses: [StatBonus] {
        guard let cls = selectedClass else { return [] }
        return bonusList(options.classes[cls.rawValue]?.bonus ?? [:])
    }

    /// The class counts from its own step on: on the Origin step the hero is
    /// his blood alone.
    private var countedClass: CharacterClass? {
        step >= 1 || phase != .editing ? selectedClass : nil
    }

    /// The card's back: base + origin + class for every stat, and the server's
    /// own numbers over them.
    var sheet: ForgeSheet {
        let origin = selectedOrigin ?? .human
        let fromOrigin = options.origins[origin.rawValue] ?? [:]
        let fromClass = countedClass.flatMap { options.classes[$0.rawValue]?.bonus } ?? [:]
        let stats = ForgeStat.order.map { key in
            ForgeSheet.Stat(key: key,
                            total: options.baseStat + (fromOrigin[key] ?? 0) + (fromClass[key] ?? 0),
                            base: options.baseStat)
        }
        let row = options.preview?[origin.rawValue]
        if let heroClass = countedClass {
            return ForgeSheet(title: "\(origin.displayName) \(heroClass.displayName)",
                              note: tr("Level 1, before any gear", "Уровень 1, без вещей"),
                              vitals: row?[heroClass.rawValue], stats: stats)
        }
        return ForgeSheet(title: "\(selectedGender.displayName) \(origin.displayName)",
                          note: tr("Strike comes with the class", "Удар даёт класс"),
                          vitals: row?[CreationOptions.noClass], stats: stats)
    }

    private func bonusList(_ map: [String: Int]) -> [StatBonus] {
        ForgeStat.order.compactMap { key in
            guard let value = map[key], value != 0 else { return nil }
            return StatBonus(key: key, value: value)
        }
    }

    /// Accent of the stage: gold while choosing origin, class colour after.
    var accentColor: Color {
        guard step >= 1 || phase != .editing, let cls = selectedClass else { return DarkFantasyTheme.gold }
        return DarkFantasyTheme.classColor(for: cls)
    }

    var heroLine: String {
        // Step 1 already shows the origin as the big title — don't repeat it.
        if step == 0 { return selectedGender.displayName.uppercased() }
        return [selectedGender.displayName, selectedOrigin?.displayName]
            .compactMap { $0 }
            .joined(separator: " ")
            .uppercased()
    }

    /// Short look counter for the stage ("2 / 4"); empty when there is a single look.
    var lookCounter: String {
        let count = availableSkins.count
        guard count > 1 else { return "" }
        return "\(avatarIndex + 1) / \(count)"
    }

    var stageTitle: String {
        switch step {
        case 0: return (selectedOrigin?.displayName ?? tr("Hero", "Герой")).uppercased()
        case 1: return (selectedClass?.displayName ?? tr("Hero", "Герой")).uppercased()
        default:
            let trimmed = characterName.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? (selectedClass?.displayName ?? tr("Hero", "Герой")).uppercased() : trimmed.uppercased()
        }
    }

    var displayName: String {
        let trimmed = characterName.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? tr("HERO", "ГЕРОЙ") : trimmed.uppercased()
    }

    // MARK: - Validation

    private var isValidName: Bool {
        let allowed = CharacterSet.alphanumerics
        return characterName.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    // MARK: - Navigation

    func nextStep() {
        guard canProceed else { return }
        errorMessage = ""
        if step < Self.totalSteps - 1 {
            withAnimation(MotionConstants.smooth) {
                step += 1
            }
        }
    }

    func prevStep() {
        errorMessage = ""
        if step > 0 {
            withAnimation(MotionConstants.smooth) {
                step -= 1
            }
        }
    }

    func selectOrigin(_ origin: CharacterOrigin) {
        guard selectedOrigin != origin else { return }
        selectedOrigin = origin
        reconcileSkin()
    }

    func selectGender(_ gender: CharacterGender) {
        guard selectedGender != gender else { return }
        selectedGender = gender
        reconcileSkin()
    }

    /// Keep the current look if it still matches race + gender, else pick the first.
    private func reconcileSkin() {
        let valid = availableSkins
        if let current = selectedSkinKey, let index = valid.firstIndex(where: { $0.skinKey == current }) {
            avatarIndex = index
        } else {
            avatarIndex = 0
            selectedSkinKey = valid.first?.skinKey
        }
    }

    func nextLook() {
        let skins = availableSkins
        guard !skins.isEmpty else { return }
        avatarIndex = (avatarIndex + 1) % skins.count
        selectedSkinKey = skins[avatarIndex].skinKey
    }

    func prevLook() {
        let skins = availableSkins
        guard !skins.isEmpty else { return }
        avatarIndex = (avatarIndex - 1 + skins.count) % skins.count
        selectedSkinKey = skins[avatarIndex].skinKey
    }

    // MARK: - Name Availability Check (debounced + cached)

    /// - Parameter immediate: Skip debounce delay (use after dice roll — name is already complete).
    func checkNameAvailability(immediate: Bool = false) {
        nameCheckTask?.cancel()

        let name = characterName.trimmingCharacters(in: .whitespaces)
        guard name.count >= 3, isValidName else {
            // Short names are "still typing", not invalid — no red border yet.
            nameAvailability = name.count < 3 ? .idle : .invalid
            return
        }

        if let cached = nameCache[name.lowercased()],
           Date().timeIntervalSince(cached.at) < nameCacheTTL {
            nameAvailability = cached.result
            return
        }

        nameAvailability = .checking

        nameCheckTask = Task {
            let began = ContinuousClock.now
            if !immediate {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
            }

            let resolved: NameAvailability
            do {
                let result: NameAvailabilityResponse = try await APIClient.shared.get(
                    APIEndpoints.checkName,
                    params: ["name": name]
                )
                guard !Task.isCancelled else { return }
                resolved = result.available ? .available : .taken
                nameCache[name.lowercased()] = (result: resolved, at: Date())
            } catch {
                guard !Task.isCancelled else { return }
                // On network error, allow proceed (server will validate on create)
                resolved = .available
            }

            let read = began.duration(to: .now)
            if read < Self.minNameCheck {
                try? await Task.sleep(for: Self.minNameCheck - read)
                guard !Task.isCancelled else { return }
            }
            nameAvailability = resolved
        }
    }

    // MARK: - Randomize

    /// Dice in the top bar: a whole random hero (race, gender, look, class —
    /// and a name when already on the name step).
    func randomizeHero() {
        let origin = CharacterOrigin.allCases.randomElement() ?? .human
        let gender: CharacterGender = Bool.random() ? .male : .female
        selectedOrigin = origin
        selectedGender = gender
        let skins = availableSkins
        if !skins.isEmpty {
            avatarIndex = Int.random(in: 0..<skins.count)
            selectedSkinKey = skins[avatarIndex].skinKey
        } else {
            reconcileSkin()
        }
        selectedClass = CharacterClass.allCases.randomElement() ?? .warrior
        if step == 2 {
            generateRandomName()
            checkNameAvailability(immediate: true)
        }
    }

    private let namePrefixes = [
        "Shadow", "Iron", "Storm", "Dark", "Blood", "Flame", "Frost", "Thunder",
        "Night", "Steel", "Stone", "Ash", "Bone", "Wolf", "Raven", "Viper",
        "Grim", "War", "Death", "Doom", "Dread", "Ghost", "Skull", "Thorn"
    ]

    private let nameSuffixes = [
        "blade", "fang", "claw", "bane", "rage", "fury", "strike", "heart",
        "slayer", "hunter", "walker", "born", "forge", "guard", "axe", "fist",
        "maw", "fire", "tooth", "scale", "howl", "wind", "shade", "helm"
    ]

    /// Names the Chronicler offers when the typed one is taken: the same root with
    /// another ending, letters and digits only, at most 16 characters.
    var nameSuggestions: [String] {
        var root = ""
        for scalar in characterName.unicodeScalars where CharacterSet.alphanumerics.contains(scalar) {
            root.unicodeScalars.append(scalar)
        }
        guard root.count >= 3 else { return [] }
        // A stable pick per name, so the chips don't reshuffle on every redraw.
        let seed = root.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7FFF_FFFF }
        let lower = root.lowercased()
        var picks: [String] = []
        for i in 0..<nameSuffixes.count where picks.count < 3 {
            let suffix = nameSuffixes[(seed + i * 7) % nameSuffixes.count]
            guard !lower.hasSuffix(suffix) else { continue }
            let candidate = String(root.prefix(16 - suffix.count)) + suffix
            if candidate.count >= 3, candidate.lowercased() != lower, !picks.contains(candidate) {
                picks.append(candidate)
            }
        }
        return picks
    }

    func generateRandomName() {
        let prefix = namePrefixes.randomElement() ?? tr("Iron", "Железо")
        let suffix = nameSuffixes.randomElement() ?? "fist"
        characterName = prefix + suffix
    }

    // MARK: - Forge (create on server + ceremony)

    func forge() async {
        guard !isCreating, canProceed else { return }
        let gender = selectedGender
        guard let charClass = selectedClass,
              let origin = selectedOrigin,
              let skinKey = selectedSkinKey else {
            errorMessage = tr("Please complete all steps", "Пройди все шаги")
            return
        }

        isCreating = true
        errorMessage = ""
        withAnimation(MotionConstants.smooth) { phase = .forging }
        defer { isCreating = false }

        do {
            let body = CharacterCreateRequest(
                characterName: characterName,
                characterClass: charClass.rawValue,
                origin: origin.rawValue,
                gender: gender.rawValue,
                avatar: skinKey
            )
            let result: CharacterCreateResponse = try await APIClient.shared.post(
                APIEndpoints.characters,
                body: body
            )

            // The ceremony keeps its own clock (`ForgeCeremonyView`): it waits for
            // the hero, never the other way round, and plays its own sounds.
            createdCharacter = result.character
            phase = .revealed
        } catch {
            if let apiError = error as? APIError {
                errorMessage = apiError.localizedDescription
            } else {
                errorMessage = tr("Failed to create character", "Героя создать не удалось")
            }
            SFXManager.shared.play(.uiError)
            withAnimation(MotionConstants.smooth) { phase = .editing }
        }
    }

    /// "Enter the city" on the reveal — hands the new hero to the app.
    func enterCity(appState: AppState, cache: GameDataCache) async {
        guard let character = createdCharacter else { return }

        // BUG-08: root-level cover stays up across the `currentScreen`
        // cross-fade while the destination decodes its large backdrops.
        appState.isForgingHero = true

        appState.currentCharacter = character
        appState.userCharacters.append(character)
        if !allSkins.isEmpty {
            cache.cacheSkins(allSkins)
        }
        // Straight into the city, the first hero too: the story is told by the
        // film before the forge (`IntroFilmView`). Same entry as the gate's own.
        PerfTrace.shared.begin(.forgeToHub)
        appState.currentScreen = .game
        Task { [appState, cache] in
            await GameInitService(appState: appState, cache: cache).loadGameData()
        }
        // `authPath` keeps the forge until the player is back at the gate
        // (`AppState.currentScreen`): emptied here, it popped to "The gate waits
        // for its first hero" under a cover still fading in (QA 2026-12-22).

        try? await Task.sleep(for: .milliseconds(350))
        appState.isForgingHero = false
    }
}
