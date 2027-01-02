//
//  LiveDuelModels.swift
//  Hexbound
//
//  Live duels: a challenge or a friend's duel where both players throw for
//  themselves (docs/06_game_systems/LIVE_DUELS.md; server: lib/game/live-duel.ts).
//
//    POST /api/pvp/live/presence  — "I am in the city": who calls me now
//    POST /api/pvp/live/join      — sit down at a table that keeps my chair
//    POST /api/pvp/live/decline   — not now: his shadow takes my seat
//    POST /api/pvp/live/solo      — the owner stops waiting: the shadow takes the seat
//    POST /api/pvp/live/ready     — Ready, in the hall: the fight begins when both have said it
//    GET  /api/pvp/live/state     — the table from my seat (shape of /pvp/match/start)
//    POST /api/pvp/live/act       — the round's one die change, hidden until the clash
//    POST /api/pvp/live/lock      — FIGHT; the clash comes when both have said it
//    GET  /api/pvp/live/round     — what became of a round
//    POST /api/pvp/live/leave     — the far seat gets up: his shadow fights on
//    POST /api/pvp/live/result    — how it ended, from my seat
//
//  The match is the same one /pvp/match/start opens: its kind, its pay and its
//  rating are untouched. "Live" only says who throws for the far seat.
//

import Foundation

/// How a duel screen comes to a live table that it did not open itself.
enum LiveDuelEntry: Hashable, Codable, Sendable {
    /// A table already open keeps my chair: sit down at it. `isFriendly`: nothing is at stake there.
    case join(matchId: String, isFriendly: Bool = false)
    /// I sent a challenge and wait for the answer; accepted, I sit down at its table.
    case call(challengeId: String)
}

/// The chairs and the clocks of a live duel, read from my seat.
struct LiveStatus: Decodable, Sendable, Equatable {
    /// "p" = the table is mine (I opened the duel), "o" = I sat down at it.
    let seat: String
    /// The far seat's player has sat down.
    let joined: Bool
    /// absent | declined | left | unready: the server throws for my rival.
    let shadow: String?
    /// Not nil: the server throws for me. I kept silent in the hall too long (`unready`)
    /// or went away; the duel goes on without me.
    var gone: String? = nil
    /// I have said FIGHT this round.
    let locked: Bool
    let rivalLocked: Bool
    /// What is left of the round; nil when nobody is waited for.
    let roundMs: Int?
    /// How long the chair is still kept; nil once it is taken or given up.
    let joinMs: Int?
    /// finished | walkout | expired; nil while it is fought.
    let over: String?
    /// The hall: how long both may still say Ready; nil outside it.
    var readyMs: Int? = nil
    /// I have said Ready, and so has the rival.
    var ready: Bool? = nil
    var rivalReady: Bool? = nil

    var ownsTable: Bool { seat == "p" }
    /// The far seat is still awaited.
    var awaitsRival: Bool { !joined && shadow == nil && over == nil }
    /// Both stand in the hall and the fight has not begun.
    var inHall: Bool { joined && shadow == nil && gone == nil && over == nil && readyMs != nil }
}

struct LiveMatchRequest: Encodable, Sendable {
    let matchId: String
    /// Sitting down: this app has the hall and can say Ready. Nil is left out of the body.
    var hall: Bool? = nil
    /// Sitting down: this app gives the Ready button to whoever sits down, the sender of a
    /// challenge too. Without it the server counts a challenge's sender as Ready on arrival,
    /// for the apps up to 1.0.7 (22) that left him without the button.
    var saysReady: Bool? = nil
}

/// The answer to Ready.
struct LiveReadyResponse: Decodable, Sendable {
    let ready: Bool?
    let live: LiveStatus?
}

struct LiveLockRequest: Encodable, Sendable {
    let matchId: String
    let round: Int
    /// A picked face, sent with FIGHT. Nil is left out of the body.
    var action: DiceActionDTO? = nil
}

/// The answer to FIGHT and to "what became of this round".
struct LiveRoundResponse: Decodable, Sendable {
    /// False: the round is still open, the rival has not said FIGHT.
    let resolved: Bool
    let round: Int
    let events: [DiceEvent]?
    let dice: DiceMatchView?
    let matchFinished: Bool?
    let winnerId: String?
    /// The table has gone further than this round: show it as it stands.
    let resync: Bool?
    let live: LiveStatus?
}

struct LiveLeaveResponse: Decodable, Sendable {
    let left: Bool?
    let declined: Bool?
}

/// `/pvp/match/complete` from the far seat: the duel is settled, the result is read elsewhere.
struct LiveSettleAck: Decodable, Sendable {
    let settled: Bool?
}

/// `/pvp/live/result`: the result once it is settled, or "not yet".
enum LiveResultAnswer: Decodable {
    case pending
    case ready(CombatData)

    private enum Keys: String, CodingKey { case pending }

    init(from decoder: Decoder) throws {
        let keyed = try decoder.container(keyedBy: Keys.self)
        if (try? keyed.decode(Bool.self, forKey: .pending)) == true {
            self = .pending
        } else {
            self = .ready(try CombatData(from: decoder))
        }
    }
}

// MARK: - Presence

struct LivePresenceRequest: Encodable, Sendable {
    let characterId: String
    /// A challenge I sent and wait on. Nil is left out of the body.
    var watchChallenge: String? = nil
}

/// Whoever calls me to a table.
struct LiveCaller: Decodable, Sendable, Equatable {
    let id: String
    let characterName: String
    let characterClass: String
    let origin: String?
    let level: Int
    let avatar: String?
    let pvpRating: Int?

    // `class` is a Swift keyword; the other names follow convertFromSnakeCase.
    enum CodingKeys: String, CodingKey {
        case id, characterName
        case characterClass = "class"
        case origin, level, avatar, pvpRating
    }

    var classEnum: CharacterClass { CharacterClass(rawValue: characterClass) ?? .warrior }
    var hint: DuelRivalHint {
        DuelRivalHint(name: characterName, level: level, characterClass: classEnum, avatar: avatar)
    }
}

/// A call that rings right now.
struct LiveCall: Decodable, Sendable, Equatable, Identifiable {
    let id: String
    /// "table": a duel is open and keeps my chair. "challenge": a challenge sent a
    /// moment ago by somebody still waiting.
    let type: String
    /// friendly | challenge
    let kind: String
    let matchId: String?
    let challengeId: String?
    let from: LiveCaller
    /// How long it still rings, as the server counted it.
    let msLeft: Int

    var isFriendly: Bool { kind == "friendly" }
}

/// A challenge I sent and wait on.
struct LiveWatch: Decodable, Sendable, Equatable {
    /// pending | accepted | declined | cancelled | expired | completed
    let status: String
    /// The duel it opened, once accepted.
    let matchId: String?
    let rivalOnline: Bool
}

struct LivePresenceResponse: Decodable, Sendable {
    let calls: [LiveCall]
    let watch: LiveWatch?
    /// When the server wants to hear from the app again.
    let everyMs: Int?
}
