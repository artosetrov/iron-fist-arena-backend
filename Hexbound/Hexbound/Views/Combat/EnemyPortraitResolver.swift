//
//  EnemyPortraitResolver.swift
//  Hexbound
//
//  Shared portrait-asset lookup for combat views (classic and interactive).
//  Combat surfaces need to map a fighter's display name → bundled portrait
//  asset for two enemy categories that don't carry a character `skinKey`:
//    • Dungeon bosses — name is matched against `DungeonInfo.bosses`.
//    • Rush mobs       — name is slugified into `rush-<slug>-portrait`,
//                        with a `-full` fallback before giving up.
//
//  Single source of truth so `CombatDetailView` (classic) and
//  `InteractiveBattleView.DuelFighterCard` (interactive combat) render the
//  same enemy art instead of one of them silently falling back to a class
//  icon. Keep this lookup centralized here rather than duplicating slightly
//  different heuristics across combat views.
//
//  Every boss has two pieces of art: a portrait (head & shoulders) for
//  lists, medallions and result cards, and a full-body cutout for anything
//  that puts the boss on a stage (dungeon screen, dossier, dice combat).
//

import SwiftUI

/// The names of the Book for bosses that had others before 2026-12-26. The
/// server may still send an old one: its bundled training camp, a run opened
/// before the change. Their pictures keep the old names.
enum BossNames {
    private static let renamed = [
        "Arena Warden": "Bragg Bonebreaker",
        "Pyrax the Molten King": "Magroth the Molten King",
        "The Overgrowth": "Mycora, the Overgrowth",
        "Glacius the Eternal": "Iskarn the Eternal",
        "The Grand Engine": "Gyrrax, the Grand Engine",
        "The Heart of the Ray": "Lumenar, the Heart of the Ray",
        "Charybdis the Devourer": "Ulghara the Devourer",
        "The Whispering Dark": "Nyxul, the Whispering Dark",
    ]

    static func current(_ name: String) -> String { renamed[name] ?? name }
    /// The name his pictures go by.
    static func ofPictures(_ name: String) -> String { renamed.first { $0.value == name }?.key ?? name }
}

/// Resolves bundled portrait asset names for non-PvP enemies (dungeon
/// bosses, rush mobs). Both call sites must use this resolver — do not
/// duplicate the lookup heuristics inline in views.
@MainActor
enum EnemyPortraitResolver {

    /// Every dungeon known to the cache, or the bundled fallback list when
    /// the cache is cold.
    private static func dungeonSources(_ cache: GameDataCache) -> [DungeonInfo] {
        if let cached = cache.cachedDungeonList(), !cached.isEmpty {
            return cached
        }
        return DungeonInfo.fallback
    }

    /// Every boss by the name he goes by, with his dungeon; made once for a list. A fight asks who
    /// stands there each time its views are worked out, a rival of the arena included, and every time
    /// went through all the rosters.
    private static var roster: (listOf: Date?, bosses: [String: (boss: BossInfo, dungeon: String)])?

    private static func entry(_ name: String, _ cache: GameDataCache) -> (boss: BossInfo, dungeon: String)? {
        let listOf = cache.cachedDungeonList() == nil ? nil : cache.dungeonListFetchedAt
        if roster == nil || roster?.listOf != listOf {
            var bosses: [String: (boss: BossInfo, dungeon: String)] = [:]
            for dungeon in dungeonSources(cache) {
                for boss in dungeon.bosses {
                    let key = BossNames.current(boss.name).lowercased()
                    if bosses[key] == nil { bosses[key] = (boss, dungeon.id) }
                }
            }
            roster = (listOf, bosses)
        }
        return roster?.bosses[BossNames.current(name).lowercased()]
    }

    /// The dungeon boss whose name matches `name` (case-insensitive, exact).
    static func bossInfo(for name: String, cache: GameDataCache) -> BossInfo? {
        entry(name, cache)?.boss ?? WorldBeast.boss(named: name) ?? (KnotBoss.isNamed(name) ? KnotBoss.info : nil)
    }

    /// The dungeon whose roster holds this boss — picks its lair backdrop.
    static func dungeonId(forBossName name: String, cache: GameDataCache) -> String? {
        entry(name, cache)?.dungeon ?? WorldBeast.hall(forBossName: name) ?? (KnotBoss.isNamed(name) ? KnotBoss.hall : nil)
    }

    /// The opponent id a dungeon boss fight is started with
    /// ("Rusty Golem" → "boss_rusty_golem").
    static func opponentId(for boss: BossInfo) -> String {
        "boss_\(boss.name.lowercased().replacingOccurrences(of: " ", with: "_"))"
    }

    /// The boss behind a dungeon-fight `opponentId` — lets the battle screen
    /// paint the boss on its first frame, before `/match/start` answers.
    static func bossInfo(forOpponentId id: String, cache: GameDataCache) -> BossInfo? {
        if let beast = WorldBeast.bosses[id] { return beast }
        if id == KnotBoss.id { return KnotBoss.info }
        guard id.hasPrefix("boss_") else { return nil }
        for dungeon in dungeonSources(cache) {
            if let boss = dungeon.bosses.first(where: { opponentId(for: $0) == id }) {
                return boss
            }
        }
        return nil
    }

    /// Find the boss portrait asset by matching the fighter's name against
    /// every dungeon boss known to the cache (or the bundled fallback list
    /// when the cache is cold). Case-insensitive, exact-match.
    static func bossPortraitImage(for name: String, cache: GameDataCache) -> String? {
        guard let portrait = bossInfo(for: name, cache: cache)?.portraitImage else { return nil }
        // Callers check `UIImage(named:)` themselves; make sure a missing
        // On-Demand pack gets fetched and the view re-checks when it lands.
        _ = BossArtPacks.shared.revision
        if UIImage(named: portrait) == nil { BossArtPacks.shared.noteMissing(portrait) }
        return portrait
    }

    /// Portrait art for a boss (lists, medallions), falling back to the
    /// full-body art. nil when neither is bundled.
    static func portraitAsset(_ boss: BossInfo) -> String? {
        _ = BossArtPacks.shared.revision
        if UIImage(named: boss.portraitImage) != nil { return boss.portraitImage }
        if UIImage(named: boss.fullImage) != nil { return boss.fullImage }
        BossArtPacks.shared.noteMissing(boss.portraitImage)
        return nil
    }

    /// Full-body art for a boss (stage, dossier, combat), falling back to
    /// the portrait. nil when neither is bundled.
    static func fullBodyAsset(_ boss: BossInfo) -> String? {
        _ = BossArtPacks.shared.revision
        if UIImage(named: boss.fullImage) != nil { return boss.fullImage }
        if UIImage(named: boss.portraitImage) != nil { return boss.portraitImage }
        BossArtPacks.shared.noteMissing(boss.fullImage)
        return nil
    }

    /// Boss art named directly, without a `BossInfo` (the map's landmarks).
    /// nil until its On-Demand pack lands; asking for it starts the download.
    static func bossAsset(named asset: String) -> String? {
        _ = BossArtPacks.shared.revision
        if UIImage(named: asset) != nil { return asset }
        BossArtPacks.shared.noteMissing(asset)
        return nil
    }

    /// Derive a rush enemy portrait asset from the fighter's name.
    /// "Flame Sprite" → "rush-flame-sprite-portrait", with a `-full`
    /// fallback before returning nil. The slug strips apostrophes and
    /// the standalone word "of" (e.g. "Lord of Ash" → "lord-ash") so the
    /// asset catalog stays terse.
    static func rushEnemyPortrait(for name: String) -> String? {
        if let known = rushPortraits[name] { return known }
        let slug = name
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "of", with: "")
            .replacingOccurrences(of: "--", with: "-")
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let found = ["rush-\(slug)-portrait", "rush-\(slug)-full"].first { UIImage(named: $0) != nil }
        rushPortraits[name] = .some(found)
        return found
    }

    /// What was found for a name, "nothing" too: a picture that is not there is looked for on the disk
    /// every time it is asked for, and every rival of the arena was asked about on every pass.
    private static var rushPortraits: [String: String?] = [:]
}

// MARK: - Boss art packs (On-Demand Resources)

/// Art for the level-30+ dungeons (80 bosses, portrait + full) is not in the
/// app download, except the full art of each dungeon's last boss: the world
/// map shows it in chains to every hero from level 1. The rest of each
/// dungeon's imagesets in `Assets.xcassets/Bosses` carry an
/// On-Demand Resources tag (`boss-art-<dungeon>`), and the App Store serves
/// them separately. This class asks the system for those packs — ahead of
/// time for dungeons the hero is about to reach, and on demand whenever a view
/// finds boss art missing — and bumps `revision` when one lands so views that
/// read it re-resolve. Until then views show a dark silhouette. Debug builds
/// embed the packs, so a phone unplugged from Xcode has them too.
@MainActor
@Observable
final class BossArtPacks {
    static let shared = BossArtPacks()

    /// Bumped whenever a pack becomes available.
    private(set) var revision = 0

    /// Requests are held for the whole session: the system may purge a
    /// pack's files once its request is released.
    @ObservationIgnored private var held: [String: NSBundleResourceRequest] = [:]
    /// Requests the system is still loading, by tag. The completion handler
    /// looks its request up here instead of capturing it: the request type is
    /// not Sendable.
    @ObservationIgnored private var inFlight: [String: NSBundleResourceRequest] = [:]
    @ObservationIgnored private var lastAttempt: [String: Date] = [:]

    private struct Pack {
        let dungeon: String
        /// `dungeons.level_req` on 2026-12-16. Only decides when a pack is
        /// fetched ahead of time; a missing boss always fetches its own pack.
        let minLevel: Int
        /// `dungeons.is_active` on 2026-12-16. Inactive dungeons are fetched
        /// only on demand (e.g. after the admin turns one on).
        let prefetch: Bool
        let bosses: [String]

        var tag: String { "boss-art-" + dungeon.replacingOccurrences(of: "_", with: "-") }
    }

    /// Must match the `on-demand-resource-tags` set on the boss imagesets
    /// (the last boss's `-full` has none).
    private static let packs: [Pack] = [
        Pack(dungeon: "fungal_grotto", minLevel: 30, prefetch: true, bosses: [
            "spore-sprite", "mushroom-brute", "vine-strangler", "poison-toad", "mycelium-golem",
            "rot-witch", "fungal-hydra", "sporeling-hive-mind", "blight-treant", "the-overgrowth",
        ]),
        Pack(dungeon: "scorched_mines", minLevel: 35, prefetch: true, bosses: [
            "ember-rat", "magma-slime", "mine-foreman", "lava-beetle", "cinder-elemental",
            "soot-dragon-whelp", "obsidian-guardian", "flame-witch", "infernal-siege-engine", "pyrax-the-molten-king",
        ]),
        Pack(dungeon: "frozen_abyss", minLevel: 40, prefetch: true, bosses: [
            "frost-wisp", "ice-wolf", "glacier-troll", "frozen-sentinel", "blizzard-harpy",
            "crystal-golem", "frost-wyvern", "ice-lich", "permafrost-colossus", "glacius-the-eternal",
        ]),
        Pack(dungeon: "clockwork_citadel", minLevel: 42, prefetch: false, bosses: [
            "gear-sprite", "clockwork-hound", "piston-golem", "sawblade-dancer", "tesla-turret",
            "steam-knight", "gear-dragon", "grand-mechanist", "siege-automaton", "the-grand-engine",
        ]),
        Pack(dungeon: "realm_of_light", minLevel: 45, prefetch: true, bosses: [
            "light-sprite", "radiant-archer", "crystal-beast", "solar-monk", "golden-golem",
            "seraph-guardian", "prism-dragon", "light-weaver", "solar-colossus", "the-heart-of-the-ray",
        ]),
        Pack(dungeon: "abyssal_depths", minLevel: 46, prefetch: false, bosses: [
            "depth-crawler", "angler-horror", "coral-golem", "siren", "kraken-spawn",
            "abyssal-leviathan", "deep-sea-dragon", "drowned-admiral", "tidal-colossus", "charybdis-the-devourer",
        ]),
        Pack(dungeon: "infernal_throne", minLevel: 50, prefetch: false, bosses: [
            "imp-swarm", "hellhound-alpha", "flame-demoness", "iron-demon", "pit-fiend",
            "soul-reaver", "infernal-dragon", "dark-seraph", "the-throne-guardian", "archfiend-malachar",
        ]),
        Pack(dungeon: "shadow_realm", minLevel: 50, prefetch: true, bosses: [
            "shadow-wisp", "dark-stalker", "void-spider", "shade-knight", "eclipse-wolf",
            "nightborne-mage", "abyss-hydra", "shadow-dragon", "void-colossus", "the-whispering-dark",
        ]),
    ]

    /// Packs are fetched this many levels before their dungeon unlocks.
    private static let lookahead = 5

    /// Boss slug ("ice-lich") → pack tag.
    private static let tagByBoss: [String: String] = {
        var map: [String: String] = [:]
        for pack in packs {
            for boss in pack.bosses { map[boss] = pack.tag }
        }
        return map
    }()

    /// The pack holding `asset` ("boss-ice-lich-portrait"), if it is in one.
    static func tag(forAsset asset: String) -> String? {
        guard asset.hasPrefix("boss-") else { return nil }
        var name = Substring(asset.dropFirst("boss-".count))
        for suffix in ["-portrait", "-full"] where name.hasSuffix(suffix) {
            name = name.dropLast(suffix.count)
            break
        }
        return tagByBoss[String(name)]
    }

    /// Fetch, in the background, the packs of active dungeons the hero has
    /// reached or will reach within `lookahead` levels.
    func prefetch(heroLevel: Int) {
        for pack in Self.packs where pack.prefetch && pack.minLevel <= heroLevel + Self.lookahead {
            request(pack.tag, urgent: false)
        }
    }

    /// A view found no art for `asset`: fetch its pack now, if it has one.
    func noteMissing(_ asset: String) {
        guard let tag = Self.tag(forAsset: asset) else { return }
        request(tag, urgent: true)
    }

    private func request(_ tag: String, urgent: Bool) {
        guard held[tag] == nil, inFlight[tag] == nil else { return }
        // Offline or out of space: don't retry on every frame.
        if let last = lastAttempt[tag], Date().timeIntervalSince(last) < 30 { return }
        lastAttempt[tag] = Date()

        let request = NSBundleResourceRequest(tags: [tag])
        request.loadingPriority = urgent ? NSBundleResourceRequestLoadingPriorityUrgent : 0.5
        inFlight[tag] = request
        request.beginAccessingResources { [weak self] error in
            Task { @MainActor in
                guard let self, let request = self.inFlight.removeValue(forKey: tag) else { return }
                guard error == nil else {
                    #if DEBUG
                    print("[BossArtPacks] \(tag) failed: \(error?.localizedDescription ?? "")")
                    #endif
                    return
                }
                self.held[tag] = request
                // Keep a pack the hero has already used over other ODR content.
                Bundle.main.setPreservationPriority(0.9, forTags: [tag])
                self.revision += 1
            }
        }
    }
}
