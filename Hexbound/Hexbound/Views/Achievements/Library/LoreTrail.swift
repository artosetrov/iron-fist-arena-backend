import SwiftUI

// MARK: - Where the Book leads
//
// Art, 2026-12-26: what matters in the lore (where a thing is, what to look for, what moves
// the story on) must stand out on the page, and it must be a link to the place itself.
//
// Two parts, both keyed by the Book's own entry ids:
//   `LorePlace.of(_:)`  the place an entry is about: its page carries a seal that takes you there;
//   `LoreClue.all`      the sentences that are a lead: they are written in red, and the place
//                       they lead to hangs under the paragraph on a seal of its own.
//
// The text comes from the site and can be rewritten there. A sentence that is no longer found
// loses its red ink and its seal, nothing breaks; `scripts/check_lore_clues.py` names it.

/// A place in the game a page can take the hero to.
enum LorePlace: Hashable {
    /// A thing on the land: the English name of its `WorldSpot`.
    case spot(String)
    case dungeon(String)
    case dragon
    /// A building in the city, by its `CityBuilding` id.
    case building(String)
    /// Another page of the Book.
    case page(String)

    /// The place an entry is about; nil for a page about no one place.
    static func of(_ entryId: String) -> LorePlace? {
        if let home = homes[entryId] { return home }
        return WorldMap.spots.first { $0.bookEntry == entryId }.map { .spot($0.name) }
    }

    private static let homes: [String: LorePlace] = [
        // The trials and their keepers
        "training-camp": .dungeon("training_camp"), "bragg-bonebreaker": .dungeon("training_camp"),
        // Those on the way to him, as their pages are written
        "straw-dummy": .dungeon("training_camp"), "rusty-golem": .dungeon("training_camp"), "cave-spider": .dungeon("training_camp"),
        "bone-warrior": .dungeon("training_camp"), "fire-imp": .dungeon("training_camp"), "scarecrow-mage": .dungeon("training_camp"),
        "shadow-stalker": .dungeon("training_camp"), "iron-guardian": .dungeon("training_camp"), "plague-bearer": .dungeon("training_camp"),
        "tomb-rat-king": .dungeon("desecrated_catacombs"), "crypt-walker": .dungeon("desecrated_catacombs"), "ghoul-brute": .dungeon("desecrated_catacombs"),
        "banshee": .dungeon("desecrated_catacombs"), "skeleton-knight": .dungeon("desecrated_catacombs"), "corpse-weaver": .dungeon("desecrated_catacombs"),
        "wraith-assassin": .dungeon("desecrated_catacombs"), "bone-colossus": .dungeon("desecrated_catacombs"), "necro-priest": .dungeon("desecrated_catacombs"),
        "lava-crawler": .dungeon("volcanic_forge"), "ember-sprite": .dungeon("volcanic_forge"), "slag-brute": .dungeon("volcanic_forge"),
        "flame-hound": .dungeon("volcanic_forge"), "molten-shaman": .dungeon("volcanic_forge"), "obsidian-knight": .dungeon("volcanic_forge"),
        "furnace-worm": .dungeon("volcanic_forge"), "cinderlord": .dungeon("volcanic_forge"), "magma-titan": .dungeon("volcanic_forge"),
        "spore-sprite": .dungeon("fungal_grotto"), "mushroom-brute": .dungeon("fungal_grotto"), "vine-strangler": .dungeon("fungal_grotto"),
        "poison-toad": .dungeon("fungal_grotto"), "mycelium-golem": .dungeon("fungal_grotto"), "rot-witch": .dungeon("fungal_grotto"),
        "fungal-hydra": .dungeon("fungal_grotto"), "sporeling-hive-mind": .dungeon("fungal_grotto"), "blight-treant": .dungeon("fungal_grotto"),
        "ember-rat": .dungeon("scorched_mines"), "magma-slime": .dungeon("scorched_mines"), "mine-foreman": .dungeon("scorched_mines"),
        "lava-beetle": .dungeon("scorched_mines"), "cinder-elemental": .dungeon("scorched_mines"), "soot-dragon-whelp": .dungeon("scorched_mines"),
        "obsidian-guardian": .dungeon("scorched_mines"), "flame-witch": .dungeon("scorched_mines"), "infernal-siege-engine": .dungeon("scorched_mines"),
        "frost-wisp": .dungeon("frozen_abyss"), "ice-wolf": .dungeon("frozen_abyss"), "glacier-troll": .dungeon("frozen_abyss"),
        "frozen-sentinel": .dungeon("frozen_abyss"), "blizzard-harpy": .dungeon("frozen_abyss"), "crystal-golem": .dungeon("frozen_abyss"),
        "frost-wyvern": .dungeon("frozen_abyss"), "ice-lich": .dungeon("frozen_abyss"), "permafrost-colossus": .dungeon("frozen_abyss"),
        "gear-sprite": .dungeon("clockwork_citadel"), "clockwork-hound": .dungeon("clockwork_citadel"), "piston-golem": .dungeon("clockwork_citadel"),
        "sawblade-dancer": .dungeon("clockwork_citadel"), "tesla-turret": .dungeon("clockwork_citadel"), "steam-knight": .dungeon("clockwork_citadel"),
        "gear-dragon": .dungeon("clockwork_citadel"), "grand-mechanist": .dungeon("clockwork_citadel"), "siege-automaton": .dungeon("clockwork_citadel"),
        "light-sprite": .dungeon("realm_of_light"), "radiant-archer": .dungeon("realm_of_light"), "crystal-beast": .dungeon("realm_of_light"),
        "solar-monk": .dungeon("realm_of_light"), "golden-golem": .dungeon("realm_of_light"), "seraph-guardian": .dungeon("realm_of_light"),
        "prism-dragon": .dungeon("realm_of_light"), "light-weaver": .dungeon("realm_of_light"), "solar-colossus": .dungeon("realm_of_light"),
        "shadow-wisp": .dungeon("shadow_realm"), "dark-stalker": .dungeon("shadow_realm"), "void-spider": .dungeon("shadow_realm"),
        "shade-knight": .dungeon("shadow_realm"), "eclipse-wolf": .dungeon("shadow_realm"), "nightborne-mage": .dungeon("shadow_realm"),
        "abyss-hydra": .dungeon("shadow_realm"), "shadow-dragon": .dungeon("shadow_realm"), "void-colossus": .dungeon("shadow_realm"),
        "imp-swarm": .dungeon("infernal_throne"), "hellhound-alpha": .dungeon("infernal_throne"), "flame-demoness": .dungeon("infernal_throne"),
        "iron-demon": .dungeon("infernal_throne"), "pit-fiend": .dungeon("infernal_throne"), "soul-reaver": .dungeon("infernal_throne"),
        "infernal-dragon": .dungeon("infernal_throne"), "dark-seraph": .dungeon("infernal_throne"), "the-throne-guardian": .dungeon("infernal_throne"),
        "catacombs": .dungeon("desecrated_catacombs"), "lich-king-verath": .dungeon("desecrated_catacombs"),
        "volcanic-forge": .dungeon("volcanic_forge"), "pyrox-the-eternal": .dungeon("volcanic_forge"),
        "fungal-grotto": .dungeon("fungal_grotto"), "mycora-the-overgrowth": .dungeon("fungal_grotto"),
        "scorched-mines": .dungeon("scorched_mines"), "magroth-the-molten-king": .dungeon("scorched_mines"),
        "frozen-abyss": .dungeon("frozen_abyss"), "iskarn-the-eternal": .dungeon("frozen_abyss"),
        "clockwork-citadel": .dungeon("clockwork_citadel"), "gyrrax-the-grand-engine": .dungeon("clockwork_citadel"),
        "realm-of-light": .dungeon("realm_of_light"), "lumenar-the-heart-of-the-ray": .dungeon("realm_of_light"),
        "abyssal-depths": .dungeon("abyssal_depths"), "ulghara-the-devourer": .dungeon("abyssal_depths"),
        "your-outline": .dungeon("shadow_realm"), "shadow-realm": .dungeon("shadow_realm"), "nyxul-the-whispering-dark": .dungeon("shadow_realm"),
        "infernal-throne": .dungeon("infernal_throne"), "archfiend-malachar": .dungeon("infernal_throne"),
        // The dragon
        "the-dragons-door": .dragon, "skargath-the-blue-hunger": .dragon,
        // The city and who keeps its houses
        "arena": .building("arena"), "kazzar-the-arena-master": .building("arena"),
        "shop": .building("shop"), "snirk-the-merchant": .building("shop"),
        "achievements": .building("achievements"), "velmor-the-chronicler": .building("achievements"),
        "gold-mine": .building("gold-mine"), "thorgul-the-mine-foreman": .building("gold-mine"),
        "runaway-cart": .building("gold-mine"),
        "tavern": .building("tavern"), "grotmund": .building("tavern"), "finch": .building("tavern"),
        "fortuna": .building("tavern"), "shell-game": .building("tavern"), "fortune-wheel": .building("tavern"),
        "fortunes-table": .building("tavern"),
        "battle-pass": .building("battlepass"), "leaderboard": .building("ranks"),
        "guild": .building("guild-hall"),
        "black-market": .building("black-market"), "rix-the-scavenger": .building("black-market"),
    ]

    /// The page that names the place, for its name in the reader's language.
    var entryId: String {
        switch self {
        case .spot(let name): LoreKnown.entryId(title: name)
        case .dungeon("desecrated_catacombs"): "catacombs"
        case .dungeon(let id): id.replacingOccurrences(of: "_", with: "-")
        case .dragon: "the-dragons-door"
        case .building("battlepass"): "battle-pass"
        case .building("ranks"): "leaderboard"
        case .building("guild-hall"): "guild"
        case .building(let id): id
        case .page(let id): id
        }
    }

    /// The picture the map shows for the place, for its page in the Book (Art, 2026-12-26: the map
    /// had a picture and the page had none). Dungeons and buildings have no cut-out figure yet.
    var figureAsset: String? {
        switch self {
        case .spot(let name): WorldMap.spots.first { $0.name == name }?.figureAsset
        case .dragon: "world-dragon"
        case .dungeon, .building, .page: nil
        }
    }

    /// Its name on the signs of the game, when the Book has no page for it.
    var plainName: String {
        switch self {
        case .spot(let name): name
        case .dungeon(let id): WorldMap.place(for: id)?.name ?? ""
        case .dragon: WorldMap.dragon.name
        case .building(let id): cityBuildings.first { $0.id == id }?.label ?? ""
        case .page: ""
        }
    }

    /// The level the door opens at; nil when the hero may walk in.
    func closedUntil(heroLevel: Int) -> Int? {
        guard case .building(let id) = self,
              !BuildingUnlockConfig.isUnlocked(id, characterLevel: heroLevel) else { return nil }
        return BuildingUnlockConfig.levels[id]
    }
}

/// A sentence of the Book that is a lead, and where it leads.
struct LoreClue: Identifiable {
    let entry: String
    let place: LorePlace
    /// The words themselves, exactly as the page has them.
    let en: String
    let ru: String

    var id: String { entry + place.entryId + en }

    init(_ entry: String, _ place: LorePlace, _ en: String, _ ru: String) {
        self.entry = entry
        self.place = place
        self.en = en
        self.ru = ru
    }

    func words(in language: GameLanguage) -> String { language(en, ru) }

    static func of(_ entryId: String) -> [LoreClue] { all.filter { $0.entry == entryId } }

    static let all: [LoreClue] = [
        // The hand: five fingers, five holders, one door (Art, 2026-12-28; skargath/fingers.ts)
        LoreClue("the-right-hand", .spot("The Drowned Yard"), "The little finger came ashore in the fist of one of Edric’s drowned", "Мизинец вышел на берег в кулаке одного из утопленников Эдрика"),
        LoreClue("the-right-hand", .dungeon("scorched_mines"), "The ring finger went up with the night shift’s quota, and Magroth signed for it.", "Безымянный ночная смена сдала вместе с нормой, и Магрот за него расписался."),
        LoreClue("the-right-hand", .dungeon("fungal_grotto"), "Mycora kept the finger and the man.", "Микора не оставила себе и палец, и нанимателя."),
        LoreClue("the-right-hand", .spot("Beast Bones"), "The index finger is in the belly of the thing by the Ribs.", "Указательный в брюхе твари у Рёбер."),
        LoreClue("the-right-hand", .dungeon("infernal_throne"), "With the thumb, Malachar holds his goblet", "Большим Малахар держит кубок"),
        LoreClue("the-right-hand", .dungeon("shadow_realm"), "when his throne is shut he leaves it in pledge with Nyxul", "когда трон закрыт, оставляет его в залог Никзулу"),
        LoreClue("the-right-hand", .dragon, "Gather the whole hand and the dragon’s door will open.", "Собери кисть целиком, и дверь дракона откроется."),
        LoreClue("the-hexbone", .page("the-right-hand"), "Whoever gathers the hand gathers the bone.", "Кто соберёт кисть, соберёт и кость."),
        LoreClue("the-two-bones", .page("the-right-hand"), "For attack they gather the Hexbone, five shards from five fingers.", "Для атаки собирают Кость Хексара, пять осколков из пяти пальцев."),
        LoreClue("the-dragons-door", .page("the-right-hand"), "Lay the whole hand in it, all five fingers, and the grate will rise.", "Вложи руку целиком, все пять пальцев, и решётка поднимется."),
        LoreClue("the-dragons-door", .dungeon("fungal_grotto"), "The middle one Mycora keeps in the grotto.", "Средний Микора держит в гроте."),
        LoreClue("the-dragons-door", .dungeon("scorched_mines"), "The ring finger works for Magroth in the mines.", "Безымянный работает на Магрота в шахтах."),
        LoreClue("the-dragons-door", .spot("Beast Bones"), "The index finger is inside the Rime Scavenger, by the Ribs.", "Указательный внутри Снежного Падальщика, у Рёбер."),
        LoreClue("the-dragons-door", .spot("The Drowned Yard"), "The little one the Nameless Drowned carries about the Drowned Yard.", "Мизинец носит по Затопленному погосту Безымянный Утопленник."),
        LoreClue("the-dragons-door", .dungeon("shadow_realm"), "it lies at the bottom of the Shadow Realm, with Nyxul.", "лежит на дне Царства теней, у Никзула."),
        LoreClue("the-wreck", .page("the-bone-lock"), "on the chest a lock of four bones", "на сундуке замок из четырёх костей"),
        LoreClue("the-wreck", .spot("The Drowned Yard"), "One of the crew took it and walked ashore, to the Drowned Yard.", "Один из команды забрал его и ушёл на берег, к Затопленному погосту."),
        LoreClue("the-old-gallery", .spot("The Old Gallery"), "The orcs hid the ring finger here", "Орки спрятали здесь безымянный палец"),
        LoreClue("the-old-gallery", .page("the-bone-lock"), "On the door is a lock made of bones.", "На двери замок из костей."),
        LoreClue("beast-bones", .spot("Beast Bones"), "Somewhere nearby roams the thing that swallowed the index finger.", "Где-то рядом ходит тварь, проглотившая указательный палец."),
        LoreClue("black-market", .dungeon("fungal_grotto"), "the man who hired it went to look at the grotto", "наниматель пошёл посмотреть на грот"),
        LoreClue("black-market", .spot("The Lost Cart"), "they come up on a cart that nobody loads", "его поднимает вагонетка, которую никто не грузит"),
        LoreClue("rix-the-scavenger", .building("black-market"), "The finger he does not sell, he rents.", "Палец он не продаёт, а сдаёт."),
        LoreClue("archfiend-malachar", .dungeon("infernal_throne"), "He holds his goblet with the thumb of the Remembering and will give it up only with his hand.", "Кубок держит большим пальцем Помнящего и отдаст его только вместе с рукой."),
        LoreClue("infernal-throne", .dungeon("infernal_throne"), "For the first he got the thumb", "За первое получил большой палец"),
        LoreClue("infernal-throne", .dragon, "From here it is one march to the dragon’s door.", "Отсюда один переход до двери дракона."),
        LoreClue("everybody-stole", .spot("The Wreck"), "the humans drowned the orcs’ finger", "люди утопили палец орков"),
        LoreClue("everybody-stole", .spot("The Old Gallery"), "the orcs walled up the beastfolk’s", "орки замуровали палец зверолюдов"),
        LoreClue("everybody-stole", .building("black-market"), "the beastfolk have traded the humans’ for forty years", "зверолюды сорок лет торгуют пальцем людей"),
        LoreClue("the-drowned-yard", .spot("The Drowned Yard"), "He walked out of the sea off Edric’s ship with the little finger in his fist.", "а в кулаке у него мизинец"),
        LoreClue("mycora-the-overgrowth", .dungeon("fungal_grotto"), "The middle finger she knew at once", "Средний палец она узнала сразу"),
        LoreClue("magroth-the-molten-king", .dungeon("scorched_mines"), "When the shift sent up a ring finger along with the quota", "Когда смена прислала наверх вместе с нормой безымянный палец"),
        LoreClue("nyxul-the-whispering-dark", .dungeon("shadow_realm"), "His pledge lies at the bottom: a thumb.", "Его залог лежит на дне: большой палец."),
        LoreClue("the-old-gallery", .dungeon("scorched_mines"), "Magroth signed for it.", "Расписался за него Магрот."),
        LoreClue("the-bone-lock", .spot("Buried Bell"), "Which one, the bell will say.", "Кто именно, скажет колокол."),
        // The way to the dragon
        LoreClue("the-seven-seals", .building("arena"), "A seal is given for a rank in the arena", "Печать ставят за ранг на арене"),
        LoreClue("the-seven-seals", .dragon, "The seventh is needed at the dragon’s door", "Седьмая нужна у двери дракона"),
        LoreClue("skargath-the-blue-hunger", .page("the-right-hand"), "opens to one thing only, the Right Hand", "открывается только Костяной руке"),
        LoreClue("skargath-the-blue-hunger", .dragon, "He lives in a cave beyond the Pine Trail.", "Живёт в пещере за Сосновой тропой."),
        LoreClue("skargaths-hide", .dragon, "so you will have to visit him more than once", "так что навестить его придётся не раз"),
        LoreClue("dungeons", .dungeon("training_camp"), "From the fourth level you are let into the arena yard", "С четвёртого уровня пускают во двор арены"),
        LoreClue("the-ten-trials", .dungeon("training_camp"), "First the yard", "Сначала двор"),
        LoreClue("training-camp", .dungeon("training_camp"), "Beat him and Gretta will open the gates properly for the first time.", "Побьёшь его, и Гретта впервые откроет тебе ворота по-настоящему."),
        LoreClue("who-sent-you", .building("tavern"), "The one telling them is Grotmund.", "Подсказывает Гротмунд."),
        LoreClue("who-sent-you", .spot("The Hanged Lantern"), "The lantern was left by the one before you.", "Фонарь оставил тот, кто был до тебя."),
        LoreClue("the-last-fight", .spot("Cracked Shore"), "to the same shore", "на тот же берег"),
        // What lies beside the trials
        LoreClue("scorched-mines", .spot("The Lost Cart"), "From here come the cart", "Отсюда и вагонетка"),
        LoreClue("scorched-mines", .spot("The Old Gallery"), "the sealed gallery", "запечатанная галерея"),
        LoreClue("volcanic-forge", .spot("The Old Mill"), "The fakes from the mill carry a brand too, only crooked.", "У подделок с мельницы клеймо тоже есть, только кривое."),
        LoreClue("fungal-grotto", .spot("Glow Pool"), "The Glow Pool and the Root Burrow on the map are its far shoots.", "Светящийся омут и Корневая нора на карте это его дальние побеги."),
        LoreClue("fungal-grotto", .spot("Root Burrow"), "The Glow Pool and the Root Burrow on the map are its far shoots.", "Светящийся омут и Корневая нора на карте это его дальние побеги."),
        LoreClue("frozen-abyss", .spot("Glacier Edge"), "Every spring there are more faces at the edge of the ice.", "Каждую весну у кромки льда лиц больше."),
        LoreClue("clockwork-citadel", .spot("The Great Wheel"), "The Great Wheel outside the wall is his pointer.", "Большое колесо за стеной это его стрелка."),
        LoreClue("realm-of-light", .spot("Buried Bell"), "The bell fell from here.", "Отсюда упал колокол."),
        LoreClue("abyssal-depths", .spot("The Wreck"), "it lies on the shoal", "он лежит на мели"),
        LoreClue("ulghara-the-devourer", .spot("The Wreck"), "The ship with the bones and the little finger she swallowed, held for twenty years and spat out.", "Корабль с костями и мизинцем она проглотила, продержала двадцать лет и выплюнула."),
        LoreClue("shadow-realm", .spot("The Hanged Lantern"), "A lantern hangs at the edge.", "На краю висит фонарь."),
        LoreClue("the-fallen-colossus", .spot("The Fallen Colossus"), "The letter is in its chest, behind the rivets", "Письмо у него в груди, за заклёпками"),
        LoreClue("buried-bell", .spot("Buried Bell"), "in a storm calls liars by name", "в грозу называет лжецов по именам"),
        LoreClue("thorgul-the-mine-foreman", .spot("The Old Gallery"), "he has heard picks working in the sealed gallery", "он слышит, как в запечатанной галерее работают кирки"),
        LoreClue("the-cutters-knife", .building("tavern"), "is a bookmark in a certain ledger", "служит закладкой в одной книге"),
        // Where the brood's sets come from
        LoreClue("fungal-grotto", .dungeon("fungal_grotto"), "The brood’s hydra sits here; Rot is cut from her.", "Здесь сидит гидра выводка, с неё шьют Гниль."),
        LoreClue("frozen-abyss", .dungeon("frozen_abyss"), "The brood’s wyvern is here; Frost is cut from her.", "Здесь же виверна выводка, с неё шьют Стужу."),
        LoreClue("shadow-realm", .dungeon("shadow_realm"), "The brood’s shadow dragon is here; Eclipse is cut from him.", "Здесь же теневой дракон выводка, с него шьют Затмение."),
        LoreClue("the-rot-sets", .dungeon("fungal_grotto"), "The hydra in the grotto", "Гидра в гроте"),
        LoreClue("the-frost-sets", .dungeon("frozen_abyss"), "The wyvern from the abyss", "Виверна из бездны"),
        LoreClue("the-eclipse-sets", .dungeon("shadow_realm"), "The dragon of the Shadow Realm", "Дракон Царства теней"),
        LoreClue("the-brood", .dungeon("fungal_grotto"), "the sets are cut from the hydra, the wyvern and the shadow one", "с гидры, виверны и теневого шьют сеты"),
        LoreClue("the-brood", .dungeon("frozen_abyss"), "the sets are cut from the hydra, the wyvern and the shadow one", "с гидры, виверны и теневого шьют сеты"),
        LoreClue("the-brood", .dungeon("shadow_realm"), "the sets are cut from the hydra, the wyvern and the shadow one", "с гидры, виверны и теневого шьют сеты"),
        LoreClue("the-brood", .spot("Horned Skull"), "The Horned Skull in the field is the first of the brood", "Рогатый череп в поле это первый из выводка"),
    ]
}

// MARK: - The way there

extension AppState {
    /// Leaves whatever is open for the place: the city's house, or the world map, which rides
    /// to the point and opens its card. `isOnWorldMap`: the map is the screen underneath.
    /// The Book's cover needs a moment to go away: a path changed under it is not drawn.
    func travel(to place: LorePlace, isOnWorldMap: Bool) {
        loreTravels += 1
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            switch place {
            case .building(let id):
                guard let route = cityBuildings.first(where: { $0.id == id })?.route else { return }
                go(to: route)
            case .spot, .dungeon, .dragon:
                worldGoal = place
                if !isOnWorldMap { go(to: .dungeonMap) }
            case .page:
                break
            }
        }
    }

    private func go(to route: AppRoute) {
        var path = NavigationPath()
        path.append(route)
        mainPath = path
    }
}
