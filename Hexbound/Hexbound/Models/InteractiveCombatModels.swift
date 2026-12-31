//
//  InteractiveCombatModels.swift
//  Hexbound
//
//  Interactive Combat v1 — DTOs for match lifecycle endpoints:
//    POST /api/pvp/match/start    — begin an in-progress match
//    POST /api/pvp/strike         — resolve one round (player + AI counter)
//    POST /api/pvp/match/complete — finalize: ELO + rewards
//  Additive, feature-flagged on server. Does NOT replace existing CombatData.
//

import Foundation

// MARK: - Body Zone

/// Three zones for attack / defense pick in Predict window.
/// Must match backend `BodyZone` in balance.ts.
enum InteractiveBodyZone: String, Codable, CaseIterable, Sendable {
    case head
    case chest
    case legs
}

// MARK: - Match Start

// NOTE: APIClient sets JSONDecoder.keyDecodingStrategy = .convertFromSnakeCase
// and JSONEncoder.keyEncodingStrategy = .convertToSnakeCase. Per
// `Hexbound/CLAUDE.md` CodingKeys-vs-convertFromSnakeCase rule: do NOT
// redeclare CodingKeys with snake_case raw values — that bypasses the
// strategy and causes `keyNotFound` failures (e.g. "Decode: missing
// 'match_id'"). Only define CodingKeys when renaming is required
// (e.g. `class` is a Swift keyword → must map explicitly).

struct InteractiveMatchStartRequest: Encodable, Sendable {
    let characterId: String
    let opponentId: String
    /// "pvp" | "bot" | "dungeon_boss" — drives server-side fork. Backward-
    /// compatible: server infers from opponent_id prefix when omitted, but
    /// sending explicitly avoids the heuristic.
    let opponentType: String?
    /// Required when `opponentType == "dungeon_boss"`. Points at the active
    /// DungeonRun the boss belongs to.
    let dungeonRunId: String?
    /// Arena revenge (2026-12-20): the revenge entry this duel spends. The
    /// server checks it belongs to us and is against `opponentId`.
    var revengeId: String? = nil
    /// Guild-hall challenge (2026-12-20): the challenge this duel accepts.
    var challengeId: String? = nil
    /// A friend's duel link (2026-12-24): the code it carried. Even sides,
    /// nothing at stake.
    var friendCode: String? = nil
    /// The fight of a place beyond the wall (the Crossroads, 2026-12-26): the go
    /// `/world/deeds/start` opened there. It has paid for the fight; nothing of
    /// the arena moves, and a win pays what the place pays.
    var deedSessionId: String? = nil
    /// Today's free rematch: the match just lost by a hair to this same rival.
    /// The server refuses it rather than charge for it.
    var rematchOf: String? = nil
    /// A challenge or a friend's duel: keep a chair for the rival if he is in the
    /// game right now (`LiveStatus` in the answer says whether one is kept).
    var live: Bool? = nil
    /// This app has the hall of a live duel and can say Ready there (`LiveDuelHall`).
    var hall: Bool? = nil
}

/// Who a duel is against, for the duel header before `/match/start` answers
/// when the rival isn't in the arena's opponent list (a revenge, a challenge).
struct DuelRivalHint: Hashable, Codable, Sendable {
    let name: String
    let level: Int
    let characterClass: CharacterClass
    let avatar: String?
}

struct InteractiveCharacterSnapshot: Decodable, Sendable {
    let id: String
    let characterName: String?
    let characterClass: String?
    let origin: String?
    let level: Int?
    let avatar: String?
    /// Worn portrait frame key; nil for bots, bosses and heroes without one.
    let frame: String?
    /// The hall behind him (`HeroHall` key); nil = his class's room.
    let heroHall: String?
    /// The nests round his dice (`DiceNest`); nil = his hall's.
    let diceNest: String?
    /// A hero of the arena with no player behind him; nil from old servers.
    let isBot: Bool?
    /// Whether that player is in the game now; nil for bots and old servers.
    let isOnline: Bool?
    /// What he is seen fighting with; nil for monsters, bots without a hero, old servers.
    let worn: FighterWorn?
    /// `male` / `female`; nil for monsters and old servers.
    let gender: String?
    let maxHp: Int
    let currentHp: Int

    enum CodingKeys: String, CodingKey {
        case id
        case characterName
        case characterClass = "class"
        case origin, level, avatar, frame, heroHall, diceNest, isBot, isOnline, worn, gender
        case maxHp
        case currentHp
    }
}

/// The weapon a fighter strikes with and the piece over each zone (`worn-look.ts`);
/// a nil piece = nothing worn there.
struct FighterWorn: Decodable, Equatable, Sendable {
    struct Piece: Decodable, Equatable, Sendable {
        let name: String
        let rarity: ItemRarity?
        let imageKey: String?
        let imageUrl: String?
    }

    var weapon: Piece?
    var head: Piece?
    var chest: Piece?
    var legs: Piece?

    func piece(over zone: DiceZone) -> Piece? {
        switch zone {
        case .head: return head
        case .chest: return chest
        case .legs: return legs
        }
    }

    /// The art is on the phone, cut and unpacked, before the first blow asks for it.
    @MainActor func prefetch() {
        for piece in [weapon, head, chest, legs].compactMap({ $0 }) {
            Task {
                guard await AssetManager.shared.fetchIfNeeded(key: piece.imageKey, url: piece.imageUrl) != nil else { return }
                await ItemImageView.unpack(piece.imageKey)
            }
        }
    }
}

struct InteractiveMatchStaminaInfo: Decodable, Sendable {
    let current: Int
    let max: Int
}

struct InteractiveMatchStartResponse: Decodable, Sendable {
    let matchId: String
    let maxRounds: Int
    let timeoutAt: String
    let attacker: InteractiveCharacterSnapshot
    let defender: InteractiveCharacterSnapshot
    let stamina: InteractiveMatchStaminaInfo
    let actives: InteractiveActivesState?
    /// Combat v2 — what the player is about to read: a ghost of the real
    /// defender (with its recent attack zones as the read-strip) or a bot
    /// personality with its tell. Optional: pre-v2 servers omit it.
    let opponentRead: InteractiveOpponentRead?
}

// MARK: - Opponent Read (Combat v2)

/// Mirror of `describePolicy()` in backend `lib/game/zone-policy.ts`.
struct InteractiveOpponentRead: Decodable, Sendable {
    /// "ghost" (plays like its owner) | "bot" (personality).
    let kind: String
    /// "aggressor" | "turtle" | "rhythm" — nil for a ghost.
    let personality: String?
    /// One-line player-facing tell, e.g. "Goes for the head. Greedy after a crit."
    let hint: String
    /// Recent attack zones, oldest first. Empty for bots and fresh ghosts.
    let pattern: [InteractiveBodyZone]
}

// MARK: - Active Slot Snapshot (Phase 3)

/// Mirror of ActiveSlotSnapshot from backend pvp/strike/route.ts (Phase 4.B).
/// A snapshot is either a `.talent` (node_id + cooldown-gated) or a `.consumable`
/// (consumable_type + 1/battle, gated by `consumed`).
///
/// Fired-talent slot sets `cooldownRemaining = cooldownMax`; fired-consumable
/// sets `consumed = true`. Tick-down of talent cooldowns happens each round.
///
/// Forward-compat: `kind` defaults to `.talent`, `consumableType` + `consumed`
/// default to `nil` / `false` so in-flight pre-4.B matches still decode.
struct InteractiveActiveSlotSnapshot: Decodable, Sendable, Hashable, Identifiable {
    var id: Int { slotIndex }
    let slotIndex: Int
    let kind: ActiveSlotKind
    /// `nil` when kind == .consumable.
    /// UUID string — `passive_nodes.id` is a `String @id @default(uuid())`
    /// in Prisma, NOT an integer. Decoding as Int crashes /match/start with
    /// "type mismatch Int at actives.p1.[0].nodeId" the moment any talent
    /// is equipped (real incident 2026-04-14).
    let nodeId: String?
    /// `nil` when kind == .consumable.
    let nodeKey: String?
    /// Set only when kind == .consumable (e.g. `health_potion_medium`).
    let consumableType: String?
    let name: String
    let icon: String?
    let actionType: String?
    let cooldownMax: Int
    let magnitude: Double
    let cooldownRemaining: Int
    /// Consumables only — true after the one-shot fired this duel.
    let consumed: Bool

    var isConsumable: Bool { kind == .consumable }
    var isTalent: Bool { kind == .talent }

    /// Ready-to-fire gate. Talents: off cooldown + has action. Consumables:
    /// not yet consumed this match.
    var isReady: Bool {
        if kind == .consumable {
            return !consumed
        }
        return cooldownRemaining == 0 && actionType != nil
    }

    var talentAction: TalentSlotAction? {
        guard let raw = actionType else { return nil }
        return TalentSlotAction(rawValue: raw)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: DecodingKey.self)
        slotIndex = try c.decode(Int.self, forKey: .slotIndex)
        kind = (try? c.decode(ActiveSlotKind.self, forKey: .kind)) ?? .talent
        nodeId = try c.decodeIfPresent(String.self, forKey: .nodeId)
        nodeKey = try c.decodeIfPresent(String.self, forKey: .nodeKey)
        consumableType = try c.decodeIfPresent(String.self, forKey: .consumableType)
        name = try c.decode(String.self, forKey: .name)
        icon = try c.decodeIfPresent(String.self, forKey: .icon)
        actionType = try c.decodeIfPresent(String.self, forKey: .actionType)
        cooldownMax = (try? c.decode(Int.self, forKey: .cooldownMax)) ?? 0
        magnitude = (try? c.decode(Double.self, forKey: .magnitude)) ?? 0
        cooldownRemaining = (try? c.decode(Int.self, forKey: .cooldownRemaining)) ?? 0
        consumed = (try? c.decode(Bool.self, forKey: .consumed)) ?? false
    }

    private enum DecodingKey: String, CodingKey {
        case slotIndex, kind, nodeId, nodeKey, consumableType
        case name, icon, actionType
        case cooldownMax, magnitude, cooldownRemaining, consumed
    }
}

struct InteractiveActivesState: Decodable, Sendable {
    let p1: [InteractiveActiveSlotSnapshot]
    let p2: [InteractiveActiveSlotSnapshot]
}

struct InteractiveRecoverableStrikePayload: Decodable, Sendable {
    let code: String
    let actives: InteractiveActivesState?
    let removedConsumableType: String?
}

// MARK: - Strike Request (v2 — match-aware)

struct InteractiveStrikeRequest: Encodable, Sendable {
    let matchId: String
    let attackerZone: InteractiveBodyZone
    let defenderZone: InteractiveBodyZone
    /// Phase 3 — optional slot index (0..2) to fire an active this round.
    let playerActiveSlot: Int?
}

// MARK: - Strike Response (v2 — two turns + server-authoritative HP)

/// Mirrors backend `Turn` shape returned from resolveSingleStrike.
struct InteractiveStrikeTurn: Decodable, Sendable {
    let turnNumber: Int?
    let attackerId: String?
    let damage: Int
    let isCrit: Bool?
    let isDodge: Bool?
    let isMiss: Bool?
    let defenderHpAfter: Int?
    let targetZone: String?
    let defendZone: String?
    let skillUsed: String?
    let skillKey: String?
    let damageType: String?
    let healAmount: Int?
    /// Server-applied status (poison / bleed / burn / etc.) — drives status
    /// VFX + SFX in CombatFXAssetMap. Nil when no status fired this round.
    let statusApplied: String?
    /// Combat v2 — server verdict: "crit" | "hit" | "blocked" | "miss" |
    /// "dodge" | "none" (the side never swung this round). Nil on v1 servers;
    /// `InteractiveStrikeOutcome.classify` prefers it when present.
    let outcome: String?
    /// Combat v2 — damage the DEFENDER dealt back (head into a block). Already
    /// applied to the attacker's HP server-side; shown in the log only.
    let counterDamage: Int?
    /// Combat v2 — legs landed: the defender's block is void next round.
    let opensDefender: Bool?
}

/// Combat v2 — whose block is ignored NEXT round (legs landed this round).
struct InteractiveOpenedState: Decodable, Sendable {
    let player: Bool
    let opponent: Bool
}

struct InteractiveOpponentZones: Decodable, Sendable {
    let attack: InteractiveBodyZone
    let defend: InteractiveBodyZone
}

struct InteractiveStrikeResponse: Decodable, Sendable {
    let matchId: String
    let strikeIndex: Int
    let playerStrike: InteractiveStrikeTurn
    let opponentStrike: InteractiveStrikeTurn?
    let attackerHp: Int
    let defenderHp: Int
    let oppZones: InteractiveOpponentZones
    let matchFinished: Bool
    let winnerId: String?
    /// Phase 3 — refreshed active-slot state for both players (with cooldowns).
    let actives: InteractiveActivesState?
    /// Phase 3 — echoes the slot_index fired this round (nil = no active used).
    let playerActiveFired: Int?
    /// Phase 3 — action_type label that fired, for HUD floating-text feedback.
    let playerActiveLabel: String?
    /// Phase 3.B — opponent AI fired this slot_index (nil = no active used).
    let opponentActiveFired: Int?
    /// Phase 3.B — opponent action_type label that fired.
    let opponentActiveLabel: String?
    /// Phase 4.B — consumable_type string if the player fired a health potion
    /// this round (e.g. `health_potion_medium`). Used by the combat HUD to
    /// render a "Potion used!" banner distinct from talent-fire feedback.
    let playerConsumableFired: String?
    /// Phase 4.B — consumable_type string if the opponent AI fired a potion.
    /// Note: in Phase 4.B the AI intentionally never fires consumables (player
    /// inventory only), so this will always be nil today — reserved for Phase 5+.
    let opponentConsumableFired: String?
    /// Combat v2 — who swung first this round: "player" | "opponent" (AGI).
    let initiative: String?
    /// Combat v2 — whose block is void next round.
    let opened: InteractiveOpenedState?
    /// Combat v2 — server flag echo; false/nil means legacy stance rules.
    let zoneMatrixV2: Bool?
}

// MARK: - Match Complete

struct InteractiveMatchCompleteRequest: Encodable, Sendable {
    let matchId: String
}

/// `/pvp/match/forfeit`: the player left an arena duel — it is lost now.
struct ForfeitRequest: Encodable, Sendable {
    let matchId: String
}

struct ForfeitResponse: Decodable, Sendable {
    let forfeited: Bool
    let ratingBefore: Int
    let ratingAfter: Int
    let ratingChange: Int
}

extension CombatData {
    /// The provisional result of a duel the player walked out of: a loss with
    /// the rating the server took for it, no rewards.
    func withForfeit(ratingChange: Int?, before: Int?, after: Int?) -> CombatData {
        let r = result
        let info = CombatResultInfo(
            isWin: false, winnerId: r.winnerId, goldReward: 0, xpReward: 0, turnsTaken: r.turnsTaken,
            ratingChange: ratingChange, ratingBefore: before, ratingAfter: after, tierChange: nil,
            firstWinBonus: nil, leveledUp: nil, newLevel: nil, statPointsAwarded: nil, passivePointsAwarded: nil)
        return CombatData(player: player, enemy: enemy, combatLog: combatLog, result: info,
                          rewards: rewards, loot: [], source: source, matchId: matchId,
                          stamina: stamina, postCombatHp: postCombatHp, dungeon: dungeon)
    }
}

// /pvp/match/complete returns a CombatData-compatible payload, decoded directly
// via `APIClient.shared.post(...): CombatData` — no separate DTO needed.

// MARK: - Outcome Taxonomy (client-side derivation)

/// 9-outcome taxonomy from COMBAT_MECHANIC_SPEC.md §3.3.
/// Derived from the Turn DTO — backend doesn't tag this explicitly,
/// so the client classifies for Reveal animation + toast copy.
enum InteractiveStrikeOutcome: String, Sendable {
    case miss
    case dodge
    case glancing
    case hit
    case antiRead
    case crit
    case execute
    case blocked
    case fatigue

    var label: String {
        switch self {
        case .miss: return tr("MISS", "ПРОМАХ")
        case .dodge: return tr("DODGE", "УКЛОН")
        case .glancing: return tr("GLANCING", "ВСКОЛЬЗЬ")
        case .hit: return tr("HIT", "УДАР")
        case .antiRead: return tr("ANTI-READ", "КОНТРА")
        case .crit: return tr("CRIT", "КРИТ")
        case .execute: return tr("EXECUTE", "ДОБИВАНИЕ")
        case .blocked: return tr("BLOCKED", "БЛОК")
        case .fatigue: return tr("FATIGUE", "УСТАЛОСТЬ")
        }
    }

    static func classify(turn: InteractiveStrikeTurn,
                         attackerZone: InteractiveBodyZone,
                         defenderZone: InteractiveBodyZone,
                         baseExpected: Double = 0) -> InteractiveStrikeOutcome {
        // Combat v2 — the server tags the verdict; trust it when present.
        // "none" (fell before swinging) has no case of its own yet → blocked.
        if let server = turn.outcome {
            switch server {
            case "crit": return .crit
            case "blocked", "none": return .blocked
            case "miss": return .miss
            case "dodge": return .dodge
            case "hit": return .hit
            default: break
            }
        }
        if turn.isMiss == true { return .miss }
        if turn.isDodge == true { return .dodge }
        if let key = turn.skillKey?.lowercased(), key.contains("execute") {
            return .execute
        }
        if turn.damage <= 0 {
            return .blocked
        }
        if turn.isCrit == true { return .crit }

        let mismatch = attackerZone != defenderZone
        if baseExpected > 0 {
            let ratio = Double(turn.damage) / baseExpected
            if mismatch && ratio >= 1.5 { return .antiRead }
            if ratio < 0.25 { return .glancing }
        }
        return .hit
    }
}

// MARK: - Match State (client-owned)

/// Server is authoritative on HP (read from /strike response).
/// Client keeps a local mirror for the UI + animation history.
struct InteractiveMatchState: Sendable {
    var matchId: String
    let attackerId: String
    let defenderId: String
    var attackerHp: Int
    var defenderHp: Int
    let attackerMaxHp: Int
    let defenderMaxHp: Int
    var strikes: [InteractiveStrikeTurn] = []
    /// Server-authoritative terminal state. Needed for max-round wins where
    /// both fighters may still be alive and HP alone can't infer the winner.
    var serverFinished: Bool = false
    var serverWinnerId: String? = nil

    var isFinished: Bool {
        serverFinished || attackerHp <= 0 || defenderHp <= 0
    }

    var winnerId: String? {
        if let serverWinnerId {
            return serverWinnerId
        }
        if defenderHp <= 0 { return attackerId }
        if attackerHp <= 0 { return defenderId }
        return nil
    }
}
