//
//  HeroShouter.swift
//  Hexbound
//
//  Who shouts in a duel, when, and in whose voice (Art, 2026-12-30). What is shouted: `HeroShouts`.
//
//  It listens to the events of a round and picks the blows somebody shouts over. A shout depends on
//  what happened to the one who shouts: he struck, he was struck, his guard held, he is far ahead,
//  there is little left of him. The end of a fight has one voice: the winner's over the last blow, or
//  the loser's on his card, before it breaks (`DuelFinaleOverlay`).
//
//  Every choice comes from the duel's id, the round and the blow, and is made by roles (who struck,
//  who was struck), never by "me" and "him": in a live duel both players hear the same words from
//  the same mouth.
//

import Foundation

/// A hero's throat: his race and his sex. Monsters have none.
struct HeroVoice: Equatable {
    let race: CharacterOrigin
    let isFemale: Bool

    init(race: CharacterOrigin, isFemale: Bool) {
        self.race = race
        self.isFemale = isFemale
    }

    /// Nil when nobody knows his race: better silent than in a stranger's voice.
    init?(_ fighter: FighterProfile?) {
        guard let fighter, let race = fighter.origin ?? CharacterOrigin(inSkin: fighter.avatar) else { return nil }
        self.init(race: race, isFemale: fighter.isFemale || fighter.avatar?.contains("_f_") == true)
    }

    /// The voice's name in the recordings (`CAST` in `scripts/npc_voice/hero_shouts.py`).
    var slug: String { race.rawValue + (isFemale ? "f" : "m") }

    /// What `NPCVoice` is asked for: a man and a woman say the same line, each in a recording of their own.
    func asks(for shout: HeroShout) -> [String] { ["\(slug) \(shout.english)"] }
}

@MainActor
struct HeroShouter {
    /// Somebody opens his mouth.
    struct Call: Equatable {
        let side: DuelSide
        let moment: ShoutMoment
        let shout: HeroShout
        let voice: HeroVoice
    }

    /// How likely a blow is to be shouted over. The first one that lands in a fight always is.
    /// Set on 2,993 fights of the server's engine: about six shouts in a fight of nine rounds.
    private static let onCrit = 0.5, onHeavy = 0.35, onHit = 0.25, onGuard = 0.25
    /// Somebody has shouted this round already: let the dice be heard.
    private static let again = 0.3
    /// Against a monster the hero is alone with his jokes.
    private static let alone = 0.8
    /// Of the two who could shout over a blow that landed, the striker.
    private static let striker = 0.6
    /// The winner has the last word (else the loser has it, on his card); a monster has none to say.
    private static let winner = 0.5, overMonster = 0.85
    /// A blow this big is heavy, and who is so far ahead or so far gone says so, as shares of all HP.
    private static let heavy = 1.0 / 6, farAhead = 0.2, almostGone = 0.4
    /// How often he says it then, and how often a crit gets a line of its own. Who is winning comes up in
    /// three fights out of four this way, and at the end of every one.
    private static let onLead = 0.8, onLastLegs = 0.75, ofCrit = 0.7

    private let seed: String
    private let voices: [DuelSide: HeroVoice]
    /// False in a live duel: what my phone has heard before must not change what is said on both.
    private let remembers: Bool
    /// In this fight, whoever said it.
    private var said: Set<String> = []
    private var hasOpened = false
    /// The fight has had its last word.
    private var isOver = false

    /// The lines of the last fights: not again until the others have been said.
    private static var recent: [String] = []
    private static let memory = 40

    init(matchId: String, voices: [DuelSide: HeroVoice], remembers: Bool) {
        seed = matchId
        self.voices = voices
        self.remembers = remembers
    }

    /// The shouts of a round, by the index of the blow they go with. `full`: everybody's whole HP.
    mutating func listen(to events: [DiceEvent], round: Int, full: [DuelSide: Int]) -> [Int: Call] {
        guard !voices.isEmpty, !isOver else { return [:] }
        func share(_ side: DuelSide, _ hp: DiceHpSnap) -> Double {
            Double(max(0, side == .player ? hp.p : hp.o)) / Double(max(1, full[side] ?? 1))
        }
        // Who does not get up after this round; nobody, if both or neither.
        let dead: DuelSide? = events.last.flatMap { ($0.hp.o <= 0) == ($0.hp.p <= 0) ? nil : $0.hp.o <= 0 ? .enemy : .player }
        var calls: [Int: Call] = [:]
        var blow = 0
        for (index, event) in events.enumerated() where event.t == "strike" && event.out != "stunned" {
            blow += 1
            var dice = StageRNG(seed: "\(seed).\(round).\(blow)")
            let striker: DuelSide = event.from == "p" ? .player : .enemy
            let struck: DuelSide = event.from == "p" ? .enemy : .player
            let hasLanded = event.out != "blocked" && event.out != "miss"
            let his = share(striker, event.hp), left = share(struck, event.hp)

            if hasLanded, left <= 0 {
                // The last blow, unless what the dead man left behind kills the other too.
                guard dead == struck else { break }
                if dice.next() < (voices[struck] == nil ? Self.overMonster : Self.winner),
                   let call = pick(.won, for: striker, &dice) {
                    calls[index] = call
                    isOver = true
                }
                break
            }

            let isHeavy = Double(event.dmg ?? 0) >= Self.heavy * Double(full[struck] ?? 1)
            var chance = !hasLanded ? Self.onGuard : event.out == "crit" ? Self.onCrit : isHeavy ? Self.onHeavy : Self.onHit
            if hasLanded, !hasOpened { chance = 1 } else if !calls.isEmpty { chance *= Self.again }
            if voices.count == 1, chance < 1 { chance *= Self.alone }
            if hasLanded { hasOpened = true }
            guard dice.next() < chance else { continue }

            var who = hasLanded && dice.next() < Self.striker ? striker : struck
            if hasLanded, voices[who] == nil { who = who == striker ? struck : striker }
            let moment: ShoutMoment
            if !hasLanded {
                moment = .guarded
            } else if who == struck {
                moment = left < Self.almostGone && dice.next() < Self.onLastLegs ? .behind : .hurt
            } else if event.out == "crit", dice.next() < Self.ofCrit {
                moment = .crit
            } else {
                moment = his - left >= Self.farAhead && dice.next() < Self.onLead ? .ahead : .strike
            }
            calls[index] = pick(moment, for: who, &dice)
        }
        return calls
    }

    /// The end: whoever lost has the last word, if the winner has not had it.
    mutating func lastWords(of loser: DuelSide) -> Call? {
        guard !isOver else { return nil }
        isOver = true
        var dice = StageRNG(seed: "\(seed).end")
        return pick(.fallen, for: loser, &dice)
    }

    /// A line nobody has said in this fight, and one of the long unheard ones, if there is a choice.
    private mutating func pick(_ moment: ShoutMoment, for side: DuelSide, _ dice: inout StageRNG) -> Call? {
        let roll = dice.next()
        guard let voice = voices[side] else { return nil }
        let pool = (HeroShouts.book(of: voice.race)[moment] ?? []).filter { !said.contains($0.english) }
        let fresh = remembers ? pool.filter { !Self.recent.contains($0.english) } : pool
        let choice = fresh.isEmpty ? pool : fresh
        guard !choice.isEmpty else { return nil }
        let shout = choice[min(choice.count - 1, Int(roll * Double(choice.count)))]
        said.insert(shout.english)
        if remembers {
            Self.recent.append(shout.english)
            if Self.recent.count > Self.memory { Self.recent.removeFirst() }
        }
        return Call(side: side, moment: moment, shout: shout, voice: voice)
    }
}
