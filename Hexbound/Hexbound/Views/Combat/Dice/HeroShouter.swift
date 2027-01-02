//
//  HeroShouter.swift
//  Hexbound
//
//  Who shouts in a duel, when, and in whose voice (Art, 2026-12-30). What is shouted: `HeroShouts`.
//
//  Not over every blow (Art, the same day: "cool, but not every blow, only when there are crits or
//  runes and so on"). A plain hit and a plain block pass in silence. A hero opens his mouth over
//    • a crit, his own or one he has taken, and a crit his guard has stopped;
//    • a blow with a rune in it: the striker's when it bites, the guard's when it holds;
//    • the blow that leaves one of them with little life, or far ahead, for the first time;
//    • the end, which has one voice: the winner's over the last blow, or the loser's on his card,
//      before it breaks (`DuelFinaleOverlay`).
//  And after a round with a shout in it he mostly holds his tongue for one: with a rune on every
//  face there would be a shout over every blow again.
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
    /// He has skin, guts and blood to be threatened with.
    var hasFlesh: Bool { race != .skeleton }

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
        /// What drew it, the end of somebody included.
        var isCrit = false
        /// The blood on his bubble: none when his guard has held.
        var stain: HeroCry.Stain? { moment == .guarded ? nil : isCrit ? .crit : .hit }
    }

    /// How likely such a blow is to be shouted over. The first of them in a fight always is.
    /// Set on 9,000 fights of the server's engine, without runes, with a few and with many.
    private static let onCrit = 0.8, onRune = 0.5, onStoppedCrit = 0.3
    /// Little is left of him, or he is far ahead, for the first time in the fight.
    private static let onLastLegs = 0.6, onLead = 0.5
    /// Somebody has shouted in the round before; and in this one: let the dice be heard.
    private static let afterRound = 0.3, sameRound = 0.12
    /// Of the two who could shout over a blow that landed, the striker.
    private static let striker = 0.6
    /// A crit's own line, else one for any good blow.
    private static let ofCrit = 0.7
    /// The winner has the last word (else the loser has it, on his card); a monster has none to say.
    private static let winner = 0.5, overMonster = 0.85
    /// What "far ahead" and "little left" are, as shares of all HP.
    private static let farAhead = 0.25, almostGone = 0.35

    private let seed: String
    private let voices: [DuelSide: HeroVoice]
    /// False in a live duel: what my phone has heard before must not change what is said on both.
    private let remembers: Bool
    /// In this fight, whoever said it.
    private var said: Set<String> = []
    private var hasOpened = false
    /// Each of these is news once.
    private var onHisLastLegs: Set<DuelSide> = [], inTheLead: Set<DuelSide> = []
    /// The last round somebody shouted in.
    private var spokeIn = Int.min / 2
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
            let left = share(struck, event.hp)

            if hasLanded, left <= 0 {
                // The last blow, unless what the dead man left behind kills the other too.
                guard dead == struck else { break }
                if dice.next() < (voices[struck] == nil ? Self.overMonster : Self.winner),
                   let call = pick(.won, for: striker, isCrit: true, &dice) {
                    calls[index] = call
                    isOver = true
                }
                break
            }

            let isCrit = event.out == "crit"
            let runes = RunesInBlow(at: index, in: events)
            // News of the fight, heard or not: next time it is none.
            let isLastLegs = hasLanded && left < Self.almostGone && onHisLastLegs.insert(struck).inserted
            let isLead = hasLanded && share(striker, event.hp) - left >= Self.farAhead && inTheLead.insert(striker).inserted

            var chance: Double
            if isLastLegs, voices[struck] != nil {
                chance = Self.onLastLegs
            } else if isLead, voices[striker] != nil {
                chance = Self.onLead
            } else {
                chance = switch (hasLanded, isCrit) {
                case (true, true): Self.onCrit
                case (true, false): runes.strike == nil ? 0 : Self.onRune
                // A blow to the head is a crit when it gets through.
                case (false, _): runes.guarding != nil ? Self.onRune : event.zone == .head ? Self.onStoppedCrit : 0
                }
                // Nobody to say it: a monster's guard has held.
                if !hasLanded, voices[struck] == nil { chance = 0 }
            }
            guard chance > 0 else { continue }
            if !hasOpened { chance = 1 }
            if spokeIn == round { chance *= Self.sameRound } else if spokeIn == round - 1, !isLastLegs { chance *= Self.afterRound }
            guard dice.next() < chance else { continue }

            var who = hasLanded && dice.next() < Self.striker ? striker : struck
            let moment: ShoutMoment
            if isLastLegs, voices[struck] != nil {
                (who, moment) = (struck, .behind)
            } else if isLead, voices[striker] != nil {
                (who, moment) = (striker, .ahead)
            } else if !hasLanded {
                (who, moment) = (struck, .guarded)
            } else {
                if voices[who] == nil { who = who == striker ? struck : striker }
                moment = who == struck ? .hurt : isCrit && dice.next() < Self.ofCrit ? .crit : .strike
            }
            guard let call = pick(moment, for: who, isCrit: isCrit, &dice) else { continue }
            calls[index] = call
            hasOpened = true
            spokeIn = round
        }
        return calls
    }

    /// The end: whoever lost has the last word, if the winner has not had it.
    mutating func lastWords(of loser: DuelSide) -> Call? {
        guard !isOver else { return nil }
        isOver = true
        var dice = StageRNG(seed: "\(seed).end")
        return pick(.fallen, for: loser, isCrit: true, &dice)
    }

    /// A line nobody has said in this fight, and one of the long unheard ones, if there is a choice.
    /// Of skin and guts he speaks to a hero who has some: a monster may be of iron, fire or bone.
    private mutating func pick(_ moment: ShoutMoment, for side: DuelSide, isCrit: Bool, _ dice: inout StageRNG) -> Call? {
        let roll = dice.next()
        guard let voice = voices[side] else { return nil }
        let hasFlesh = voices[side == .player ? .enemy : .player]?.hasFlesh ?? false
        let pool = (HeroShouts.book(of: voice.race)[moment] ?? []).filter {
            !said.contains($0.english) && (hasFlesh || !$0.needsFlesh)
        }
        // All of them heard lately: the one that was longest ago.
        let fresh = remembers ? pool.filter { !Self.recent.contains($0.english) } : pool
        let stale = pool.min { (Self.recent.lastIndex(of: $0.english) ?? 0) < (Self.recent.lastIndex(of: $1.english) ?? 0) }
        guard let shout = fresh.isEmpty ? stale : fresh[min(fresh.count - 1, Int(roll * Double(fresh.count)))] else { return nil }
        said.insert(shout.english)
        if remembers {
            Self.recent.append(shout.english)
            if Self.recent.count > Self.memory { Self.recent.removeFirst() }
        }
        return Call(side: side, moment: moment, shout: shout, voice: voice, isCrit: isCrit)
    }
}
