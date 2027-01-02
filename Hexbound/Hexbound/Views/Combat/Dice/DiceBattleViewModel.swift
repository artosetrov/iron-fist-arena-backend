//
//  DiceBattleViewModel.swift
//  Hexbound
//
//  Dice combat — match lifecycle + round choreography.
//  Spec: docs/06_game_systems/DICE_RUNES_DESIGN.md, prototype "Hexbound Dice Duel".
//
//  Flow per round:
//    dice land (tumble) → .decide: the choice modal opens (`DiceChoiceModal`),
//    the player may spend Focus once (reroll 2 / another body part 4) → FIGHT
//    (or the timer) → /pvp/dice/resolve →
//    replay the server's ordered events (enemy action, DoTs, omen, stance,
//    both strikes, runes) → next round's dice tumble in.
//  The server is authoritative for every number; this VM only animates.
//
//  Live duel (LIVE_DUELS.md): a challenge or a friend's duel whose rival is in
//  the game is fought by both players. The same flow, three calls swapped:
//  the table is read from /pvp/live/state (or joined), a die change goes to
//  /pvp/live/act, FIGHT to /pvp/live/lock, and the round comes when both have
//  said it. Before round 1 the curtain stays shut until the rival sits down.
//
//  3D table (DICE_3D_THROW.md): when the screen shows DiceTableScene the
//  dice are thrown by the player at round start, rerolls hop, set faces turn
//  over and strikes lunge on the table — the same server faces, just staged
//  in 3D. Without a table (Reduce Motion) the 2D lanes tumble as before.
//

import Foundation
import SwiftUI

@MainActor
@Observable
final class DiceBattleViewModel {

    // MARK: - Phase

    enum Phase: Equatable {
        case intro                          // waiting for /match/start
        case decide                         // player may act; no clock (see startTimer)
        case busy                           // act / resolve in flight or animating
        case ending                         // KO landed — VICTORY / DEFEAT card
        case completing                     // /match/complete in flight
        case finished(winnerId: String)
        case unavailable
        case error(message: String)

        var isDeciding: Bool { if case .decide = self { return true }; return false }
    }

    enum Slot: Hashable { case pa, pd, oa, od, oa2 }

    struct Chip: Equatable {
        enum Style: Equatable { case wait, crit, hit, pierce, blocked, miss }
        var text: String
        var detail: String?
        var style: Style
        var big: Bool = false
    }

    /// The defender's guard die, turned into a shield over their portrait while a strike flies in.
    struct StrikeShield: Equatable, Identifiable {
        enum Stage: Equatable { case up, clang, broken, gone }
        let id = UUID()
        let side: DuelSide
        /// What covers the zone the guard die shows.
        let cover: GuardCover
        /// The shield of the defender's class.
        let art: GuardShieldArt
        var stage: Stage
    }

    /// What lands on a portrait (`DiceImpactView` plays it): a blow with its number,
    /// a blocked blow, a status taking hold, a tick of lasting damage.
    struct Splat: Equatable, Identifiable {
        enum Kind: Equatable {
            /// A strike that went through: burst, shards, the number.
            case hit
            /// A strike the shield took: sparks, a ring, dust and stone — no blood, no number.
            case blocked
            /// A status taking hold (frozen, stunned): the element's burst, no number.
            case status
            /// Poison, fire or a bleed taking its due at the top of a round.
            case tick
            /// What a protecting rune threw back at the one who struck.
            case answer
            /// HP given back: only the number, green.
            case mend
        }
        let id = UUID()
        let side: DuelSide
        let damage: Int
        let crit: Bool
        var element: DiceStrikeElement = .blood
        var kind: Kind = .hit
        /// A rune's spirit stands in it, his or the other's; the blow itself is a spirit.
        var hasSpirit = false
        var isSpiritsBlow = false
        /// When it landed: the effect is drawn from the clock.
        let started = Date()
        /// The shards' courses come from this, so a redraw never reshuffles them.
        let seed = UInt64.random(in: 1...UInt64.max)
    }

    /// What a blow leaves on a portrait until the fight is over.
    struct StrikeMark: Equatable, Identifiable {
        let id = UUID()
        let element: DiceStrikeElement
        /// A crit also cracks the portrait.
        let cracked: Bool
        /// Where, from the portrait's centre, in portrait widths.
        let offset: CGSize
        /// The crack's turn, in degrees.
        let turn: Double
        /// Which of the element's painted marks, and how it lies: mirrored or not,
        /// a little bigger or smaller, a little turned — so no two marks repeat.
        var variant: Int = 0
        var mirrored = false
        var size: Double = 1
        var tilt: Double = 0
    }

    /// A die of the player's and the face it should show.
    struct FacePick: Equatable {
        let kind: DiceKind
        let face: Int
    }

    /// Why one of the player's dice can't be changed this round.
    enum ChoiceLock: Equatable {
        /// Frost holds the attack die.
        case frozen
        /// Three mugs of the blue: the blood throws the attack die.
        case flooded
        /// You are stunned: no strike to aim.
        case stunned
        /// Your guard is broken: no zone blocks, so Focus on it is thrown away.
        case guardBroken
        /// They are stunned: nothing to guard against.
        case noStrike
        /// The round's one change is made.
        case acted
    }

    struct Banner: Equatable, Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String?
    }

    // MARK: - Observable state

    var phase: Phase = .intro
    private(set) var match: DiceMatchView?
    /// Faces currently drawn (follows the server roll, plus mid-animation changes).
    var shown: DiceRollView?
    var tumbling: Set<Slot> = []
    var pulses: [Slot: Int] = [:]
    var changed: Set<Slot> = []
    var lunging: Slot?
    var activeLane: DuelSide?

    var attackerProfile: FighterProfile?
    var defenderProfile: FighterProfile?
    var playerHp: Int
    var playerMaxHp: Int
    var enemyHp: Int
    var enemyMaxHp: Int
    var playerFocus: Int = 0
    var enemyFocus: Int = 0
    var focusMax: Int = 5
    /// Focus won with every socket already taken, counted per side: the full row flares.
    private(set) var focusBrims: [DuelSide: Int] = [:]

    var chipP = Chip(text: "—", style: .wait)
    var chipO = Chip(text: "—", style: .wait)
    var hint: String = ""
    var banner: Banner?
    var timeRemaining: Double = 8
    var windowSeconds: Double = 8
    var autoMode: Bool = false
    /// The round's choice modal is up (`DiceChoiceModal`): after the dice land,
    /// until FIGHT. AUTO never opens it.
    private(set) var choosing = false
    /// The other face the player picked for one of their dice. Shown as if it
    /// had happened; the Focus is spent on FIGHT.
    private(set) var pick: FacePick?
    /// The turn's last seconds, 3…1, while its clock runs (`runsClock`); else nil.
    private(set) var countdown: Int?
    /// "Leave the fight?" is up: the clock waits.
    @ObservationIgnored var clockPaused = false
    /// One line in the modal that outranks its own hint: what was refused and why.
    private(set) var choiceNote: String?
    /// The Focus the player just tried to spend and doesn't have. Shown in
    /// crystals, not in words (`DiceChoiceModal`); clears itself.
    struct FocusRefusal: Equatable {
        let id: Int
        let kind: DiceKind
        /// The body part they tapped; nil = Reroll.
        let face: Int?
        let cost: Int
    }
    private(set) var focusRefusal: FocusRefusal?
    /// Refusals so far: each one shakes the crystals again.
    private(set) var focusRefusals = 0
    /// "Drink it for N gold?" is up.
    var confirmsPotion = false
    /// The skip asks first: it costs gems and ends the fight.
    var confirmsSkip = false
    /// Taps on the potion the hero couldn't pay for: each one shakes its price.
    private(set) var potionRefusals = 0
    /// Drunk this fight (also when the server's answer to it was lost).
    private var potionDrunk = false
    var endWon: Bool?

    /// The dice wait in the tray for the player's throw (3D table only).
    var awaitingThrow = false
    /// The curtain opening over the table (arena fights): both hero cards, then
    /// the curtain parts and they fly into the portraits.
    var versusBeat = false
    /// The arena has shown the cards and shut the curtain on them: here it only
    /// parts, and both fighters already stand in their corners.
    var shutCurtain: CharacterOrigin?
    /// The rival's race as the fight opened: the server's answer must not change a
    /// curtain that already hangs.
    private(set) var curtainRace = CharacterOrigin.human
    /// Off while the curtain's cards are still flying: the field portraits
    /// show only once the cards land on them.
    var portraitsLanded = true
    /// The end of the fight on stage: the loser's card flies to the centre and
    /// shatters, the emblem of a won or a lost fight plays; the result screen opens after it.
    struct Finale: Equatable {
        let won: Bool
        let loser: DuelSide
        /// The player walked out: the defeat came from leaving.
        var forfeited = false
        /// What the loser says on his card before it breaks.
        var lastWords: LastWords?
    }
    var finale: Finale?
    /// Who falls at the end of the round being played: the server has said it, the screen not yet.
    private(set) var falling: DuelSide?
    /// A line, how loud it is said (nil: it has no recording) and the time it takes: his voice, or
    /// the reading of it.
    struct LastWords: Equatable {
        let line: NPCLine
        let track: VoiceTrack?
        let seconds: Double
    }
    /// The leave request is in flight (the flag button waits).
    private(set) var forfeiting = false
    /// /match/start has been silent for a beat: the Connecting pill shows.
    private(set) var slowStart = false
    /// The player landed at least one crit (the result screen's crit star).
    private var playerLandedCrit = false
    /// `startMatch` ran (onAppear can fire twice).
    private var started = false
    /// The defender's table — the mat under the 3D dice.
    var tableMat: DiceTableMat
    /// 3D table unless Reduce Motion is on (then the 2D lanes).
    let prefers3DTable: Bool
    /// The stage while it is on screen, the 3D table or a guardian's lair; nil = 2D lanes.
    @ObservationIgnored weak var table: (any DiceStage)?
    /// The townsfolk at the sides of an arena table; nil in a dungeon and with Reduce Motion.
    let stands: DuelStands?
    /// Off since 2026-12-25 (Art: "the boss fight must be on dice, like the arena"): every
    /// guardian is fought on the arena's table. The lair stays in the code for later.
    private static let fightsInLairs = false
    /// This guardian is fought in her own room, not on the table (`LairDuelView`).
    /// Falls back to the table when Metal can't draw it.
    var lairDuel: Bool

    // MARK: Live duel

    /// The chairs and the clocks as the server last told them; nil = the duel is
    /// fought against the server's hand.
    private(set) var live: LiveStatus?
    /// What the shut curtain waits for.
    enum LiveWait: Equatable {
        /// I called somebody out: his answer.
        case answer
        /// My table is open: the rival sitting down at it.
        case rival
    }
    private(set) var liveWait: LiveWait?
    /// My call was taken up and I am sitting down at its table: the hall says so and
    /// offers no button meanwhile. True only while the wait for his answer is still up
    /// (`open` takes it down). It was a flag nobody lowered, so whoever had sent the
    /// challenge stood in the hall with no Ready button and was taken for keeping silent.
    var callAnswered: Bool { callTaken && liveWait == .answer }
    private var callTaken = false
    /// When that wait runs out, by this device's clock, and how long it is in all.
    private(set) var liveWaitEnds: Date?
    private(set) var liveWaitSpan: Double = 30
    /// The hall of a live duel (`LiveDuelHall`): where the two stand before the fight.
    /// Nil while somebody is still awaited (`liveWait`) and once the fight is on.
    enum HallStage: Equatable {
        /// The rival has come: the wall is broken before my eyes.
        case breaking
        /// Both stand on their stones and each says Ready.
        case gathered
        /// The rival kept silent too long, or ran: he is taken, his shadow stands on his stone.
        case taken
        /// Three, two, one.
        case counting
    }
    private(set) var hallStage: HallStage?
    /// I have said Ready, and so has the rival.
    private(set) var hallReady = false
    private(set) var hallRivalReady = false
    /// When the hall's time is up, by this device's clock.
    private(set) var hallEnds: Date?
    /// The digit of the count before the curtain.
    private(set) var hallCount: Int?
    /// The player would rather not watch the wall come down.
    @ObservationIgnored private var hallSkipped = false
    /// When the wall began to break.
    @ObservationIgnored private var hallBroke: Date?
    /// The rival has said FIGHT this round and waits for me.
    private(set) var rivalReady = false
    /// I have said FIGHT and the rival has not yet.
    private(set) var awaitingRival = false
    /// Why the screen closes without a fight ("No answer", "Too late"): told on
    /// the ribbon in place of "Match failed".
    struct ExitNote: Equatable {
        let title: String
        let subtitle: String
    }
    private(set) var exitNote: ExitNote?
    /// The shadow's coming has been told.
    @ObservationIgnored private var shadowTold = false
    /// The player stopped waiting for an answer.
    @ObservationIgnored private var leftTheCall = false

    var finalCombatData: CombatData?
    /// A nest fell out of the boss: `NestDropView` holds the way out until it is answered.
    private(set) var nestDrop: DiceNestWon?
    @ObservationIgnored private var nestAnswer: CheckedContinuation<Void, Never>?
    /// A finger of the Right Hand fell out of it: `FingerDropView`, after the nest.
    private(set) var boneDrop: FingerWon?
    @ObservationIgnored private var boneAnswer: CheckedContinuation<Void, Never>?
    private(set) var stats = (dealt: 0, taken: 0, spent: 0)

    // VFX — same managers / popups the classic interactive screen uses.
    let vfxManager = CombatVFXManager()
    let fxImageManager = CombatFXImageManager()
    var playerAvatarPos = CGPoint(x: 0.25, y: 0.22)
    var enemyAvatarPos = CGPoint(x: 0.75, y: 0.22)
    var playerSlideX: CGFloat = 0
    var enemySlideX: CGFloat = 0
    var playerFlash = false
    var enemyFlash = false
    var damagePopups: [DamagePopup] = []
    /// Duel on the full 3D table: strikes fly into the portraits.
    var strikeShield: StrikeShield?
    /// The striker's own weapon over their portrait, and the mage's bolt on its way.
    var strikeWeapon: StrikeWeapon?
    var strikeBolt: StrikeBolt?
    /// The spirits of the runes that fire (`RuneSpiritFX.swift`), each over somebody's
    /// portrait or on its way there; and what a protecting one throws back.
    private(set) var runeMoments: [RuneMoment] = []
    private(set) var runeSwarm: RuneSwarm?
    /// What is landing on the portraits right now (each drops itself when it is over).
    var splats: [Splat] = []
    /// What the blows have left on each portrait: the last three marks.
    var strikeMarks: [DuelSide: [StrikeMark]] = [:]
    /// How many marks each portrait has taken (they alternate sides).
    @ObservationIgnored private var markCounts: [DuelSide: Int] = [:]
    /// Bumped on a hit — that portrait shakes.
    var portraitShakes: [DuelSide: Int] = [:]
    /// What each side is shouting right now (`HeroCryBubble` beside his portrait).
    private(set) var cries: [DuelSide: HeroCry] = [:]
    /// Who shouts and when; nil until the fighters are known.
    @ObservationIgnored private var shouter: HeroShouter?
    /// When the shout that is being said is over.
    @ObservationIgnored private var cryEnds = Date.distantPast
    @ObservationIgnored private var cryTask: Task<Void, Never>?
    /// The blow that just landed, for the screen-wide impact layer (flash,
    /// shock ring, crit freeze) and the screen shake (Art, 2026-12-20: "a kick
    /// from every little animation").
    var impact: DuelImpact?
    /// Portrait frames in window coordinates, published by the duel layout. Empty
    /// (boss fights, the 2D lanes) = the attack die lunges at the guard die instead.
    @ObservationIgnored var portraitFrames: [DuelSide: CGRect] = [:]

    // MARK: - Config / private

    private var runeInfo: [String: DiceRuneInfo] = [:]
    private var matchId: String = ""
    /// Debug builds: the fight opens on this roll, no server asked (`DuelPreviewView`).
    @ObservationIgnored var previewMatch: DiceMatchView?
    /// …with the fighters' voices in it: off, or every other scene's pictures would get bubbles.
    @ObservationIgnored var previewShouts = false
    /// …and before it the curtain waits as in a live duel, until `previewArrive()`.
    @ObservationIgnored var previewWait: LiveWait?
    @ObservationIgnored private var previewArrived = false
    /// Pictures only: the awaited one sits down.
    func previewArrive() { previewArrived = true }
    /// Pictures only: the one I called has taken it up, and I am on my way to his table.
    func previewAnswered() { callTaken = true }
    /// Pictures only: the hall as it stands at one moment, held for as long as the picture takes.
    func previewHall(_ stage: HallStage?, ready: Bool = false, rivalReady: Bool = false, count: Int? = nil,
                     shadow: Bool = false) {
        if stage != nil {
            liveWait = nil
            liveWaitEnds = nil
        }
        hallStage = stage
        hallReady = ready
        hallRivalReady = rivalReady
        hallCount = count
        hallEnds = stage == .gathered ? Date().addingTimeInterval(17) : nil
        if shadow {
            live = LiveStatus(seat: "p", joined: true, shadow: "unready", locked: false, rivalLocked: false,
                              roundMs: nil, joinMs: nil, over: nil)
        }
    }
    /// Pictures only: the rival has said FIGHT and waits (the ribbon's RIVAL READY).
    func previewRivalReady() { rivalReady = true }
    /// Pictures only: I have said FIGHT and the rival has not (the rival's CHOOSING tag).
    func previewRivalChooses() {
        rivalReady = false
        awaitingRival = true
    }
    private let appState: AppState
    private let attackerCharacterId: String
    private let defenderCharacterId: String
    let opponentType: InteractiveOpponentType
    let dungeonRunId: String?
    /// Arena revenge: the revenge entry this duel spends (server-checked).
    let revengeId: String?
    /// Guild-hall challenge: the challenge this duel accepts (server-checked).
    let challengeId: String?
    /// A friend's duel link: its code (server-checked). No rating, no rewards.
    let friendCode: String?
    /// The fight of a place beyond the wall (the Crossroads): the go opened there
    /// (server-checked). The same duel as the arena's; no rating, the place pays.
    let deedSessionId: String?
    /// Today's free rematch: the match just lost by a hair (server-checked).
    let rematchOf: String?
    /// A live duel this screen did not open itself: a table that keeps my chair,
    /// or a challenge I sent and wait on.
    let liveEntry: LiveDuelEntry?
    private var timerTask: Task<Void, Never>?
    private var liveWatchTask: Task<Void, Never>?
    private var flowTask: Task<Void, Never>?
    private var completeTask: Task<Void, Never>?

    private var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    init(appState: AppState,
         attackerCharacterId: String,
         defenderCharacterId: String,
         attackerMaxHp: Int,
         defenderMaxHp: Int,
         opponentType: InteractiveOpponentType,
         dungeonRunId: String?,
         revengeId: String? = nil,
         challengeId: String? = nil,
         friendCode: String? = nil,
         deedSessionId: String? = nil,
         rematchOf: String? = nil,
         liveEntry: LiveDuelEntry? = nil,
         attackerProfile: FighterProfile?,
         defenderProfile: FighterProfile?) {
        self.appState = appState
        self.attackerCharacterId = attackerCharacterId
        self.defenderCharacterId = defenderCharacterId
        self.opponentType = opponentType
        self.dungeonRunId = dungeonRunId
        self.revengeId = revengeId
        self.challengeId = challengeId
        self.friendCode = friendCode
        self.deedSessionId = deedSessionId
        self.rematchOf = rematchOf
        self.liveEntry = liveEntry
        self.attackerProfile = attackerProfile
        self.defenderProfile = defenderProfile
        self.playerHp = attackerMaxHp
        self.playerMaxHp = attackerMaxHp
        self.enemyHp = defenderMaxHp
        self.enemyMaxHp = defenderMaxHp
        self.prefers3DTable = !UIAccessibility.isReduceMotionEnabled
        self.tableMat = DiceTableMat.resolve(serverKey: nil, opponentType: opponentType,
                                             defenderClass: defenderProfile?.characterClass)
        // The arena's own people; a place beyond the wall has no witnesses, nor has a player who sent them home
        // (Settings → Graphics).
        self.stands = (opponentType == .pvp || opponentType == .bot) && deedSessionId == nil
            && !UIAccessibility.isReduceMotionEnabled && GraphicsLoad.seatsCrowd
            ? DuelStands(mine: attackerProfile?.race, theirs: defenderProfile?.race) : nil
        self.lairDuel = Self.fightsInLairs && opponentType == .descent && defenderCharacterId == "descent_maggots"
            && !UIAccessibility.isReduceMotionEnabled
    }

    // MARK: - Derived

    var round: Int { match?.round ?? 1 }
    var maxRounds: Int { match?.maxRounds ?? 15 }
    var playerStrikesFirst: Bool { match?.playerFirst ?? true }
    var enemyName: String { defenderProfile?.name ?? tr("Enemy", "Враг") }
    var rerollCost: Int { match?.rules.rerollCost ?? 2 }
    var setFaceCost: Int { match?.rules.setFaceCost ?? 4 }
    var hasActed: Bool { match?.acted != nil }
    var playerFrozen: Bool { match?.p.frozen ?? false }

    /// Fatigue label for the round strip (+15% per round after round 10).
    var fatigueLabel: String? {
        guard round > 10 else { return nil }
        return "+\((round - 10) * 15)%"
    }

    var canAct: Bool {
        phase.isDeciding && !hasActed && playerFocus >= rerollCost
    }

    // MARK: - The round's choice

    /// Something in the choice window can be pressed and paid for. If not, it stays
    /// closed and the round is fought as rolled (Art, 2026-12-25: "if I can't press
    /// anything, don't open it at all").
    var offersChoice: Bool {
        if focusPotion != nil, canPayPotion, playerFocus < focusMax { return true }
        return playerFocus >= min(rerollCost, setFaceCost)
            && (choiceLock(.attack) == nil || choiceLock(.guardDie) == nil)
    }

    /// The rival is no hero: a boss, a beast, a creature of the Descent.
    var fightsMonster: Bool { opponentType != .pvp && opponentType != .bot }

    /// A turn against another player's hero is timed. Never in a lesson, and never
    /// with VoiceOver: the window can't be read out in fifteen seconds. A live
    /// duel is always timed: somebody is waiting, and the server's own clock runs.
    private var runsClock: Bool {
        guard opponentType == .pvp, choosing, !GuideManager.shared.isRunning else { return false }
        return isLive || !UIAccessibility.isVoiceOverRunning
    }

    /// A turn's length. VoiceOver gets the most a live round's server clock leaves room for.
    private var choiceSeconds: Double {
        isLive && UIAccessibility.isVoiceOverRunning ? 25 : MotionConstants.choiceClock
    }

    // MARK: Live duel, read

    /// Both players throw for themselves (or the far seat's shadow does, once he is gone).
    var isLive: Bool { live != nil }
    /// The server throws for the far seat: he never came, said no, or went away.
    var foughtByShadow: Bool { live?.shadow != nil }
    /// I sat down at somebody's table: leaving it loses nothing by itself, my shadow fights on.
    var sitsAtFarSeat: Bool { live?.seat == "o" }
    /// Nothing is at stake in this duel.
    var isUnrated: Bool {
        if friendCode != nil || deedSessionId != nil { return true }
        if case .join(_, let isFriendly)? = liveEntry { return isFriendly }
        return false
    }
    /// A challenge or a friend's duel: the server may keep a chair for the rival.
    private var mayBeLive: Bool { liveEntry != nil || challengeId != nil || friendCode != nil }
    /// The curtain stays shut: somebody is awaited, or the server has not yet said
    /// whether this duel is a live one.
    var curtainHolds: Bool {
        if liveWait != nil || hallStage != nil { return true }
        guard mayBeLive, case .intro = phase else { return false }
        return match == nil
    }
    /// The hall is on the screen: somebody is awaited in it, or the two stand in it.
    var showsHall: Bool { liveWait != nil || hallStage != nil }
    /// The rival's shadow stands on his stone: he was taken in the hall.
    var hallRivalTaken: Bool { hallStage != nil && live?.shadow != nil }
    /// What is left of the wait at the curtain, 0…1.
    func liveWaitFraction(at now: Date = Date()) -> Double {
        guard let liveWaitEnds, liveWaitSpan > 0 else { return 0 }
        return max(0, min(1, liveWaitEnds.timeIntervalSince(now) / liveWaitSpan))
    }

    func choiceLock(_ kind: DiceKind) -> ChoiceLock? {
        if kind == .attack {
            if match?.p.stunned == true { return .stunned }
            if match?.p.frozen == true { return .frozen }
            if match?.drink?.bloodThrows == true { return .flooded }
        } else {
            if match?.o.stunned == true { return .noStrike }
            if match?.p.opened == true { return .guardBroken }
        }
        return hasActed ? .acted : nil
    }

    /// The face a die of the player's would show on FIGHT: the picked one, else the rolled one.
    func chosenFace(_ kind: DiceKind) -> Int {
        if let pick, pick.kind == kind { return pick.face }
        return face(kind == .attack ? .pa : .pd) ?? 0
    }

    /// Same zone and same rune as the face showing: setting it would change nothing.
    func isRolled(_ kind: DiceKind, face other: Int) -> Bool {
        let now = face(kind == .attack ? .pa : .pd) ?? 0
        let runes = kind == .attack ? match?.p.atk : match?.p.grd
        let key: (Int) -> String? = { runes?[safe: $0] ?? nil }
        return DiceZone.of(face: other) == DiceZone.of(face: now) && key(other) == key(now)
    }

    /// The rune key on a face of one of the player's dice.
    func playerRuneKey(_ kind: DiceKind, face: Int) -> String? {
        (kind == .attack ? match?.p.atk : match?.p.grd)?[safe: face] ?? nil
    }

    /// What the chosen faces come to, all of it the server's numbers.
    /// Your strike, for the face chosen on the attack die.
    var chosenStrike: DiceStrikePreview? {
        guard let pick, pick.kind == .attack else { return match?.preview.p }
        return match?.facePreview?.a[safe: pick.face]
    }

    /// Their strike, for the face chosen on the guard die.
    var chosenIncoming: DiceStrikePreview? {
        guard let pick, pick.kind == .guardDie else { return match?.preview.o }
        return match?.facePreview?.d[safe: pick.face]
    }

    /// The enraged boss's second strike; nil without one, or from an older server.
    var chosenSecond: DiceStrikePreview? {
        guard let pick, pick.kind == .guardDie else { return match?.preview.o2 }
        return match?.facePreview?.d2?[safe: pick.face]
    }

    /// Round 1 in the guided tutorial's terms (its lines follow the server's preview).
    var guideContext: GuideBattleContext {
        GuideBattleContext(
            yourOut: match?.preview.p?.out,
            yourDamage: match?.preview.p?.expected ?? 0,
            theirOut: match?.preview.o?.out,
            theirDamage: match?.preview.o?.expected ?? 0,
            canReroll: canAct && choiceLock(.attack) == nil,
            rerollCost: rerollCost
        )
    }

    func face(_ slot: Slot) -> Int? {
        guard let s = shown else { return nil }
        switch slot {
        case .pa: return s.p.a
        case .pd: return s.p.d
        case .oa: return s.o.a
        case .od: return s.o.d
        case .oa2: return s.o.a2
        }
    }

    /// Rune key on the face a slot currently shows.
    func runeKey(_ slot: Slot) -> String? {
        guard let m = match, let f = face(slot), (0..<6).contains(f) else { return nil }
        switch slot {
        case .pa: return m.p.atk[safe: f] ?? nil
        case .pd: return m.p.grd[safe: f] ?? nil
        case .oa, .oa2: return m.o.atk[safe: f] ?? nil
        case .od: return m.o.grd[safe: f] ?? nil
        }
    }

    func runeAsset(_ slot: Slot) -> String? { Self.asset(for: runeKey(slot), info: runeInfo) }

    /// How a slot's dice look: the owner's class emblems and a frame skin
    /// picked per match and fighter (cosmetic only; stable for the match).
    func diceLook(_ slot: Slot) -> DiceLook {
        let mine = slot == .pa || slot == .pd
        let fighterId = mine ? attackerCharacterId : defenderCharacterId
        let characterClass = (mine ? attackerProfile?.characterClass : defenderProfile?.characterClass)
            ?? (mine ? appState.currentCharacter?.characterClass : nil)
            ?? .warrior
        return DiceLook(skin: DiceSkin.pick(matchId: matchId, fighterId: fighterId),
                        characterClass: characterClass)
    }

    func faceRunes(_ slot: Slot) -> [String?] {
        guard let m = match else { return [] }
        let keys: [String?]
        switch slot {
        case .pa: keys = m.p.atk
        case .pd: keys = m.p.grd
        case .oa, .oa2: keys = m.o.atk
        case .od: keys = m.o.grd
        }
        return keys.map { Self.asset(for: $0, info: runeInfo) }
    }

    func rune(_ key: String?) -> DiceRuneInfo? { key.flatMap { runeInfo[$0] } }

    static func asset(for key: String?, info: [String: DiceRuneInfo]) -> String? {
        guard let key else { return nil }
        return info[key]?.asset ?? "rune-" + key.replacingOccurrences(of: ".", with: "-")
    }

    // MARK: - Lifecycle

    /// Arena fights open on the VS beat; bosses have their own entrance.
    private var opensOnStage: Bool { opponentType == .pvp || opponentType == .bot }
    /// …and with the 3D table that beat is the curtain (`DuelCurtainIntro`).
    var opensWithCurtain: Bool { opensOnStage && prefers3DTable }

    /// The table is built behind the curtain; a fast server can answer first.
    /// Without the wait round 1 would be rolled on the 2D lanes nobody sees.
    private func waitForTable() async {
        guard prefers3DTable else { return }
        var waited = 0
        while table == nil, waited < 100, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(30))
            waited += 1
        }
    }

    func startMatch() {
        guard case .intro = phase, !started else { return }
        started = true
        PerfTrace.shared.begin(.fightOpen)
        // The blow's sounds are in memory before the first strike (no file I/O on the
        // hit). Data only: this is 44 takes, too many to hold as prepared players.
        SFXManager.shared.preloadData([.swingWhoosh, .bodyThud, .woodSplinter, .teethClatter, .boneCrunch,
                                       .debrisSettle, .scorchSizzle, .boltZap, .frostCrackle, .acidHiss,
                                       .hitPhysical, .hitMagical, .hitCritical, .combatShield, .combatBlock, .combatMiss,
                                       .focusEmpty, .potionUse, .countDrum, .turnOver, .goblinSnort])
        if prefers3DTable, !lairDuel { SFXManager.shared.preloadData(RuneSpirit.sounds) }
        if stands != nil {
            SFXManager.shared.preloadData([.standsCheer, .standsBoo, .vegToss, .vegSplat, .vegThud, .vegBone])
        }
        // The fight opens at once (latency pass 2026-12-17): VS slams in, the
        // dice can be picked up, and /match/start runs underneath. The pill
        // only shows if the server is still silent after a beat.
        if opensOnStage {
            curtainRace = shutCurtain ?? defenderProfile?.race ?? .human
            versusBeat = true
            if prefers3DTable, shutCurtain == nil { portraitsLanded = false }
        }
        SFXManager.shared.play(.battleStart)
        armTableEarly()
        flowTask = Task { [weak self] in await self?.performStart() }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard let self, case .intro = self.phase, self.match == nil else { return }
            self.slowStart = true
        }
    }

    /// Round 1's dice can be picked up and shaken while /match/start is in
    /// flight (`DiceTableScene.armEarly`); a flick waits in the hand for the roll.
    private func armTableEarly() {
        guard case .intro = phase, match == nil, !autoMode, let table else { return }
        table.armEarly()
        awaitingThrow = true
        hint = Self.throwHint
    }

    /// How long the dice wait for a hand before they fly by themselves. The
    /// first lesson is read before it is done.
    private var idleBeforeThrow: Double { GuideManager.shared.isRunning ? 25 : 7 }

    /// The curtain is off the table: the player sees the dice from now on.
    func curtainOpened() {
        versusBeat = false
        portraitsLanded = true
        if !autoMode { table?.restartIdleCount(idleBeforeThrow) }
    }

    /// The thin "Connecting" pill: only while the first answer is overdue.
    var showsConnecting: Bool {
        // Waiting for somebody's answer is not a slow server: the wait says so itself.
        guard case .intro = phase, liveWait == nil else { return false }
        return match == nil && slowStart
    }

    func cancel() {
        timerTask?.cancel()
        flowTask?.cancel()
        completeTask?.cancel()
        liveWatchTask?.cancel()
        stands?.clear()
        hush()
        // The fight is left while a nest lies on the screen: nobody will answer it.
        nestDrop = nil
        nestAnswer?.resume()
        nestAnswer = nil
        answerBone()
    }

    private func performStart() async {
        #if DEBUG
        if let previewMatch {
            matchId = "preview"
            if previewShouts { giveVoices() }
            if let previewWait {
                // The curtain waits as it does for a live duel; the fuse stands at
                // its middle for as long as the picture takes.
                liveWait = previewWait
                liveWaitSpan = previewWait == .answer ? Self.ringSeconds : 30
                while !previewArrived, !Task.isCancelled {
                    if liveWait != nil { liveWaitEnds = Date().addingTimeInterval(liveWaitSpan * 0.6) }
                    // The hall's fuse stands too (`previewHall`).
                    if hallStage == .gathered { hallEnds = Date().addingTimeInterval(17) }
                    try? await Task.sleep(for: .milliseconds(100))
                }
                liveWait = nil
                liveWaitEnds = nil
                closeHall()
                let status = LiveStatus(seat: "p", joined: true, shadow: nil, locked: false, rivalLocked: false,
                                        roundMs: 45_000, joinMs: nil, over: nil)
                live = status
                seated(status)
            }
            apply(previewMatch, syncHp: true)
            await waitForTable()
            await table?.prepareFaces({ faceRunes($0) }, look: { diceLook($0) })
            table?.refreshFaces({ faceRunes($0) }, look: { diceLook($0) })
            await rollIn(previewMatch.roll)
            beginDecide()
            return
        }
        #endif
        if let liveEntry {
            await performLiveStart(liveEntry)
            return
        }
        let body = InteractiveMatchStartRequest(
            characterId: attackerCharacterId,
            opponentId: defenderCharacterId,
            opponentType: opponentType.rawValue,
            dungeonRunId: dungeonRunId,
            revengeId: revengeId,
            challengeId: challengeId,
            friendCode: friendCode,
            deedSessionId: deedSessionId,
            rematchOf: rematchOf,
            // A chair for the rival, if he is in the game: the server decides.
            live: challengeId != nil || friendCode != nil ? true : nil,
            // And this app can stand in the hall and say Ready there.
            hall: challengeId != nil || friendCode != nil ? true : nil
        )
        do {
            let res: DiceMatchStartResponse = try await APIClient.shared.post(APIEndpoints.pvpMatchStart, body: body)
            guard res.dice != nil else {
                phase = .error(message: tr("This server doesn't run dice combat yet", "Этот сервер ещё не умеет бой на костях"))
                return
            }
            matchId = res.matchId
            if forfeiting {
                // Left before the server answered: close the match it just opened.
                let id = res.matchId
                _ = try? await APIClient.shared.post(APIEndpoints.pvpMatchForfeit, body: ForfeitRequest(matchId: id)) as ForfeitResponse
                return
            }
            await open(res)
        } catch let APIError.clientError(409, _, body)
                    where opponentType == .descent && (body?["code"] as? String) == "DESCENT_SETTLE" {
            // This fight's duel already ended but never went back into the run
            // (the app closed, the network dropped): take it back now.
            guard let runId = dungeonRunId, let finished = body?["match_id"] as? String else {
                phase = .error(message: tr("Failed to start match", "Бой не начался"))
                return
            }
            phase = .completing
            let outcome = await DescentService(appState: appState).settleFight(runId: runId, matchId: finished)
            switch outcome {
            case .success(let result):
                appState.pendingDescentResult = result
                phase = .finished(winnerId: "")
            case .failure(let failure):
                phase = .error(message: failure.message)
            }
        } catch let APIError.clientError(status, _, _) where status == 404 {
            phase = .unavailable
        } catch {
            phase = .error(message: (error as? APIError)?.errorDescription ?? tr("Failed to start match", "Бой не начался"))
        }
    }

    /// The table is on the screen: both fighters, the dice of round 1, and, in a
    /// live duel that still keeps a chair, the wait for whoever is called to it.
    private func open(_ res: DiceMatchStartResponse) async {
        guard let dice = res.dice else { return }
        attackerProfile = FighterProfile(snapshot: res.attacker)
        defenderProfile = FighterProfile(snapshot: res.defender)
        res.attacker.worn?.prefetch()
        res.defender.worn?.prefetch()
        tableMat = DiceTableMat.resolve(serverKey: res.diceTable, opponentType: opponentType,
                                        defenderClass: defenderProfile?.characterClass)
        runeInfo = Dictionary((res.runeInfo ?? []).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        // Before the wait is taken down and before `apply`: the curtain and the hall
        // read these, and neither may go between two of them.
        if let status = res.live, status.awaitsRival {
            liveWait = .rival
            liveWaitSpan = max(1, Double(status.joinMs ?? 30_000) / 1000)
            liveWaitEnds = Date().addingTimeInterval(liveWaitSpan)
        } else if let status = res.live, status.inHall {
            // I waited for an answer in the hall and he came: the wall breaks. If it
            // was I who was called, the wall is down already when I walk in.
            enterHall(status, breaks: liveWait == .answer)
        }
        if liveWait == .answer {
            liveWait = nil
            liveWaitEnds = nil
        }
        // Seated: from here the hall's own stage has the words and the button.
        callTaken = false
        live = res.live
        giveVoices()
        apply(dice, syncHp: true)
        if prefers3DTable, !lairDuel { unpackArt(for: dice) }
        await waitForTable()
        // The match id seeds the dice skins: redraw before the first throw,
        // so the dice waiting in the trays already wear this match's look.
        await table?.prepareFaces({ faceRunes($0) }, look: { diceLook($0) })
        table?.refreshFaces({ faceRunes($0) }, look: { diceLook($0) })
        if liveWait == .rival {
            guard await waitForRival() else { return }
        } else if hallStage != nil {
            guard await standInHall() else { return }
            if let live { seated(live) }
        } else if let status = res.live {
            seated(status)
        }
        guard let first = match else { return }
        await rollIn(first.roll)
        beginDecide()
    }

    /// Every picture the runes, the shields and the blows of this fight can show, unpacked behind the curtain.
    private func unpackArt(for dice: DiceMatchView) {
        let spirits = [dice.p, dice.o].flatMap { $0.atk + $0.grd }.compactMap { key in
            RuneSpirit(key.flatMap { $0.split(separator: ".").last }.map(String.init))
        }
        RuneSpiritArt.prewarm(spirits, width: portraitFrames[.enemy]?.width ?? 112, scale: UIScreen.main.scale, for: self)
        var names = DuelArt.always
        names += DuelArt.pictures(of: attackerProfile, look: diceLook(.pa))
        names += DuelArt.pictures(of: defenderProfile, look: diceLook(.oa))
        for element in Set(spirits.map(\.element)) { names += DuelArt.pictures(of: element) }
        names += DuelArt.choice
        names += [RoundFighterLook(profile: attackerProfile, isMonster: false).asset,
                  RoundFighterLook(profile: defenderProfile, isMonster: fightsMonster).asset]
        for slot in [Slot.pa, .pd, .oa, .od] {
            names += DuelArt.pictures(of: slot == .pa || slot == .oa ? .attack : .guardDie, look: diceLook(slot), runes: faceRunes(slot))
        }
        DuelArt.unpack(names, for: self)
    }

    // MARK: - Live duel: the way to the table

    /// A table somebody else opened: wait for the answer to my call if I sent
    /// one, then sit down.
    private func performLiveStart(_ entry: LiveDuelEntry) async {
        let tableId: String
        switch entry {
        case .join(let id, _):
            tableId = id
        case .call(let challengeId):
            guard let id = await waitForAnswer(challengeId) else { return }
            tableId = id
        }
        do {
            let res: DiceMatchStartResponse = try await APIClient.shared.post(
                APIEndpoints.pvpLiveJoin, body: LiveMatchRequest(matchId: tableId, hall: true, saysReady: true))
            guard res.dice != nil, res.live != nil else {
                leave(with: ExitNote(title: tr("The Duel Is Over", "Дуэль окончена"), subtitle: tr("Its result is in your mail", "Итог ждёт в почте")))
                return
            }
            matchId = res.matchId
            if leftTheCall || forfeiting {
                // Walked away while sitting down: the shadow has the chair.
                _ = try? await APIClient.shared.post(
                    APIEndpoints.pvpLiveLeave, body: LiveMatchRequest(matchId: tableId)) as LiveLeaveResponse
                return
            }
            await open(res)
        } catch let APIError.clientError(status, _, _) where status == 409 || status == 400 {
            // Too late, or the duel was opened by an app that knows no live tables:
            // my shadow has fought it, or is fighting it now.
            leave(with: ExitNote(title: tr("Too Late", "Поздно"),
                                 subtitle: tr("\(enemyName) is fighting your shadow. The result will come by mail.", "\(enemyName) дерётся с твоей тенью. Итог придёт по почте.")))
        } catch let APIError.clientError(status, _, _) where status == 404 {
            leave(with: ExitNote(title: tr("The Duel Is Gone", "Дуэли больше нет"), subtitle: tr("Call \(enemyName) out again", "Вызови \(enemyName) ещё раз")))
        } catch {
            phase = .error(message: (error as? APIError)?.errorDescription ?? tr("Couldn't reach the table", "Не дотянулись до стола"))
        }
    }

    /// Closes the screen with a line on the ribbon that is not "Match failed".
    private func leave(with note: ExitNote) {
        exitNote = note
        phase = .error(message: note.title)
    }

    /// How long a call rings (the server's RING_MS).
    private static let ringSeconds: Double = 45

    /// I called somebody out: ask about the challenge until it is taken up, turned
    /// down or stops ringing. The asking itself keeps me "in the game" for him.
    /// Returns the duel it opened.
    private func waitForAnswer(_ challengeId: String) async -> String? {
        liveWait = .answer
        liveWaitSpan = Self.ringSeconds
        let ends = Date().addingTimeInterval(Self.ringSeconds)
        liveWaitEnds = ends
        SFXManager.shared.play(.warDrums)
        while !Task.isCancelled, !leftTheCall {
            let answer = try? await APIClient.shared.post(
                APIEndpoints.pvpLivePresence,
                body: LivePresenceRequest(characterId: attackerCharacterId, watchChallenge: challengeId)
            ) as LivePresenceResponse
            if Task.isCancelled || leftTheCall { return nil }
            if let watch = answer?.watch {
                switch watch.status {
                case "pending":
                    break
                case "accepted", "completed":
                    if let tableId = watch.matchId {
                        // The words stay up while I sit down (`open` takes them away).
                        callTaken = true
                        liveWaitEnds = nil
                        HapticManager.success()
                        return tableId
                    }
                    leave(with: ExitNote(title: tr("The Duel Is Over", "Дуэль окончена"), subtitle: tr("Its result is in your mail", "Итог ждёт в почте")))
                    return nil
                default:
                    leave(with: ExitNote(title: tr("\(enemyName) Said No", "\(enemyName): отказ"), subtitle: tr("The challenge is closed", "Вызов закрыт")))
                    return nil
                }
            }
            if Date() >= ends {
                leave(with: ExitNote(title: tr("No Answer", "Нет ответа"),
                                     subtitle: tr("\(enemyName) has 24 hours to take your challenge", "У \(enemyName) есть 24 часа, чтобы принять вызов")))
                return nil
            }
            try? await Task.sleep(for: .milliseconds(1_500))
        }
        return nil
    }

    /// My table is open and keeps a chair: ask until the rival sits down or his
    /// shadow does (he said no, or the chair's time ran out on the server).
    private func waitForRival() async -> Bool {
        SFXManager.shared.play(.warDrums)
        var failures = 0
        while !Task.isCancelled, !forfeiting {
            try? await Task.sleep(for: .milliseconds(1_000))
            if Task.isCancelled || forfeiting { return false }
            do {
                let table: DiceMatchStartResponse = try await APIClient.shared.get(
                    APIEndpoints.pvpLiveState, params: ["match_id": matchId])
                failures = 0
                guard let status = table.live else { continue }
                live = status
                if status.over != nil {
                    leave(with: ExitNote(title: tr("The Duel Is Over", "Дуэль окончена"), subtitle: tr("Its result is in your mail", "Итог ждёт в почте")))
                    return false
                }
                guard !status.awaitsRival else { continue }
                if let dice = table.dice { apply(dice, syncHp: true) }
                if status.inHall {
                    // He has come: the wall breaks. The hall is up before the wait is taken down.
                    enterHall(status, breaks: true)
                    liveWait = nil
                    liveWaitEnds = nil
                    guard await standInHall() else { return false }
                    if let live { seated(live) }
                    return true
                }
                liveWait = nil
                liveWaitEnds = nil
                seated(status)
                return true
            } catch {
                failures += 1
                if failures >= 12 {
                    phase = .error(message: (error as? APIError)?.errorDescription ?? tr("Lost the table", "Стол потерян"))
                    return false
                }
            }
        }
        return false
    }

    // MARK: - Live duel: the hall

    /// How long the wall takes to come down and the rival to land on his stone
    /// (`LiveDuelHall`'s beats), and how long a taken rival is chewed.
    static let hallBreakIn: Double = 7.6
    static let hallTaken: Double = 3.4

    /// Both are at the table and the server keeps the hall open.
    /// `breaks`: I was here waiting when he came.
    private func enterHall(_ status: LiveStatus, breaks: Bool) {
        hallReady = status.ready == true
        hallRivalReady = status.rivalReady == true
        hallEnds = Date().addingTimeInterval(Double(status.readyMs ?? 0) / 1000)
        hallSkipped = false
        hallCount = nil
        let watches = breaks && !UIAccessibility.isReduceMotionEnabled
        hallBroke = watches ? Date() : nil
        hallStage = watches ? .breaking : .gathered
        HapticManager.heavy()
        AccessibilityNotification.Announcement("\(enemyName) is here. Say Ready to fight.").post()
    }

    /// The player taps through the breaking of the wall.
    func skipBreakIn() {
        guard hallStage == .breaking else { return }
        hallSkipped = true
    }

    /// Ready. The fight begins when the rival has said it too.
    func sayReady() {
        guard hallStage == .gathered, !hallReady, !matchId.isEmpty else { return }
        hallReady = true
        HapticManager.medium()
        SFXManager.shared.play(.torchIgnite)
        let id = matchId
        Task { @MainActor [weak self] in
            for attempt in 0..<3 {
                do {
                    _ = try await APIClient.shared.post(
                        APIEndpoints.pvpLiveReady, body: LiveMatchRequest(matchId: id)) as LiveReadyResponse
                    return
                } catch let APIError.clientError(status, _, _) where status == 409 {
                    // Too late: the hall's own asking tells how it ended.
                    return
                } catch {
                    if attempt < 2 { try? await Task.sleep(for: .milliseconds(500)) }
                }
            }
            // The word never reached the table: the button comes back.
            if self?.hallStage == .gathered { self?.hallReady = false }
        }
    }

    /// Stand in the hall until the fight begins: watch the wall come down, say
    /// Ready, and ask the table what the other one did. False: no fight for me
    /// (I was taken, the duel is over, or I left).
    private func standInHall() async -> Bool {
        if hallStage == .breaking, let hallBroke {
            while !Task.isCancelled, !hallSkipped, Date().timeIntervalSince(hallBroke) < Self.hallBreakIn {
                try? await Task.sleep(for: .milliseconds(100))
            }
            if Task.isCancelled || forfeiting { return false }
            hallStage = .gathered
        }
        var failures = 0
        while !Task.isCancelled, !forfeiting {
            try? await Task.sleep(for: .milliseconds(700))
            if Task.isCancelled || forfeiting { return false }
            do {
                let table: DiceMatchStartResponse = try await APIClient.shared.get(
                    APIEndpoints.pvpLiveState, params: ["match_id": matchId])
                failures = 0
                guard let status = table.live else { continue }
                live = status
                if status.over != nil {
                    closeHall()
                    leave(with: ExitNote(title: tr("The Duel Is Over", "Дуэль окончена"), subtitle: tr("Its result is in your mail", "Итог ждёт в почте")))
                    return false
                }
                if status.gone != nil {
                    closeHall()
                    leave(with: ExitNote(title: tr("You Were Too Slow", "Слишком медленно"),
                                         subtitle: tr("Your shadow fights \(enemyName). The result will come by mail.", "С \(enemyName) дерётся твоя тень. Итог придёт по почте.")))
                    return false
                }
                if status.ready == true { hallReady = true }
                if status.rivalReady == true, !hallRivalReady {
                    hallRivalReady = true
                    HapticManager.light()
                    SFXManager.shared.play(.torchIgnite)
                    AccessibilityNotification.Announcement("\(enemyName) is ready").post()
                }
                if let left = status.readyMs {
                    hallEnds = Date().addingTimeInterval(Double(left) / 1000)
                    continue
                }
                // The hall is left: the fight begins, against him or against his shadow.
                if let dice = table.dice { apply(dice, syncHp: true) }
                hallEnds = nil
                if status.shadow != nil {
                    shadowTold = true
                    hallRivalReady = false
                    hallStage = .taken
                    HapticManager.heavy()
                    try? await Task.sleep(for: .seconds(Self.hallTaken))
                } else {
                    hallReady = true
                    hallRivalReady = true
                }
                if Task.isCancelled || forfeiting { return false }
                await countDown()
                closeHall()
                return !Task.isCancelled && !forfeiting
            } catch {
                failures += 1
                if failures >= 12 {
                    closeHall()
                    phase = .error(message: (error as? APIError)?.errorDescription ?? tr("Lost the table", "Стол потерян"))
                    return false
                }
            }
        }
        return false
    }

    /// Three, two, one: the curtain parts after it.
    private func countDown() async {
        hallStage = .counting
        SFXManager.shared.play(.warDrums)
        try? await Task.sleep(for: .milliseconds(900))
        for digit in [3, 2, 1] {
            if Task.isCancelled { break }
            hallCount = digit
            SFXManager.shared.play(.countDrum)
            HapticManager.light()
            try? await Task.sleep(for: .milliseconds(780))
        }
        hallCount = nil
    }

    private func closeHall() {
        hallStage = nil
        hallEnds = nil
        hallCount = nil
        hallBroke = nil
    }

    /// The owner stops waiting: the rival's shadow takes the chair now.
    func fightTheShadow() {
        guard liveWait == .rival, !matchId.isEmpty else { return }
        HapticManager.medium()
        let id = matchId
        Task { @MainActor in
            // The wait's own asking sees the shadow sit down and parts the curtain.
            _ = try? await APIClient.shared.post(
                APIEndpoints.pvpLiveSolo, body: LiveMatchRequest(matchId: id)) as DiceMatchStartResponse
        }
    }

    /// The caller stops waiting for an answer. The challenge stays a letter.
    func stopCalling() {
        guard liveWait == .answer, !leftTheCall, !callAnswered else { return }
        leftTheCall = true
        flowTask?.cancel()
        leave(with: ExitNote(title: tr("Challenge Sent", "Вызов отправлен"),
                             subtitle: tr("\(enemyName) has 24 hours to take it", "У \(enemyName) 24 часа на ответ")))
    }

    /// Everybody who will fight is at the table: say who came.
    private func seated(_ status: LiveStatus) {
        if status.shadow != nil {
            shadowTold = true
            let why: String
            switch status.shadow {
            case "declined": why = tr("\(enemyName) said not now", "\(enemyName): не сейчас")
            case "unready": why = tr("\(enemyName) never said Ready", "\(enemyName) так и не жмёт «Готов»")
            case "left": why = tr("\(enemyName) left the hall", "\(enemyName) больше не в зале")
            default: why = tr("\(enemyName) did not come", "\(enemyName) не идёт к столу")
            }
            banner = Banner(title: tr("A Shadow Sits Down", "За стол садится тень"), subtitle: why)
            HapticManager.medium()
        } else {
            SFXManager.shared.play(.gongHit)
            HapticManager.heavy()
            AccessibilityNotification.Announcement("\(enemyName) is at the table").post()
        }
    }

    /// The server's word on the chairs, taken with every answer of a live duel.
    private func take(_ status: LiveStatus?) {
        guard let status else { return }
        let before = live
        live = status
        if status.gone != nil, before?.gone == nil, !forfeiting {
            // The table says my seat is my shadow's now: I let it stand too long.
            takenByShadow()
            return
        }
        let ready = status.rivalLocked && !status.locked && status.shadow == nil && status.over == nil
        if ready, !rivalReady {
            HapticManager.light()
            AccessibilityNotification.Announcement("\(enemyName) is ready").post()
        }
        rivalReady = ready
        if status.shadow != nil, before?.shadow == nil, !shadowTold {
            shadowTold = true
            banner = Banner(title: tr("\(enemyName) Left", "\(enemyName) уходит"), subtitle: tr("A shadow fights on in their place", "Дальше дерётся тень"))
            HapticManager.medium()
        }
    }

    /// While I choose, ask what the rival is doing: "ready" lights up when he has
    /// said FIGHT, and a round the server's clock fought without me is played.
    private func startLiveWatch() {
        liveWatchTask?.cancel()
        liveWatchTask = nil
        guard let live, live.shadow == nil, live.over == nil, !matchId.isEmpty else { return }
        let watched = round
        let id = matchId
        liveWatchTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1_500))
                guard let self, !Task.isCancelled, self.round == watched else { return }
                guard self.phase.isDeciding else { continue }
                guard let answer = try? await APIClient.shared.get(
                    APIEndpoints.pvpLiveRound, params: ["match_id": id, "round": String(watched)]
                ) as LiveRoundResponse else { continue }
                guard !Task.isCancelled, self.round == watched, self.phase.isDeciding else { continue }
                self.take(answer.live)
                if answer.resolved {
                    // Its time ran out on the server: the round is fought as it stood.
                    self.pick = nil
                    self.fight()
                    return
                }
            }
        }
    }

    private func stopLiveWatch() {
        liveWatchTask?.cancel()
        liveWatchTask = nil
        rivalReady = false
    }

    private func apply(_ m: DiceMatchView, syncHp: Bool) {
        match = m
        playerFocus = m.p.focus
        enemyFocus = m.o.focus
        focusMax = m.rules.focusMax
        windowSeconds = max(3, Double(m.rules.windowMs) / 1000)
        if syncHp {
            playerHp = m.p.hp; playerMaxHp = m.p.maxHp
            enemyHp = m.o.hp; enemyMaxHp = m.o.maxHp
        }
    }

    // MARK: - Round start

    /// Tumble all dice into the given roll (staggered like real dice).
    private func rollIn(_ roll: DiceRollView) async {
        changed.removeAll()
        chipP = Chip(text: "…", style: .wait)
        chipO = Chip(text: "…", style: .wait)
        hint = ""
        if let table {
            await throwOnTable(table, roll: roll)
            return
        }
        var slots: [Slot] = [.od, .pd, .oa, .pa]
        if roll.o.a2 != nil { slots.append(.oa2) }
        shown = roll
        tumbling = Set(slots)
        SFXManager.shared.play(.uiSlide)
        let stagger = reduceMotion ? 0.05 : 0.14
        try? await Task.sleep(for: .seconds(reduceMotion ? 0.15 : 0.42))
        for slot in slots {
            if Task.isCancelled { return }
            tumbling.remove(slot)
            HapticManager.light()
            try? await Task.sleep(for: .seconds(stagger))
        }
        if let m = match, m.omen {
            HapticManager.heavy()
            banner = Banner(title: tr("Omen", "Знамение"), subtitle: tr("Every block breaks", "Любой блок ломается"))
        }
    }

    /// 3D: the player throws (or AUTO / the idle timeout throws for them),
    /// the dice land on the server's faces and slide into their slots.
    private func throwOnTable(_ table: any DiceStage, roll: DiceRollView) async {
        shown = roll
        tumbling = []
        table.refreshFaces({ faceRunes($0) }, look: { diceLook($0) })
        awaitingThrow = true
        // The wait ends here: the rest is the player's own throw (up to 7 s).
        PerfTrace.shared.arrive(.fightOpen)
        hint = autoMode ? "" : Self.throwHint
        stands?.leanIn(true)
        await table.throwRound(roll: roll, auto: autoMode, idle: idleBeforeThrow)
        awaitingThrow = false
        stands?.leanIn(false)
        if hint == Self.throwHint { hint = "" }
        GuideManager.shared.fire(.diceLanded)
        if Task.isCancelled { return }
        if let m = match, m.omen {
            HapticManager.heavy()
            banner = Banner(title: tr("Omen", "Знамение"), subtitle: tr("Every block breaks", "Любой блок ломается"))
        }
    }

    static let throwHint = tr("Hold, shake, flick up", "Зажми, потряси, брось вверх")

    func attachTable(_ scene: any DiceStage) {
        table = scene
        // The guided tutorial reads round 1 from here, so its lines match the roll.
        GuideManager.shared.battleProvider = { [weak self] in self?.guideContext }
        armTableEarly()
    }

    func detachTable(_ scene: any DiceStage) {
        if table === scene { table = nil }
    }

    /// A die on the 3D table was tapped.
    func tapTableDie(_ slot: Slot) {
        switch slot {
        case .pa, .pd: openChoice()
        case .oa, .oa2, .od:
            guard phase.isDeciding, let f = face(slot) else { return }
            HapticManager.selection()
            if let r = rune(runeKey(slot)) {
                hint = tr("Their rune \(r.name): \(r.desc).", "Его руна \(r.name.tr): \(r.desc).")
            } else {
                hint = tr("Their \(slot == .od ? "guard" : "attack") die shows \(DiceZone.of(face: f).label.lowercased()).", "Его кость \(slot == .od ? "защиты" : "атаки") показывает: \(DiceZone.of(face: f).label.lowercased()).")
            }
            // It lies over the middle of the table: read, then out of the way.
            let shown = hint
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(3))
                if let self, self.hint == shown { self.hint = "" }
            }
        }
    }

    private func beginDecide() {
        guard let m = match, !m.finished, !forfeiting else { return }
        refreshChips()
        pick = nil
        choiceNote = nil
        focusRefusal = nil
        hint = ""
        timeRemaining = windowSeconds
        phase = .decide
        PerfTrace.shared.arrive(.fightOpen)
        if isLive {
            awaitingRival = false
            rivalReady = live?.rivalLocked == true && !foughtByShadow
            startLiveWatch()
        }
        if autoMode {
            startTimer()
            runAuto()
            return
        }
        // A beat to see the dice at rest, then the modal opens over them.
        let landed = round
        var beat = table == nil ? 0.05 : MotionConstants.choiceBeat
        if table != nil, !lairDuel, m.p.opened || m.o.opened { beat += MotionConstants.choiceGoblinBeat }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(beat))
            guard let self, self.round == landed else { return }
            if self.lairDuel || self.offersChoice || GuideManager.shared.isRunning {
                self.openChoice()
                return
            }
            // Nothing to press: no window, the dice are read and the blows go.
            AccessibilityNotification.Announcement("Nothing to change this round").post()
            try? await Task.sleep(for: .seconds(MotionConstants.choiceSkipped))
            guard self.round == landed, !self.autoMode, !self.forfeiting, !self.clockPaused else { return }
            self.fight()
        }
    }

    /// Opens the round's choice modal: where you strike, what you guard.
    func openChoice() {
        guard phase.isDeciding, !choosing, !autoMode, !forfeiting,
              lairDuel || offersChoice || GuideManager.shared.isRunning else { return }
        HapticManager.light()
        SFXManager.shared.play(.uiSlide)
        choosing = true
        startTimer()
    }

    /// A turn against another player's hero lasts `choiceClock` seconds and shows its
    /// last three (Art, 2026-12-25); then the round is fought with what stands. Bosses,
    /// monsters and training bots wait for as long as the player likes. AUTO keeps its
    /// own short clock as a safety net when a server answer fails. The server doesn't
    /// enforce either (rules.windowMs is a client hint).
    private func startTimer() {
        timerTask?.cancel()
        timerTask = nil
        countdown = nil
        timeRemaining = autoMode ? windowSeconds : choiceSeconds
        guard autoMode || runsClock else { return }
        timerTask = Task { [weak self] in
            while let self, self.timeRemaining > 0 {
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
                if self.clockPaused { continue }
                self.timeRemaining = max(0, self.timeRemaining - 0.1)
                self.tickCountdown()
            }
            guard let self, !Task.isCancelled else { return }
            if !self.autoMode { SFXManager.shared.play(.turnOver) }
            self.fight()
        }
    }

    /// The digit changes once a second, with a drum; the window redraws only then.
    private func tickCountdown() {
        let left = Int(timeRemaining.rounded(.up))
        guard !autoMode, left > 0, left <= MotionConstants.choiceCountdown, left != countdown else { return }
        countdown = left
        SFXManager.shared.play(.countDrum)
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        countdown = nil
    }

    // MARK: - Player input

    /// A body part was tapped in the modal. The rolled zone is free; any other
    /// is a pick the player pays for on FIGHT. One change a round (the server's
    /// rule), so a pick on one die takes back the pick on the other.
    func choose(_ kind: DiceKind, face: Int) {
        guard phase.isDeciding, choosing, choiceLock(kind) == nil else {
            HapticManager.warning()
            return
        }
        choiceNote = nil
        focusRefusal = nil
        if isRolled(kind, face: face) {
            HapticManager.selection()
            if pick?.kind == kind { pick = nil }
            return
        }
        guard playerFocus >= setFaceCost else {
            refuseFocus(kind, face: face, cost: setFaceCost)
            return
        }
        if let old = pick, old.kind != kind {
            choiceNote = tr("One change a round: your \(old.kind == .attack ? "strike" : "guard") is back where it fell.", "Одна замена за раунд: \(old.kind == .attack ? "твой удар" : "твоя защита") снова там, где выпало.")
        }
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        pick = FacePick(kind: kind, face: face)
    }

    /// Reroll from the modal: spent at once, the die turns in the modal and on the table.
    func reroll(_ kind: DiceKind) {
        guard phase.isDeciding, choiceLock(kind) == nil else { return }
        guard playerFocus >= rerollCost else {
            refuseFocus(kind, face: nil, cost: rerollCost)
            return
        }
        choiceNote = nil
        focusRefusal = nil
        pick = nil
        submit(DiceActionDTO(type: "reroll", die: kind.combatKey, face: nil))
        GuideManager.shared.fire(.rerolled)
    }

    // MARK: - The Focus potion (dungeon bosses, 2026-12-24)

    /// The potion on offer: a dungeon boss fight, not drunk yet.
    var focusPotion: DiceFocusPotion? {
        guard !potionDrunk, let potion = match?.focusPotion, !potion.used else { return nil }
        return potion
    }
    var canPayPotion: Bool { (appState.currentCharacter?.gold ?? 0) >= (focusPotion?.price ?? 0) }
    var potionMessage: String {
        tr("Fills your Focus to \(focusMax). Once a fight. You have \((appState.currentCharacter?.gold ?? 0).formatted()) gold.", "Поднимает фокус до \(focusMax). Раз за бой. У тебя \((appState.currentCharacter?.gold ?? 0).formatted()) золота.")
    }

    /// A tap on the potion. It is dear, so it always asks first.
    func askPotion() {
        guard phase.isDeciding, choosing, focusPotion != nil, playerFocus < focusMax else { return }
        guard canPayPotion else {
            potionRefusals += 1
            SFXManager.shared.play(.uiError)
            return
        }
        confirmsPotion = true
    }

    func drinkPotion() {
        guard phase.isDeciding, choosing, !matchId.isEmpty, let potion = focusPotion, canPayPotion else { return }
        choiceNote = nil
        focusRefusal = nil
        phase = .busy
        // On screen at once; the server's word follows.
        let before = playerFocus
        let paid = appState.applyOptimisticCurrencyDelta(gold: -potion.price, gems: 0)
        potionDrunk = true
        playerFocus = focusMax
        SFXManager.shared.play(.potionUse)
        flowTask = Task { [weak self] in
            guard let self else { return }
            do {
                let res: DicePotionResponse = try await APIClient.shared.post(
                    APIEndpoints.pvpDiceFocusPotion,
                    body: DicePotionRequest(matchId: self.matchId, round: self.round)
                )
                self.apply(res.dice, syncHp: false)
            } catch {
                // "potion_used": an earlier try got through and only its answer was lost.
                if Self.errorCode(error) != "potion_used" {
                    self.appState.revertRewardCredit(paid)
                    self.potionDrunk = false
                    self.playerFocus = before
                    self.choiceNote = tr("The potion didn’t open. Your gold is back.", "Зелье не открылось. Золото вернулось.")
                    HapticManager.error()
                }
            }
            self.phase = .decide
        }
    }

    // MARK: - Skip the fight (gems, 2026-12-31)

    /// Gems for the rest of this fight at once, on AUTO. Nil where it is not
    /// sold: a duel at one table with a living rival, a guided fight, an older server.
    var skipPrice: Int? {
        guard !isLive, !GuideManager.shared.isRunning, let gems = match?.rules.skipGems, gems > 0 else { return nil }
        return gems
    }
    var canPaySkip: Bool { (appState.currentCharacter?.gems ?? 0) >= (skipPrice ?? 0) }
    var skipMessage: String {
        let have = appState.currentCharacter?.gems ?? 0
        var text = tr("The rest of the fight is thrown at once, on AUTO.", "Остаток боя доиграется разом, на АВТО.")
        if let chance = match?.rules.skipChance { text += tr(" AUTO wins about \(chance)% of fights like this one.", " АВТО берёт около \(chance)% таких боёв.") }
        guard let price = skipPrice, !canPaySkip else { return text + tr(" You have \(have.formatted()) gems.", " Камней у тебя: \(have.formatted()).") }
        return text + tr(" It costs \(price.formatted()) gems, you have \(have.formatted()).", " Нужно камней: \(price.formatted()), у тебя: \(have.formatted()).")
    }

    func askSkip() {
        guard phase.isDeciding, skipPrice != nil else { return }
        confirmsSkip = true
    }

    /// Pays and asks the server for the end of the fight; the usual ending follows.
    func skipFight() {
        guard phase.isDeciding, !matchId.isEmpty, let price = skipPrice, canPaySkip else { return }
        flowTask?.cancel()
        stopTimer()
        autoMode = false
        choosing = false
        pick = nil
        choiceNote = nil
        focusRefusal = nil
        phase = .busy
        let paid = appState.applyOptimisticCurrencyDelta(gold: 0, gems: -price)
        HapticManager.medium()
        flowTask = Task { [weak self] in
            guard let self else { return }
            do {
                let res: DiceSkipResponse = try await APIClient.shared.post(
                    APIEndpoints.pvpDiceSkip,
                    body: DiceSkipRequest(matchId: self.matchId, expectedGems: price)
                )
                self.apply(res.dice, syncHp: true)
                await self.finish(winnerId: res.winnerId)
            } catch {
                self.appState.revertRewardCredit(paid)
                self.choiceNote = tr("The fight could not be skipped. Your gems are back.", "Пропустить бой не вышло. Камни вернулись.")
                HapticManager.error()
                self.phase = .decide
                self.resumeTimer()
            }
        }
    }

    private static func errorCode(_ error: Error) -> String? {
        guard case APIError.clientError(_, let message, let body) = error else { return nil }
        return body?["error"] as? String ?? message
    }

    /// Not enough Focus: the crystals say it (sound, shake, the empty sockets
    /// burn), then it clears.
    private func refuseFocus(_ kind: DiceKind, face: Int?, cost: Int) {
        choiceNote = nil
        focusRefusals += 1
        let refusal = FocusRefusal(id: focusRefusals, kind: kind, face: face, cost: cost)
        focusRefusal = refusal
        SFXManager.shared.play(.focusEmpty)
        AccessibilityNotification.Announcement("Not enough Focus. It takes \(cost), you have \(playerFocus).").post()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(MotionConstants.focusRefusalHold))
            guard let self, self.focusRefusal?.id == refusal.id else { return }
            self.focusRefusal = nil
        }
    }

    func toggleAuto() {
        autoMode.toggle()
        HapticManager.selection()
        if autoMode, awaitingThrow { table?.throwNow() }
        if autoMode, phase.isDeciding {
            // AUTO decides for itself: the modal goes, an unpaid pick with it.
            stopTimer()
            choosing = false
            pick = nil
            choiceNote = nil
            runAuto()
        }
    }

    /// Client-side autopilot: reroll a blocked strike, else reroll a guard
    /// that is about to eat a crit, then fight. The server still validates.
    private func runAuto() {
        guard let m = match, phase.isDeciding else { return }
        if !hasActed, playerFocus >= rerollCost, choiceLock(.attack) == nil, m.preview.p?.out == "blocked" {
            submit(DiceActionDTO(type: "reroll", die: "a", face: nil), thenFight: true)
        } else if !hasActed, playerFocus >= rerollCost, m.preview.o?.out == "crit" {
            submit(DiceActionDTO(type: "reroll", die: "d", face: nil), thenFight: true)
        } else {
            flowTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.6))
                self?.fight()
            }
        }
    }

    private func submit(_ action: DiceActionDTO, thenFight: Bool = false) {
        guard phase.isDeciding, !matchId.isEmpty else { return }
        phase = .busy
        stopTimer()
        let slot: Slot = action.die == "a" ? .pa : .pd
        let kind: DiceKind = action.die == "a" ? .attack : .guardDie
        flowTask = Task { [weak self] in
            guard let self else { return }
            let table = self.table
            if action.type == "reroll" {
                // 3D: the die jumps now; its face is fixed in the air once the server answers.
                // The modal's own die tumbles with it.
                self.table?.beginHop(slot)
                self.tumbling.insert(slot)
            }
            do {
                // Live: the change is mine alone until the clash, the rival sees it there.
                let res: DiceActResponse = try await APIClient.shared.post(
                    self.isLive ? APIEndpoints.pvpLiveAct : APIEndpoints.pvpDiceAct,
                    body: DiceActRequest(matchId: self.matchId, round: self.round, action: action)
                )
                self.take(res.live)
                self.stats.spent += action.type == "reroll" ? self.rerollCost : self.setFaceCost
                let newFace = action.die == "a" ? res.dice.roll.p.a : res.dice.roll.p.d
                if let table {
                    if action.type == "reroll" {
                        await table.landHop(slot, face: newFace)
                    } else {
                        await table.setFace(slot, face: newFace)
                    }
                } else {
                    try? await Task.sleep(for: .seconds(action.type == "reroll" && !self.reduceMotion ? 0.4 : 0.05))
                }
                self.apply(res.dice, syncHp: false)
                self.shown = res.dice.roll
                self.tumbling.remove(slot)
                self.changed.insert(slot)
                HapticManager.medium()
                SFXManager.shared.play(.uiConfirm)
                self.refreshChips()
                if thenFight {
                    try? await Task.sleep(for: .seconds(0.35))
                    self.phase = .decide
                    self.fight()
                } else {
                    self.phase = .decide
                    self.resumeTimer()
                }
            } catch {
                if let table, action.type == "reroll" {
                    await table.landHop(slot, face: self.face(slot) ?? 0)
                }
                self.tumbling.remove(slot)
                if thenFight { PerfTrace.shared.drop(.round) }
                self.phase = .decide
                // FIGHT closed the modal on the way: back to it, the pick undone.
                self.choiceNote = Self.message(for: error, kind: kind)
                if !self.autoMode { self.choosing = true }
                self.resumeTimer()
                HapticManager.error()
            }
        }
    }

    private func resumeTimer() {
        let left = timeRemaining
        startTimer()
        timeRemaining = max(1.5, left)
    }

    // MARK: - Clash

    func fight() {
        guard phase.isDeciding, !matchId.isEmpty else { return }
        // FIGHT → the first blow. Kept when FIGHT comes back here after a pick.
        PerfTrace.shared.begin(.round, restart: false)
        GuideManager.shared.fire(.fightPressed)
        choosing = false
        // The picked zone is paid for now: the die turns over on the table, then
        // the round goes on.
        if let pick, !hasActed {
            self.pick = nil
            let action = DiceActionDTO(type: "set", die: pick.kind.combatKey, face: pick.face)
            if match?.rules.actWithResolve == true {
                fightWithPick(action, face: pick.face)
            } else {
                submit(action, thenFight: true)
            }
            return
        }
        stopTimer()
        stopLiveWatch()
        timeRemaining = 0
        phase = .busy
        hint = ""
        if !portraitFrames.isEmpty { table?.hideLabels() }
        flowTask = Task { [weak self] in await self?.performResolve() }
    }

    /// FIGHT with a picked face, on a server that takes both in one request
    /// (`DiceRules.actWithResolve`). The old way was two trips one after the
    /// other, each a dead wait: the pick, the die's turn, then the clash. Here
    /// the clash leaves with the pick and the die turns over at once: a picked
    /// face is the face it will show, the server only checks that it may be
    /// bought. By the time the die is down the round's answer is usually in.
    /// Refused (the server's word is final): the die turns back, the Focus
    /// returns, and the modal says why.
    private func fightWithPick(_ action: DiceActionDTO, face: Int) {
        guard phase.isDeciding, !matchId.isEmpty else { return }
        phase = .busy
        stopTimer()
        stopLiveWatch()
        let slot: Slot = action.die == "a" ? .pa : .pd
        let kind: DiceKind = action.die == "a" ? .attack : .guardDie
        let rolled = self.face(slot) ?? 0
        let focusBefore = playerFocus
        let cost = setFaceCost
        let request = DiceResolveRequest(matchId: matchId, round: round, action: action)
        flowTask = Task { [weak self] in
            guard let self else { return }
            async let answer = self.outcome(of: request)
            let table = self.table
            if let table {
                await table.setFace(slot, face: face)
            } else {
                try? await Task.sleep(for: .seconds(0.05))
            }
            // What /act's answer used to show for the beat before the clash.
            self.setShown(slot, face)
            self.changed.insert(slot)
            self.playerFocus = max(0, focusBefore - cost)
            if let chip = kind == .attack ? self.match?.facePreview?.a[safe: face] : self.match?.facePreview?.d[safe: face] {
                let stunned = (kind == .attack ? self.match?.p.stunned : self.match?.o.stunned) ?? false
                self.setChip(kind == .attack, Self.chip(chip, stunned: stunned))
            }
            HapticManager.medium()
            SFXManager.shared.play(.uiConfirm)
            try? await Task.sleep(for: .seconds(0.35))

            switch await answer {
            case .success(let res):
                if Task.isCancelled { return }
                self.stats.spent += cost
                self.timeRemaining = 0
                self.hint = ""
                if !self.portraitFrames.isEmpty { table?.hideLabels() }
                await self.continueRound(res)
            case .failure(let error):
                if Task.isCancelled { return }
                // The same round, still open: the server did not take the pick.
                if let synced = Self.resyncedMatch(from: error), !synced.finished, synced.round == request.round {
                    PerfTrace.shared.drop(.round)
                    self.apply(synced, syncHp: false)
                    if let table { await table.setFace(slot, face: rolled) }
                    self.shown = synced.roll
                    self.changed.remove(slot)
                    self.refreshChips()
                    self.phase = .decide
                    self.choiceNote = Self.message(for: error, kind: kind)
                    if !self.autoMode { self.choosing = true }
                    self.resumeTimer()
                    if self.isLive { self.startLiveWatch() }
                    HapticManager.error()
                    return
                }
                self.timeRemaining = 0
                self.hint = ""
                await self.recoverRound(from: error)
            }
        }
    }

    /// The clash as a value, so it can travel while the table animates.
    private static func resolveOutcome(_ request: DiceResolveRequest) async -> Result<DiceResolveResponse, Error> {
        do {
            // Stamina is already paid for this match: a dropped connection
            // must not throw the player out of it. Retry transient failures.
            let res: DiceResolveResponse = try await withNetworkRetry { () async throws -> DiceResolveResponse in
                try await APIClient.shared.post(APIEndpoints.pvpDiceResolve, body: request)
            }
            return .success(res)
        } catch {
            return .failure(error)
        }
    }

    private func performResolve() async {
        switch await outcome(of: DiceResolveRequest(matchId: matchId, round: round)) {
        case .success(let res): await continueRound(res)
        case .failure(let error): await recoverRound(from: error)
        }
    }

    /// The clash: fought by the server at once, or, in a live duel, when the
    /// rival has said FIGHT too.
    private func outcome(of request: DiceResolveRequest) async -> Result<DiceResolveResponse, Error> {
        guard isLive else { return await Self.resolveOutcome(request) }
        return await liveOutcome(of: request)
    }

    /// FIGHT in a live duel. Said once; then the round is asked for until both
    /// have said it or the round's time is up on the server.
    private func liveOutcome(of request: DiceResolveRequest) async -> Result<DiceResolveResponse, Error> {
        defer {
            if awaitingRival { hint = "" }
            awaitingRival = false
        }
        do {
            let lock = LiveLockRequest(matchId: request.matchId, round: request.round, action: request.action)
            var answer: LiveRoundResponse = try await Self.withNetworkRetry { () async throws -> LiveRoundResponse in
                try await APIClient.shared.post(APIEndpoints.pvpLiveLock, body: lock)
            }
            take(answer.live)
            var failures = 0
            while !answer.resolved {
                if !awaitingRival {
                    awaitingRival = true
                    hint = tr("\(enemyName) is still choosing", "\(enemyName) ещё выбирает")
                }
                try? await Task.sleep(for: .milliseconds(800))
                if Task.isCancelled { return .failure(CancellationError()) }
                do {
                    answer = try await APIClient.shared.get(
                        APIEndpoints.pvpLiveRound,
                        params: ["match_id": request.matchId, "round": String(request.round)])
                    failures = 0
                    take(answer.live)
                } catch {
                    // The round is waited out through a bad connection: only a
                    // long silence or a refusal ends it.
                    failures += 1
                    if failures >= 15 || !Self.isTransient(error) { return .failure(error) }
                }
            }
            guard let dice = answer.dice else { return .failure(APIError.noData) }
            return .success(DiceResolveResponse(
                round: answer.round,
                events: answer.events ?? [],
                dice: dice,
                matchFinished: answer.matchFinished ?? dice.finished,
                winnerId: answer.winnerId))
        } catch {
            return .failure(error)
        }
    }

    /// A round whose answer did not come.
    private func recoverRound(from error: Error) async {
        PerfTrace.shared.drop(.round)
        // A retry of a round the server already resolved (the first
        // answer was lost) gets 409 with the match as it stands now.
        // Continue from there instead of failing.
        if let synced = Self.resyncedMatch(from: error) {
            apply(synced, syncHp: true)
            if synced.finished {
                await finish(winnerId: synced.winner == "p" ? attackerCharacterId : defenderCharacterId)
                return
            }
            await rollIn(synced.roll)
            beginDecide()
            return
        }
        phase = .error(message: (error as? APIError)?.errorDescription ?? tr("Round failed", "Раунд не прошёл"))
    }

    /// The round's answer is in: the blows, then the next roll or the end.
    private func continueRound(_ res: DiceResolveResponse) async {
        PerfTrace.shared.arrive(.round)
        if res.matchFinished || res.dice.finished {
            falling = res.winnerId == attackerCharacterId || res.dice.winner == "p" ? .enemy : .player
        }
        await play(res.events)
        if Task.isCancelled { return }
        apply(res.dice, syncHp: true)
        if res.matchFinished || res.dice.finished {
            await finish(winnerId: res.winnerId)
            return
        }
        try? await Task.sleep(for: .seconds(reduceMotion ? 0.2 : 0.55))
        await rollIn(res.dice.roll)
        beginDecide()
    }

    // MARK: - Network resilience

    /// Runs `operation`, retrying up to two more times (0.6 s, 1.2 s) when the
    /// failure is transient: no connection, a timeout, or a 5xx.
    private static func withNetworkRetry<T>(
        _ operation: () async throws -> T
    ) async throws -> T {
        var delay = 0.6
        for attempt in 1...3 {
            do {
                return try await operation()
            } catch {
                guard attempt < 3, isTransient(error), !Task.isCancelled else { throw error }
                try? await Task.sleep(for: .seconds(delay))
                delay *= 2
            }
        }
        return try await operation()
    }

    private static func isTransient(_ error: Error) -> Bool {
        if error is URLError { return true }
        if case APIError.serverError = error { return true }
        return false
    }

    /// The match view a 409 "Stale round" answer carries, if any.
    private static func resyncedMatch(from error: Error) -> DiceMatchView? {
        guard case APIError.clientError(409, _, let body?) = error,
              let dice = body["dice"],
              JSONSerialization.isValidJSONObject(dice),
              let data = try? JSONSerialization.data(withJSONObject: dice)
        else { return nil }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try? decoder.decode(DiceMatchView.self, from: data)
    }

    // MARK: - Event playback

    #if DEBUG
    /// Made-up events for `DuelPreviewView`, played like the server's.
    func previewPlay(_ json: String) async {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do { await play(try decoder.decode([DiceEvent].self, from: Data(json.utf8))) } catch { print("[duel] \(error)") }
    }
    #endif

    private func play(_ events: [DiceEvent]) async {
        let sm = reduceMotion ? 0.35 : 1.0
        // Walked out in the middle of a blow: nobody is left waiting to answer.
        defer { runeMoments.filter { $0.leaves == .distantFuture }.forEach { dismiss($0) } }
        // A weapon's trait and a set strike with an element the runes did not foretell.
        if prefers3DTable, !lairDuel { DuelArt.unpack(DuelArt.elements(in: events).flatMap { DuelArt.pictures(of: $0) }, for: self) }
        let shouts = self.shouts(of: events)
        for (index, e) in events.enumerated() {
            if Task.isCancelled { return }
            switch e.t {
            case "act":
                guard let action = e.action, let face = e.face else { break }
                let slot: Slot = action.die == "a" ? .oa : .od
                hint = tr("\(enemyName) \(action.type == "reroll" ? "rerolls" : "sets") the \(action.die == "a" ? "attack" : "guard") die!", "\(enemyName) \(action.type == "reroll" ? "перебрасывает" : "ставит") кость \(action.die == "a" ? "атаки" : "защиты")!")
                if let table {
                    if action.type == "reroll" {
                        await table.reroll(slot, face: face)
                    } else {
                        await table.setFace(slot, face: face)
                    }
                } else if action.type == "reroll" {
                    tumbling.insert(slot)
                    try? await Task.sleep(for: .seconds(0.5 * sm))
                }
                setShown(slot, face)
                tumbling.remove(slot)
                changed.insert(slot)
                if let f = e.focus { enemyFocus = f }
                refreshChips()
                HapticManager.medium()
                try? await Task.sleep(for: .seconds(0.7 * sm))
                hint = ""

            case "dot":
                let onPlayer = e.side == "p"
                popup(text: "−\(e.dmg ?? 0) \(Self.dotName(e.kind))", color: DarkFantasyTheme.danger, crit: false, onEnemy: !onPlayer)
                land(Splat(side: onPlayer ? .player : .enemy, damage: 0, crit: false,
                           element: DiceStrikeElement(effect: e.kind), kind: .tick))
                SFXManager.shared.play(.combatPoison)
                syncHp(e.hp)
                try? await Task.sleep(for: .seconds(0.55 * sm))

            case "omen":
                banner = Banner(title: tr("Omen", "Знамение"), subtitle: tr("Every block breaks", "Любой блок ломается"))
                try? await Task.sleep(for: .seconds(0.5 * sm))

            case "stance":
                // Both dice on one zone. They light up, and the crystal falls into its
                // socket beside the name (`FocusPipsView`): no words over the portrait.
                let mine = e.side == "p"
                pulse(mine ? .pa : .oa)
                pulse(mine ? .pd : .od)
                await winFocus(e.focus, for: mine ? .player : .enemy, sm: sm)

            case "strike":
                if e.from == "p", e.out == "crit" { playerLandedCrit = true }
                await animateStrike(e, runes: RunesInBlow(at: index, in: events),
                                    element: Self.strikeElement(at: index, in: events), shout: shouts[index], sm: sm)

            case "rune":
                // The spirit of a rune that gives twice (Bulwark) stays for the second gift.
                let next = events[safe: index + 1]
                let isLast = !(next?.t == "rune" && next?.rune == e.rune && next?.side == e.side)
                await animateRune(e, isLast: isLast, sm: sm)

            default:
                break
            }
        }
        activeLane = nil
    }

    /// Crystals won fall into their sockets beside the name (`FocusPipsView`); with every
    /// socket taken the row flares.
    private func winFocus(_ total: Int?, for side: DuelSide, sm: Double) async {
        let mine = side == .player
        let before = mine ? playerFocus : enemyFocus
        if let total { if mine { playerFocus = total } else { enemyFocus = total } }
        if (total ?? before) <= before { focusBrims[side, default: 0] += 1 }
        try? await Task.sleep(for: .seconds(MotionConstants.focusDrop * sm))
        SFXManager.shared.play(.armorClink)
        if mine { HapticManager.light() }
        try? await Task.sleep(for: .seconds(MotionConstants.fast * sm))
    }

    /// A blow takes the power of the rune it sets off. A weapon's trait or a set only shows
    /// in the event after the strike (the attacker's die, `bleed` / `poison` / `burn` /
    /// `stun`), so the strike looks ahead for it; a blow that sets off nothing draws blood.
    static func strikeElement(at index: Int, in events: [DiceEvent]) -> DiceStrikeElement {
        guard events.indices.contains(index) else { return .blood }
        if let rune = RunesInBlow(at: index, in: events).strike { return rune.element }
        let strike = events[index]
        for next in events.dropFirst(index + 1) {
            if next.t == "strike" || next.t == "act" { break }
            guard next.t == "rune", next.side == strike.from, next.die == "a" else { continue }
            switch next.fx {
            case "bleed", "poison", "burn", "stun":
                return DiceStrikeElement(effect: next.fx)
            default:
                continue
            }
        }
        return .blood
    }

    /// Something lands on a portrait; it drops itself when its effect is over.
    private func land(_ splat: Splat) {
        guard portraitFrames[splat.side] != nil else { return }   // no duel portraits (boss fights, 2D lanes)
        splats.append(splat)
        let id = splat.id
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(MotionConstants.strikeImpactLife))
            self?.splats.removeAll { $0.id == id }
        }
    }

    /// The blow leaves its mark on the portrait: the last three stay, and one crack.
    /// Marks sit at the portrait's sides, left and right in turn, above the name —
    /// the face stays clear.
    private func leaveMark(on side: DuelSide, element: DiceStrikeElement, crit: Bool) {
        var marks = strikeMarks[side] ?? []
        let alreadyCracked = marks.contains { $0.cracked }
        markCounts[side, default: 0] += 1
        let leftSide = (markCounts[side] ?? 0).isMultiple(of: 2)
        // A different painting from the marks already on this portrait, when there is one.
        let taken = Set(marks.filter { $0.element == element }.map { $0.variant % element.markVariants })
        let free = (0..<element.markVariants).filter { !taken.contains($0) }
        marks.append(StrikeMark(
            element: element,
            cracked: crit && !alreadyCracked,
            offset: CGSize(width: (leftSide ? -1 : 1) * Double.random(in: 0.3...0.42),
                           height: Double.random(in: -0.3...0.08)),
            turn: Double.random(in: -25...25),
            variant: free.randomElement() ?? Int.random(in: 0..<element.markVariants),
            mirrored: Bool.random(),
            size: crit ? Double.random(in: 1.05...1.2) : Double.random(in: 0.82...1.05),
            tilt: Double.random(in: -12...12)
        ))
        if marks.count > 3 {
            // keep the crack when its mark goes
            let dropped = marks.removeFirst()
            if dropped.cracked, let first = marks.first {
                marks[0] = StrikeMark(element: first.element, cracked: true, offset: first.offset, turn: dropped.turn,
                                      variant: first.variant, mirrored: first.mirrored, size: first.size, tilt: first.tilt)
            }
        }
        strikeMarks[side] = marks
    }

    /// What a rune is called; a set or a trait comes with its own name.
    private func runeName(_ slug: String) -> String {
        runeInfo.values.first { $0.key.hasSuffix("." + slug) }?.name ?? slug.capitalized
    }

    private func animateStrike(_ e: DiceEvent, runes: RunesInBlow, element: DiceStrikeElement,
                               shout: HeroShouter.Call?, sm: Double) async {
        let mine = e.from == "p"
        let slot: Slot = mine ? .pa : (e.die == "a2" ? .oa2 : .oa)
        let defenderPos = mine ? enemyAvatarPos : playerAvatarPos
        let attackerPos = mine ? playerAvatarPos : enemyAvatarPos
        activeLane = mine ? .player : .enemy
        let out = e.out ?? "hit"
        let dmg = e.dmg ?? 0
        let runeNames = (e.runes ?? []).map { runeName($0) }

        if out == "stunned" {
            popup(text: tr("Stunned", "Оглушён"), color: DarkFantasyTheme.gold, crit: false, onEnemy: !mine)
            setChip(mine, Chip(text: tr("Stunned", "Оглушён"), style: .miss, big: true))
            try? await Task.sleep(for: .seconds(0.7 * sm))
            return
        }

        AudioManager.shared.duckBGM(for: .blow)
        defer { AudioManager.shared.restoreBGM(for: .blow) }
        // His voice is read while the dice are in the air.
        if let shout { NPCVoice.shared.prepare(shout.voice.asks(for: shout.shout), in: .chosen) }

        let detail = ([e.opens == true ? tr("SWEEP", "РАЗМАХ") : nil] + runeNames.map { Optional($0.uppercased()) })
            .compactMap { $0 }.joined(separator: " · ")

        if let table, slot != .oa2 || table.fliesSecondDie, let portrait = portraitFrames[mine ? .enemy : .player] {
            await flyStrike(e, runes: showsSpirits ? runes : nil, element: element, table: table, slot: slot, mine: mine,
                            portrait: portrait, detail: detail, shout: shout, sm: sm)
            return
        }

        lunging = slot
        if let table { Task { await table.lunge(from: slot, outcome: out) } }
        // A boss's second die only lunges; the rune that meets it steps out all the same.
        let contact = 0.18 * sm
        if showsSpirits, let spirit = runes.guarding {
            call(spirit, over: mine ? .enemy : .player, as: .guards, outcome: out, due: contact, waits: runes.answers)
        }
        withAnimation(.easeOut(duration: 0.15 * sm)) {
            if mine { playerSlideX = 40 } else { enemySlideX = -40 }
        }
        try? await Task.sleep(for: .seconds(contact))
        landSpirits()

        switch out {
        case "miss":
            vfxManager.trigger(.miss, at: defenderPos, speed: sm)
            SFXManager.shared.play(.combatMiss)
            popup(text: tr("Missed!", "Мимо!"), color: DarkFantasyTheme.textTertiary, crit: false, onEnemy: mine)
            setChip(mine, Chip(text: tr("Missed", "Мимо"), detail: detail.isEmpty ? nil : detail, style: .miss, big: true))
        case "blocked":
            vfxManager.trigger(.block, at: defenderPos, speed: sm)
            SFXManager.shared.play(.combatBlock)
            popup(text: tr("Blocked", "Блок"), color: DarkFantasyTheme.info, crit: false, onEnemy: mine)
            setChip(mine, Chip(text: tr("Blocked", "Блок"), detail: detail.isEmpty ? nil : detail, style: .blocked, big: true))
            pulse(mine ? .od : .pd)
            HapticManager.light()
        default:
            let crit = out == "crit"
            let log = CombatLog(
                attackerId: mine ? attackerCharacterId : defenderCharacterId,
                action: nil, targetZone: e.zone?.rawValue, defendZone: e.guardZone?.rawValue,
                damage: dmg, isCrit: crit, isMiss: false, isDodge: false, isBlocked: false,
                statusApplied: nil, heal: e.heal, damageType: nil, skillUsed: nil
            )
            let vfx = VFXEffectType.from(log)
            vfxManager.trigger(vfx, at: defenderPos, speed: sm)
            SFXManager.shared.play(SFX.from(vfxType: vfx))
            if let fx = CombatFXAssetMap.fxForTurn(log, isPlayerAttacking: mine) {
                fxImageManager.trigger(fx, defenderPos: defenderPos, attackerPos: attackerPos, speed: sm)
            }
            withAnimation(.easeInOut(duration: 0.1)) { if mine { enemyFlash = true } else { playerFlash = true } }
            sprayBlood(onto: mine ? .enemy : .player, crit: crit)
            popup(text: crit ? "\(dmg)!" : "\(dmg)", color: crit ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary, crit: crit, onEnemy: mine)
            if let heal = e.heal, heal > 0 {
                popup(text: "+\(heal)", color: DarkFantasyTheme.success, crit: false, onEnemy: !mine)
            }
            let name = crit ? tr("CRIT", "КРИТ") : out == "pierce" ? tr("PIERCE", "ПРОБОЙ") : tr("HIT", "УДАР")
            setChip(mine, Chip(text: "\(name) −\(dmg)", detail: detail.isEmpty ? nil : detail,
                               style: crit ? .crit : out == "pierce" ? .pierce : .hit, big: true))
            if !runeNames.isEmpty { pulse(slot) }
            if crit { HapticManager.heavy() } else { HapticManager.medium() }
            if mine { stats.dealt += dmg } else { stats.taken += dmg }
        }

        syncHp(e.hp)
        cry(shout)
        try? await Task.sleep(for: .seconds(0.25 * sm))
        withAnimation(.easeInOut(duration: 0.1)) { enemyFlash = false; playerFlash = false }
        withAnimation(.easeIn(duration: 0.15 * sm)) { playerSlideX = 0; enemySlideX = 0 }
        lunging = nil
        try? await Task.sleep(for: .seconds((out == "crit" ? 0.55 : 0.4) * sm))
    }

    /// Blood from the struck portrait onto the 3D table (Art, 2026-12-17).
    private func sprayBlood(onto defender: DuelSide, crit: Bool) {
        guard let table, let portrait = portraitFrames[defender] else { return }
        table.bloodSpray(at: Self.strikePoint(on: portrait, of: defender), crit: crit)
    }

    /// Where a blow lands on a portrait: the part of it next to the table.
    private static func strikePoint(on portrait: CGRect, of side: DuelSide) -> CGPoint {
        CGPoint(x: portrait.midX, y: portrait.midY + (side == .enemy ? 0.3 : -0.3) * portrait.height)
    }

    /// Duel strike on the full table (prototype H1, Art 2026-12-11): the defender's
    /// guard die leaps onto their portrait as a shield, the strike die flies across
    /// the board into it — it rings off the shield on a block and smashes through
    /// otherwise — then both dice hop home. Same server outcome, same VFX and sounds
    /// as the lunge; the damage shows as a burst on the portrait.
    /// The runes that fire in it are seen as their spirits: the striker's flies in the
    /// die's place, the guard's steps out in front of the shield.
    private func flyStrike(_ e: DiceEvent, runes: RunesInBlow?, element: DiceStrikeElement, table: any DiceStage, slot: Slot,
                           mine: Bool, portrait: CGRect, detail: String, shout: HeroShouter.Call?, sm: Double) async {
        let defender: DuelSide = mine ? .enemy : .player
        let out = e.out ?? "hit"
        let dmg = e.dmg ?? 0
        let guardSlot = DiceTableScene.guardSlot(against: slot)
        let zone = e.guardZone ?? DiceZone.of(face: face(guardSlot) ?? 2)
        // Your portrait sits under the board (hit its upper part), theirs above it (the lower part).
        // A lair picks its own spot: the zone your die shows, on her body.
        let target = table.aim(slot, fallback: Self.strikePoint(on: portrait, of: defender))
        let defenderPos = mine ? enemyAvatarPos : playerAvatarPos
        lunging = slot

        // The striker takes out what he wears.
        let striker = mine ? attackerProfile : defenderProfile
        if let piece = striker?.worn?.weapon, AssetManager.shared.image(forKey: piece.imageKey) != nil {
            strikeWeapon = StrikeWeapon(side: mine ? .player : .enemy, piece: piece,
                                        isMagic: striker?.characterClass == .mage, element: element)
        }

        // 1. Guard die → shield.
        await table.raiseGuard(against: slot, to: target)
        let look = diceLook(guardSlot)
        let guarding = mine ? defenderProfile : attackerProfile
        strikeShield = StrikeShield(side: defender,
                                    cover: GuardCover(of: guarding, zone: zone, emblem: look.emblemAsset(zone)),
                                    art: GuardShieldArt(look.characterClass), stage: .up)
        SFXManager.shared.play(.combatShield)
        try? await Task.sleep(for: .seconds(0.2 * sm))

        // 2. Strike die across the board — the swing cuts the air as it leaves.
        SFXManager.shared.play(.swingWhoosh)
        strikeWeapon?.swings = true
        let hand = portraitFrames[mine ? .player : .enemy].map { CGPoint(x: $0.midX, y: $0.midY) }
        let isMage = striker?.characterClass == .mage
        if let spirit = runes?.strike {
            // The rune's spirit comes out of the die, a mage's out of his portrait.
            let from = (isMage ? hand : nil) ?? table.point(of: slot) ?? hand ?? target
            call(spirit, over: defender, as: .strikes(from: from, to: target), outcome: out)
            SFXManager.shared.play(spirit.sound)
        } else if isMage, let hand {
            strikeBolt = StrikeBolt(from: hand, to: target, element: element)
            SFXManager.shared.play(.magicShimmer)
        }
        if let runes, let spirit = runes.guarding {
            call(spirit, over: defender, as: .guards, outcome: out, waits: runes.answers)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(RunePose.way - MotionConstants.runeRise))
                SFXManager.shared.play(spirit.sound)
            }
        }
        await table.throwStrike(from: slot, to: target, hidesDie: runes?.strike != nil)
        landSpirits()
        strikeBolt = nil
        // Where a spirit stands the older sparks stay away: their flash is a flat disc over it.
        let hasSpirit = runes?.strike != nil || runes?.guarding != nil
        func spark(_ effect: VFXEffectType) { if !hasSpirit { vfxManager.trigger(effect, at: defenderPos, speed: sm) } }
        strikeWeapon?.leaves = true
        stands?.react(from: mine ? .player : .enemy, landed: out != "miss" && out != "blocked", crit: out == "crit")

        switch out {
        case "miss":
            strikeShield?.stage = .gone
            spark(.miss)
            SFXManager.shared.play(.combatMiss)
            popup(text: tr("Missed!", "Мимо!"), color: DarkFantasyTheme.textTertiary, crit: false, onEnemy: mine)
            setChip(mine, Chip(text: tr("Missed", "Мимо"), detail: detail.isEmpty ? nil : detail, style: .miss, big: true))
        case "blocked":
            strikeShield?.stage = .clang
            spark(.block)
            SFXManager.shared.play(.combatBlock)
            // sparks, a ring, dust and stone off the shield — the bar does not move
            land(Splat(side: defender, damage: 0, crit: false, element: runes?.guarding?.element ?? .blood, kind: .blocked,
                       hasSpirit: hasSpirit, isSpiritsBlow: runes?.strike != nil))
            table.strikeStopped(at: target)
            table.shake(MotionConstants.strikeKickBlocked)
            popup(text: tr("Blocked", "Блок"), color: DarkFantasyTheme.info, crit: false, onEnemy: mine)
            setChip(mine, Chip(text: tr("Blocked", "Блок"), detail: detail.isEmpty ? nil : detail, style: .blocked, big: true))
            HapticManager.light()
        default:
            let crit = out == "crit"
            strikeShield?.stage = .broken
            // The blow lands: the streak of the swing is on the portrait and
            // everything holds for a moment (the hit-stop) before it bursts.
            land(Splat(side: defender, damage: dmg, crit: crit, element: element,
                       hasSpirit: hasSpirit, isSpiritsBlow: runes?.strike != nil))
            impact = DuelImpact(point: target, crit: crit, heavy: dmg >= max(8, (mine ? enemyMaxHp : playerMaxHp) / 6), side: defender)
            try? await Task.sleep(for: .seconds((crit ? MotionConstants.strikeHitStopCrit : MotionConstants.strikeHitStop) * sm))
            let log = CombatLog(
                attackerId: mine ? attackerCharacterId : defenderCharacterId,
                action: nil, targetZone: e.zone?.rawValue, defendZone: e.guardZone?.rawValue,
                damage: dmg, isCrit: crit, isMiss: false, isDodge: false, isBlocked: false,
                statusApplied: nil, heal: e.heal, damageType: nil, skillUsed: nil
            )
            let vfx = VFXEffectType.from(log)
            spark(vfx)
            SFXManager.shared.play(SFX.from(vfxType: vfx))
            // The painted burst on the portrait (`DiceImpactView`) is the picture of
            // the hit here; the classic screens' image effect would only sit on top of it.
            withAnimation(.easeInOut(duration: 0.1)) { if mine { enemyFlash = true } else { playerFlash = true } }
            portraitShakes[defender, default: 0] += 1
            table.bloodSpray(at: target, crit: crit)
            let teeth = table.boardHit(at: target, element: element, crit: crit)
            playBoardHitSounds(element: element, crit: crit, teeth: teeth, sm: sm)
            leaveMark(on: defender, element: element, crit: crit)
            if let heal = e.heal, heal > 0 {
                popup(text: "+\(heal)", color: DarkFantasyTheme.success, crit: false, onEnemy: !mine)
            }
            let name = crit ? tr("CRIT", "КРИТ") : out == "pierce" ? tr("PIERCE", "ПРОБОЙ") : tr("HIT", "УДАР")
            setChip(mine, Chip(text: "\(name) −\(dmg)", detail: detail.isEmpty ? nil : detail,
                               style: crit ? .crit : out == "pierce" ? .pierce : .hit, big: true))
            // the table jerks with every blow that goes through, twice as hard on a crit
            table.shake(crit ? MotionConstants.strikeKickCrit : MotionConstants.strikeKick)
            if crit { HapticManager.heavy() } else { HapticManager.medium() }
            if mine { stats.dealt += dmg } else { stats.taken += dmg }
        }
        syncHp(e.hp)
        cry(shout)

        // 3. Both dice home.
        try? await Task.sleep(for: .seconds((out == "blocked" ? 0.16 : 0.09) * sm))
        withAnimation(.easeInOut(duration: 0.1)) { enemyFlash = false; playerFlash = false }
        if out == "blocked" { strikeShield?.stage = .gone }
        await table.returnHome(attacker: slot, from: target)
        if strikeShield?.side == defender { strikeShield = nil }
        strikeWeapon = nil
        lunging = nil
        try? await Task.sleep(for: .seconds((out == "crit" ? 0.4 : 0.26) * sm))
        // Only a crit earns the rotten greens (Art, 2026-12-25), the last one too:
        // the finale waits for them.
        if out == "crit" { await pelt(defender) }
    }

    /// The stands throw at whoever let the crit through; every hit jolts his portrait.
    func pelt(_ side: DuelSide) async {
        guard let stands, let theirs = portraitFrames[.enemy], let mine = portraitFrames[.player] else { return }
        await stands.pelt(side, theirCard: theirs, myCard: mine) { [weak self] in
            self?.portraitShakes[side, default: 0] += 1
        }
    }

    /// The layers under the hit sound (Art, 2026-12-21: "few sound effects in the
    /// fight"): the body takes it, the board splinters, the element bites into the
    /// wood, and on a bloody crit the jaw cracks and teeth clatter down a beat later.
    private func playBoardHitSounds(element: DiceStrikeElement, crit: Bool, teeth: Int, sm: Double) {
        let sfx = SFXManager.shared
        sfx.play(.bodyThud)
        sfx.play(.woodSplinter)
        switch element {
        case .fire: sfx.play(.scorchSizzle)
        case .bolt: sfx.play(.boltZap)
        case .ice: sfx.play(.frostCrackle)
        case .poison: sfx.play(.acidHiss)
        case .arcane: sfx.play(.magicSpark)
        case .stone: sfx.play(.rockCrumble)
        case .shadow, .life: break
        case .blood: if crit { sfx.play(.boneCrunch) }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.42 * sm))
            if teeth > 0 { sfx.play(.teethClatter) }
            sfx.play(.debrisSettle)
        }
    }

    // MARK: - Shouts

    /// Heroes have voices, monsters have none.
    private func giveVoices() {
        var voices: [DuelSide: HeroVoice] = [:]
        voices[.player] = HeroVoice(attackerProfile)
        if !fightsMonster { voices[.enemy] = HeroVoice(defenderProfile) }
        shouter = HeroShouter(matchId: matchId, voices: voices, remembers: !isLive)
    }

    /// The round's shouts, by the blow they go with. Never in the lesson: there the guide speaks.
    private func shouts(of events: [DiceEvent]) -> [Int: HeroShouter.Call] {
        guard !lairDuel, !GuideManager.shared.isRunning else { return [:] }
        return shouter?.listen(to: events, round: round, full: [.player: playerMaxHp, .enemy: enemyMaxHp]) ?? [:]
    }

    private static func line(of call: HeroShouter.Call) -> NPCLine {
        let language = GameLanguage.chosen
        return NPCLine(call.shout.words(in: language), spoken: call.voice.asks(for: call.shout), language: language)
    }

    /// The least time a line stands, with or without a voice.
    private static func reading(_ line: NPCLine) -> Double {
        MotionConstants.cryRead + MotionConstants.cryLetter * Double(line.text.characters.count)
    }

    /// He shouts it: the words beside his portrait, the voice over the fight. The fight does not wait.
    private func cry(_ call: HeroShouter.Call?) {
        guard let call else { return }
        let line = Self.line(of: call)
        cryTask = Task { @MainActor [weak self] in
            if call.moment == .won {
                // The winner lets nobody finish.
                self?.cries = [:]
            } else {
                // One throat at a time: he hears the other out, but a curse a second late is no curse.
                let patience = Date().addingTimeInterval(1)
                while let ends = self?.cryEnds, ends > Date() {
                    guard ends < patience else { return }
                    try? await Task.sleep(for: .milliseconds(50))
                }
            }
            // Read while the dice were in the air (`prepare`).
            let track = await NPCVoice.shared.track(of: line.spoken, in: line.language)
            guard let self, !Task.isCancelled, self.finale == nil else { return }
            let cry = HeroCry(side: call.side, line: line, stain: call.stain, track: track, silence: Self.reading(line))
            self.cries[call.side] = cry
            self.cryEnds = cry.began.addingTimeInterval(max(cry.track.seconds, Self.reading(line)))
            NPCVoice.shared.speak(line.spoken, in: line.language)
            let stays = self.cryEnds.timeIntervalSinceNow + MotionConstants.cryStays
            try? await Task.sleep(for: .seconds(max(0, stays)))
            if self.cries[call.side]?.id == cry.id { self.cries[call.side] = nil }
        }
    }

    /// The screen goes while somebody is shouting.
    private func hush() {
        cryTask?.cancel()
        let lines = cries.values.map(\.line) + [finale?.lastWords?.line].compactMap { $0 }
        lines.forEach { NPCVoice.shared.stop(parts: $0.spoken, in: $0.language) }
        cries = [:]
    }

    /// Whoever is shouting as the fight ends, the winner most of all, is heard out before the card flies.
    private func letHimFinish() async {
        let left = min(2, cryEnds.timeIntervalSinceNow - 0.2)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
    }

    /// The loser's last words, unless the winner has had the end of the fight to himself. With Reduce
    /// Motion his card only fades: there is no moment for them.
    private func lastWords(of loser: DuelSide) async -> LastWords? {
        guard prefers3DTable, !lairDuel, !GuideManager.shared.isRunning, let call = shouter?.lastWords(of: loser) else { return nil }
        let line = Self.line(of: call)
        NPCVoice.shared.prepare(line.spoken, in: line.language)
        let track = await NPCVoice.shared.track(of: line.spoken, in: line.language)
        return LastWords(line: line, track: track, seconds: max(track?.seconds ?? 0, Self.reading(line)))
    }

    #if DEBUG
    /// Pictures only: these shouts stand until the next ones, silent, for as long as a picture takes.
    func previewCries(_ lines: [DuelSide: (moment: ShoutMoment, index: Int)]) {
        cries = Dictionary(uniqueKeysWithValues: lines.compactMap { side, wanted -> (DuelSide, HeroCry)? in
            guard let voice = HeroVoice(side == .player ? attackerProfile : defenderProfile),
                  let shout = HeroShouts.book(of: voice.race)[wanted.moment]?[safe: wanted.index] else { return nil }
            let call = HeroShouter.Call(side: side, moment: wanted.moment, shout: shout, voice: voice, isCrit: wanted.moment == .crit)
            let line = Self.line(of: call)
            return (side, HeroCry(side: side, line: line, stain: call.stain, track: nil, silence: Self.reading(line)))
        })
    }

    /// Pictures only: the end as `finish` stages it, without the server.
    func previewEnd(won: Bool) async {
        phase = .ending
        await letHimFinish()
        let words = await lastWords(of: won ? .enemy : .player)
        cries = [:]
        finale = Finale(won: won, loser: won ? .enemy : .player, lastWords: words)
    }
    #endif

    // MARK: - The runes' spirits

    /// Spirits stand over portraits: not in the flat lanes, not in a guardian's lair.
    private var showsSpirits: Bool { table != nil && !lairDuel && portraitFrames.count == 2 }

    /// A rune fires in a blow that is on its way: its spirit is due when the die is.
    private func call(_ spirit: RuneSpirit, over side: DuelSide, as role: RuneMoment.Role, outcome: String,
                      due: Double = RunePose.way, isNamed: Bool = true, waits: Bool = false) {
        runeMoments.append(RuneMoment(spirit: spirit, name: isNamed ? runeName(spirit.slug) : nil, side: side, role: role,
                                      outcome: outcome, at: Date().addingTimeInterval(due), hasLanded: false,
                                      leaves: waits ? .distantFuture : nil))
    }

    /// The table says the blow has landed.
    private func landSpirits() {
        for i in runeMoments.indices where !runeMoments[i].hasLanded {
            runeMoments[i].at = Date()
            runeMoments[i].hasLanded = true
            if runeMoments[i].leaves == nil { drop(runeMoments[i], after: MotionConstants.runeLife) }
        }
    }

    /// It has given all it had.
    private func dismiss(_ moment: RuneMoment) {
        guard let i = runeMoments.firstIndex(where: { $0.id == moment.id }) else { return }
        runeMoments[i].leaves = Date()
        drop(moment, after: MotionConstants.runeLife)
    }

    private func drop(_ moment: RuneMoment, after seconds: Double) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            self?.runeMoments.removeAll { $0.id == moment.id }
        }
    }

    /// A protecting rune answers the one who struck: the rapier itself flies at him, or a
    /// pack of shards. Returns as it arrives.
    private func answer(_ spirit: RuneSpirit, from owner: DuelSide, to foe: DuelSide) async {
        guard let mine = portraitFrames[owner], let theirs = portraitFrames[foe] else { return }
        let start = Self.strikePoint(on: mine, of: owner), end = Self.strikePoint(on: theirs, of: foe)
        SFXManager.shared.play(spirit.answersItself ? .swingWhoosh : spirit.sound)
        if spirit.answersItself {
            var thrust = spirit
            thrust.form = .darting
            call(thrust, over: foe, as: .strikes(from: start, to: end), outcome: "hit", isNamed: false)
            try? await Task.sleep(for: .seconds(RunePose.way))
            landSpirits()
        } else {
            let swarm = RuneSwarm(element: spirit.element, light: spirit.light, from: start, to: end)
            runeSwarm = swarm
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(MotionConstants.runeSwarm + 0.2))
                if self?.runeSwarm == swarm { self?.runeSwarm = nil }
            }
            try? await Task.sleep(for: .seconds(MotionConstants.runeSwarm))
        }
    }

    /// What a rune gives once the blow is over, or as its face lands. Its spirit is on the
    /// portrait, so no words: crystals fall into their sockets, HP comes back as a green
    /// number, an answer flies. `isLast`: it has nothing more to give.
    /// false = a status on the rival, which is still told in words (`animateRune`).
    private func spiritGives(_ spirit: RuneSpirit, _ e: DiceEvent, isLast: Bool, sm: Double) async -> Bool {
        let owner: DuelSide = e.side == "p" ? .player : .enemy, foe: DuelSide = e.side == "p" ? .enemy : .player
        let value = e.value ?? 0
        let standing = runeMoments.first { $0.side == owner && $0.role == .guards && $0.leaves == .distantFuture }
        switch e.fx {
        case "focus":
            if spirit.wakes {
                let moment = RuneMoment(spirit: spirit, name: runeName(spirit.slug), side: owner, role: .wakes, at: Date())
                runeMoments.append(moment)
                drop(moment, after: MotionConstants.runeWake)
                SFXManager.shared.play(spirit.sound)
            }
            await winFocus(e.focus, for: owner, sm: sm)
        case "heal":
            land(Splat(side: owner, damage: value, crit: false, element: .life, kind: .mend))
            vfxManager.trigger(.heal, at: owner == .player ? playerAvatarPos : enemyAvatarPos, speed: sm)
            SFXManager.shared.play(.combatHeal)
            syncHp(e.hp)
            try? await Task.sleep(for: .seconds(0.5 * sm))
        case "counter", "reflect":
            if let standing { dismiss(standing) }
            await answer(spirit, from: owner, to: foe)
            land(Splat(side: foe, damage: value, crit: false, element: spirit.element,
                       kind: spirit.answersItself ? .hit : .answer, hasSpirit: true, isSpiritsBlow: true))
            portraitShakes[foe, default: 0] += 1
            SFXManager.shared.play(.combatSpecial)
            HapticManager.medium()
            if owner == .player { stats.dealt += value } else { stats.taken += value }
            syncHp(e.hp)
            try? await Task.sleep(for: .seconds(0.5 * sm))
            return true
        case "freeze":
            if let standing { dismiss(standing) }
            await answer(spirit, from: owner, to: foe)
            return false
        default:
            return false
        }
        if isLast, let standing { dismiss(standing) }
        return true
    }

    private func animateRune(_ e: DiceEvent, isLast: Bool, sm: Double) async {
        let mine = e.side == "p"
        let slot: Slot = mine ? (e.die == "a" ? .pa : .pd) : (e.die == "a" ? .oa : .od)
        pulse(slot)
        if showsSpirits, let spirit = RuneSpirit(e.rune), await spiritGives(spirit, e, isLast: isLast, sm: sm) { return }
        let value = e.value ?? 0
        let name = runeName(e.rune ?? tr("Rune", "Руна"))
        switch e.fx {
        case "focus":
            if let f = e.focus { if mine { playerFocus = f } else { enemyFocus = f } }
            popup(text: "+\(value) ◆ \(name)", color: DarkFantasyTheme.goldBright, crit: false, onEnemy: !mine)
            SFXManager.shared.play(.combatBuff)
        case "heal":
            popup(text: "+\(value) \(name)", color: DarkFantasyTheme.success, crit: false, onEnemy: !mine)
            vfxManager.trigger(.heal, at: mine ? playerAvatarPos : enemyAvatarPos, speed: sm)
            SFXManager.shared.play(.combatHeal)
        case "counter", "reflect":
            // The rune owner's opponent takes the damage.
            popup(text: "−\(value) \(name)", color: DarkFantasyTheme.danger, crit: false, onEnemy: mine)
            SFXManager.shared.play(.combatSpecial)
            if mine { stats.dealt += value } else { stats.taken += value }
        case "bleed", "poison", "burn":
            popup(text: Self.dotName(e.fx).capitalized, color: DarkFantasyTheme.danger, crit: false, onEnemy: mine)
            SFXManager.shared.play(.combatPoison)
        case "stun":
            popup(text: tr("Stun!", "Оглушение!"), color: DarkFantasyTheme.gold, crit: false, onEnemy: mine)
            land(Splat(side: mine ? .enemy : .player, damage: 0, crit: false, element: .bolt, kind: .status))
            SFXManager.shared.play(.combatSpecial)
        case "freeze":
            popup(text: tr("Frozen", "Заморожен"), color: DarkFantasyTheme.cyan, crit: false, onEnemy: mine)
            land(Splat(side: mine ? .enemy : .player, damage: 0, crit: false, element: .ice, kind: .status))
            SFXManager.shared.play(.combatShield)
        case "taunt":
            popup(text: tr("Taunted", "Спровоцирован"), color: DarkFantasyTheme.gold, crit: false, onEnemy: mine)
            SFXManager.shared.play(.combatBuff)
        default:
            break
        }
        syncHp(e.hp)
        try? await Task.sleep(for: .seconds(0.5 * sm))
    }

    private func finish(winnerId: String?) async {
        // Walking out already ended it as a loss.
        guard !forfeiting else { return }
        timerTask?.cancel()
        stopLiveWatch()
        let won = (winnerId ?? "") == attackerCharacterId || (match?.winner == "p")
        endWon = won
        phase = .ending
        await letHimFinish()
        let words = await lastWords(of: won ? .enemy : .player)
        GuideManager.shared.fire(.battleEnded)
        if won {
            HapticManager.victory()
            // On the table the emblem has its own horn; two fanfares would fight.
            if lairDuel { SFXManager.shared.play(.battleVictory) }
        }
        else {
            HapticManager.defeat()
            if !endsUnderKnell { SFXManager.shared.play(.battleDefeat) }
        }

        // Latency pass (2026-10-15): the server settles the match WHILE the
        // 1.6 s ending card plays. These used to run one after the other
        // (card, then the round trip), so the result screen came 1.6 s +
        // RTT after the KO; now it comes after max(1.6 s, RTT).
        // With no in-fight end card (it duplicated the result screen) the
        // pause is the finale: the loser's card shatters (Art, 2026-12-20: "so the
        // win or the loss is really felt"). A boss falls the same way, in his pit.
        // A win ends under the emblem (Art, 2026-12-26), a loss under its own and
        // in the coffin (Art, 2026-12-31).
        // Before that he has his say, if the winner has not had his (`HeroShouter`).
        cries = [:]
        finale = Finale(won: won, loser: won ? .enemy : .player, lastWords: words)
        stands?.celebrate(won ? .player : .enemy)
        let endingCard: Duration = (lairDuel ? Self.finaleDuration : Self.emblemDuration)
            + .seconds(DuelFinaleOverlay.wait(for: words))

        // Dungeon Rush: the rush route settles the room (rewards, HP%, next
        // room) and its response goes back to the rush screen.
        if opponentType == .dungeonRush, let runId = dungeonRunId {
            let service = DungeonService(appState: appState)
            async let settled = service.rushFight(runId: runId, matchId: matchId)
            try? await Task.sleep(for: endingCard)
            phase = .completing
            let settledResult = await settled
            if let result = settledResult {
                appState.pendingRushFightResult = result
                phase = .finished(winnerId: won ? attackerCharacterId : defenderCharacterId)
            } else {
                phase = .error(message: tr("Couldn't settle the rush room", "Не удалось закрыть комнату спуска"))
            }
            return
        }

        // Descent: the run takes the duel back (HP, the spoils or the end of
        // the run) and its response goes back to the Descent screen.
        if opponentType == .descent, let runId = dungeonRunId {
            let service = DescentService(appState: appState)
            async let settled = service.settleFight(runId: runId, matchId: matchId)
            try? await Task.sleep(for: endingCard)
            phase = .completing
            let outcome = await settled
            switch outcome {
            case .success(let result):
                appState.pendingDescentResult = result
                phase = .finished(winnerId: won ? attackerCharacterId : defenderCharacterId)
            case .failure(let failure):
                phase = .error(message: failure.message)
            }
            return
        }

        // Arena fights open the result screen right after the KO beat and the
        // rewards land on it (latency pass 2026-12-17). The settlement runs on
        // its own task: leaving this screen must not cancel it.
        if settlesInBackground {
            // Gate of Trials, seal I ("First Blood", a loss counts too). Only the
            // old resolve path marked it, so a dice duel never broke the seal and
            // the armor seal broke first under its name (QA 2026-12-21, B60).
            TutorialManager.shared.completeFTUEObjective(.firstBattle)
            let provisional = provisionalCombatData(won: won, winnerId: winnerId)
            appState.pendingLoot = []
            appState.combatRewardsNeedCredit = false
            appState.combatSettlingMatchId = matchId
            appState.combatResult = provisional
            appState.combatData = provisional
            let state = appState
            let id = matchId
            let seat = live?.seat
            Task { @MainActor in
                if let seat {
                    await Self.settleLive(matchId: id, ownsTable: seat == "p", appState: state)
                } else {
                    await Self.settle(matchId: id, appState: state)
                }
            }
            try? await Task.sleep(for: endingCard)
            phase = .finished(winnerId: won ? attackerCharacterId : defenderCharacterId)
            return
        }

        async let completion = Self.completeMatch(matchId: matchId)
        try? await Task.sleep(for: endingCard)
        phase = .completing
        let outcome = await completion
        switch outcome {
        case .success(let data):
            finalCombatData = data
            appState.announceHalls(data.hallsWon)
            if let nest = data.nestWon, DiceNest.canDraw(nest.key) {
                await withCheckedContinuation { answered in
                    nestAnswer = answered
                    nestDrop = nest
                }
            }
            if let bone = data.boneWon, !Task.isCancelled {
                await withCheckedContinuation { answered in
                    boneAnswer = answered
                    boneDrop = bone
                }
            }
            phase = .finished(winnerId: data.result.winnerId ?? winnerId ?? defenderCharacterId)
        case .failure(let error):
            if case APIError.clientError(let status, _, _) = error, status == 404 {
                phase = .unavailable
            } else {
                phase = .error(message: (error as? APIError)?.errorDescription ?? tr("Failed to complete match", "Бой не завершился"))
            }
        }
    }

    /// The player has seen the finger. It is in the hand already.
    func answerBone() {
        boneDrop = nil
        boneAnswer?.resume()
        boneAnswer = nil
    }

    /// The player has seen the nest: laid down at once, or left for the Appearance screen.
    func answerNest(_ wears: Bool) {
        if wears, let nest = nestDrop, let hero = appState.currentCharacter {
            let before = hero.diceNest
            let state = appState
            state.currentCharacter?.diceNest = nest.key
            SFXManager.shared.play(.diceHit)
            Task { @MainActor in
                do {
                    let res: DiceNestChangeResponse = try await APIClient.shared.patch(
                        APIEndpoints.characterNest(hero.id), body: DiceNestChangeRequest(nest: nest.key)
                    )
                    state.currentCharacter?.diceNest = res.equipped
                } catch {
                    state.currentCharacter?.diceNest = before
                    state.showToast(tr("The nest is yours, but not laid down", "Гнездо твоё, но не постелено"), subtitle: tr("Try it in Appearance, Nests", "Попробуй в «Облик», «Гнёзда»"), type: .info)
                }
            }
        }
        nestDrop = nil
        nestAnswer?.resume()
        nestAnswer = nil
    }

    /// Arena fights (pvp / bot) settle behind the result screen.
    var settlesInBackground: Bool { opponentType == .pvp || opponentType == .bot }

    /// How long the end of a fight in a guardian's lair holds the screen before the
    /// result opens (`LairScene`).
    static let finaleDuration: Duration = .seconds(4.4)
    /// The same on the table, where a fight ends under an emblem. Won: its last die
    /// lands at 3.7 s, and its numbers want a moment to be read (`VictoryEmblem`).
    /// Lost: the last nail goes in at 5.7 s and it is dark by the end (`DefeatEmblem`).
    static let emblemDuration: Duration = .seconds(5.9)

    /// A lost fight on the table ends under the defeat emblem, whose knell is its
    /// sound (`defeat_knell`). `battle_defeat` stays where no emblem plays, and under
    /// Reduce Motion, where the emblem stands still and its lid and nails would
    /// knock at nothing.
    private var endsUnderKnell: Bool { !lairDuel && !reduceMotion }

    /// Leaving is offered only in arena duels while the fight runs.
    var canForfeit: Bool {
        guard settlesInBackground, !forfeiting, finale == nil else { return false }
        switch phase {
        case .intro, .decide, .busy: return true
        default: return false
        }
    }

    /// The player left the duel: it is lost now (2026-12-20, Art: "leaving the
    /// fight loses it automatically"). The server settles it as a loss; the
    /// defeat plays out on stage and the result screen opens on it.
    func forfeit() {
        guard canForfeit else { return }
        if sitsAtFarSeat {
            leaveTable()
            return
        }
        forfeiting = true
        stopTimer()
        stopLiveWatch()
        choosing = false
        pick = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            var ratingChange: Int?
            var ratingBefore: Int?
            var ratingAfter: Int?
            if !self.matchId.isEmpty {
                do {
                    let res: ForfeitResponse = try await APIClient.shared.post(
                        APIEndpoints.pvpMatchForfeit, body: ForfeitRequest(matchId: self.matchId))
                    ratingChange = res.ratingChange
                    ratingBefore = res.ratingBefore
                    ratingAfter = res.ratingAfter
                } catch {
                    if case APIError.clientError(let status, _, _) = error, status == 409 {
                        // Already over (won or settled): let the fight finish as it is.
                        self.forfeiting = false
                        if self.phase.isDeciding { self.resumeTimer() }
                        return
                    }
                    // Unreachable server: the duel is closed as a loss at the
                    // next start anyway (pvp-forfeit.ts), so leaving still loses it.
                }
            }
            // Before /match/start answered, its task closes the match it opens.
            if !self.matchId.isEmpty { self.flowTask?.cancel() }
            self.endWon = false
            self.phase = .ending
            self.finale = Finale(won: false, loser: .player, forfeited: true)
            self.stands?.celebrate(.enemy)
            HapticManager.defeat()
            if !self.endsUnderKnell { SFXManager.shared.play(.battleDefeat) }

            var provisional = self.provisionalCombatData(won: false, winnerId: self.defenderCharacterId)
            provisional = provisional.withForfeit(ratingChange: ratingChange, before: ratingBefore, after: ratingAfter)
            self.appState.pendingLoot = []
            self.appState.combatRewardsNeedCredit = false
            self.appState.combatSettlingMatchId = nil
            self.appState.combatResult = provisional
            self.appState.combatData = provisional
            try? await Task.sleep(for: self.lairDuel ? Self.finaleDuration : Self.emblemDuration)
            await CharacterService(appState: self.appState).loadCharacter()
            self.phase = .finished(winnerId: self.defenderCharacterId)
        }
    }

    /// The far seat of a live duel gets up. Nothing is lost by that alone: my
    /// shadow fights the duel out by the same rules, and its result comes by mail.
    private func leaveTable() {
        forfeiting = true
        stopTimer()
        stopLiveWatch()
        choosing = false
        pick = nil
        flowTask?.cancel()
        let id = matchId
        Task { @MainActor [weak self] in
            if !id.isEmpty {
                _ = try? await APIClient.shared.post(
                    APIEndpoints.pvpLiveLeave, body: LiveMatchRequest(matchId: id)) as LiveLeaveResponse
            }
            self?.leave(with: ExitNote(title: tr("You Left the Table", "Стол покинут"),
                                       subtitle: tr("Your shadow fights on. The result will come by mail.", "Дальше дерётся твоя тень. Итог придёт по почте.")))
        }
    }

    /// The server throws for me from here on (I kept silent too long). The duel is
    /// not mine to fight or to leave any more: its result comes by mail.
    private func takenByShadow() {
        forfeiting = true
        stopTimer()
        stopLiveWatch()
        choosing = false
        pick = nil
        flowTask?.cancel()
        leave(with: ExitNote(title: tr("Your Shadow Took Your Seat", "Твоё место заняла тень"),
                             subtitle: tr("It fights \(enemyName) for you. The result will come by mail.", "Она дерётся с \(enemyName) за тебя. Итог придёт по почте.")))
    }

    /// The result as the duel showed it, for the result screen to open on
    /// while `/pvp/match/complete` is in flight: who won and the final HP.
    /// Gold, XP, rating and loot stay nil until the server answers. The log
    /// is one line per side, so the stars and the near-miss line read the
    /// same totals the server's log will give.
    private func provisionalCombatData(won: Bool, winnerId: String?) -> CombatData {
        let me = attackerProfile
        let rival = defenderProfile
        let player = CombatFighter(
            id: attackerCharacterId, characterName: me?.name ?? appState.currentCharacter?.characterName ?? tr("Hero", "Герой"),
            characterClass: me?.characterClass ?? appState.currentCharacter?.characterClass ?? .warrior,
            origin: appState.currentCharacter?.origin, level: me?.level ?? appState.currentCharacter?.level ?? 1,
            maxHp: playerMaxHp, currentHp: playerHp, avatar: me?.avatar ?? appState.currentCharacter?.avatar)
        var enemy = CombatFighter(
            id: defenderCharacterId, characterName: rival?.name ?? enemyName,
            characterClass: rival?.characterClass ?? .warrior, origin: nil, level: rival?.level ?? 1,
            maxHp: enemyMaxHp, currentHp: enemyHp, avatar: rival?.avatar)
        enemy.isBot = rival?.isBot
        func line(_ attacker: String, _ damage: Int, crit: Bool) -> CombatLog {
            CombatLog(attackerId: attacker, action: "attack", targetZone: nil, defendZone: nil,
                      damage: max(0, damage), isCrit: crit, isMiss: false, isDodge: false, isBlocked: false,
                      statusApplied: nil, heal: nil, damageType: nil, skillUsed: nil)
        }
        let result = CombatResultInfo(
            isWin: won, winnerId: winnerId ?? (won ? attackerCharacterId : defenderCharacterId),
            goldReward: nil, xpReward: nil, turnsTaken: nil, ratingChange: nil,
            ratingBefore: nil, ratingAfter: nil, tierChange: nil, firstWinBonus: nil,
            leveledUp: nil, newLevel: nil, statPointsAwarded: nil, passivePointsAwarded: nil)
        return CombatData(
            player: player, enemy: enemy,
            combatLog: [line(attackerCharacterId, enemyMaxHp - enemyHp, crit: playerLandedCrit),
                        line(defenderCharacterId, playerMaxHp - playerHp, crit: false)],
            // "challenge" puts GUILD HALL on the result screen, as the server's answer will;
            // "deed" leads back to the map the fight began on.
            result: result,
            source: deedSessionId != nil ? "deed"
                : challengeId != nil || friendCode != nil || liveEntry != nil ? "challenge" : opponentType == .bot ? "bot" : "pvp",
            matchId: matchId)
    }

    /// Settles a finished arena duel and hands the real result to the result
    /// screen. `completeMatch` already retries a dropped connection; past
    /// that, the screen keeps the provisional result and a toast offers a retry
    /// (an unsettled duel would be forfeited at the next start).
    static func settle(matchId: String, appState: AppState) async {
        let outcome = await completeMatch(matchId: matchId)
        let stillWaiting = appState.combatSettling && appState.combatResult?.matchId == matchId
        if appState.combatSettlingMatchId == matchId { appState.combatSettlingMatchId = nil }

        switch outcome {
        case .success(let data):
            appState.announceHalls(data.hallsWon)
            guard stillWaiting else {
                // The player left the result screen first: the reward is on
                // the server, a reload puts it on the hero.
                await CharacterService(appState: appState).loadCharacter()
                return
            }
            appState.pendingLoot = (data.loot ?? []).map { PendingLootItem($0) }
            appState.combatRewardsNeedCredit = true
            appState.combatResult = data
            appState.combatData = data
        case .failure(let error):
            await settlementFailed(matchId: matchId, error: error, appState: appState)
        }
    }

    /// A live duel ends for both fighters at once, and either app may be the one
    /// that settles it. The owner's answer is the result itself; the far seat,
    /// and an owner who came second, read theirs at /pvp/live/result.
    static func settleLive(matchId: String, ownsTable: Bool, appState: AppState) async {
        var data: CombatData?
        var failure: Error?
        if ownsTable {
            switch await completeMatch(matchId: matchId) {
            case .success(let mine): data = mine
            case .failure(let error): failure = error
            }
        } else {
            // Settled in the owner's name, for the same pay; the answer carries no result.
            _ = try? await APIClient.shared.post(
                APIEndpoints.pvpMatchComplete, body: InteractiveMatchCompleteRequest(matchId: matchId)) as LiveSettleAck
        }
        if data == nil { data = await liveResult(matchId: matchId) }
        let stillWaiting = appState.combatSettling && appState.combatResult?.matchId == matchId
        if appState.combatSettlingMatchId == matchId { appState.combatSettlingMatchId = nil }

        guard let data else {
            // Nobody's settlement went through from here. The owner is offered
            // a retry, as after any duel; the far seat's letter will tell him.
            if ownsTable, let failure {
                await settlementFailed(matchId: matchId, error: failure, appState: appState)
            } else {
                await CharacterService(appState: appState).loadCharacter()
            }
            return
        }
        appState.announceHalls(data.hallsWon)
        guard stillWaiting else {
            await CharacterService(appState: appState).loadCharacter()
            return
        }
        appState.pendingLoot = (data.loot ?? []).map { PendingLootItem($0) }
        appState.combatRewardsNeedCredit = true
        appState.combatResult = data
        appState.combatData = data
    }

    /// The duel's result from my seat, once it is settled and its letter written.
    private static func liveResult(matchId: String) async -> CombatData? {
        for attempt in 0..<12 {
            if attempt > 0 { try? await Task.sleep(for: .seconds(1)) }
            let answer = try? await APIClient.shared.post(
                APIEndpoints.pvpLiveResult, body: LiveMatchRequest(matchId: matchId)) as LiveResultAnswer
            if case .ready(let data)? = answer { return data }
        }
        return nil
    }

    /// The settlement didn't go through: say so and offer a retry. A retry
    /// that lands later reports the reward in a toast and reloads the hero
    /// (the result screen has moved on by then).
    private static func settlementFailed(matchId: String, error: Error, appState: AppState) async {
        if case APIError.clientError(let status, _, _) = error, status == 409 {
            // Settled already: an earlier answer got lost on the way back.
            await CharacterService(appState: appState).loadCharacter()
            return
        }
        appState.showToast(
            tr("Couldn't settle the fight", "Бой не удалось закрыть"),
            subtitle: (error as? APIError)?.errorDescription ?? "",
            type: .error,
            actionLabel: tr("Retry", "Ещё раз"),
            action: {
                Task { @MainActor in
                    switch await completeMatch(matchId: matchId) {
                    case .success(let data):
                        appState.announceHalls(data.hallsWon)
                        await CharacterService(appState: appState).loadCharacter()
                        let gold = data.result.goldReward ?? 0
                        let xp = data.result.xpReward ?? 0
                        appState.showToast(tr("Fight settled", "Бой закрыт"), subtitle: tr("+\(gold) gold · +\(xp) XP", "+\(gold) золота · +\(xp) опыта"), type: .reward)
                    case .failure(let again):
                        await settlementFailed(matchId: matchId, error: again, appState: appState)
                    }
                }
            }
        )
    }

    private static func completeMatch(matchId: String) async -> Result<CombatData, Error> {
        let request = InteractiveMatchCompleteRequest(matchId: matchId)
        do {
            // Rewards are settled here: retry a dropped connection.
            let data = try await Self.withNetworkRetry { () async throws -> CombatData in
                try await APIClient.shared.post(APIEndpoints.pvpMatchComplete, body: request)
            }
            return .success(data)
        } catch {
            return .failure(error)
        }
    }

    // MARK: - Helpers

    private func setShown(_ slot: Slot, _ face: Int) {
        guard var s = shown else { return }
        switch slot {
        case .pa: s.p.a = face
        case .pd: s.p.d = face
        case .oa: s.o.a = face
        case .od: s.o.d = face
        case .oa2: s.o.a2 = face
        }
        shown = s
    }

    private func pulse(_ slot: Slot) {
        pulses[slot, default: 0] += 1
        table?.pulse(slot)
    }

    private func setChip(_ mine: Bool, _ chip: Chip) {
        withAnimation(.easeOut(duration: 0.15)) { if mine { chipP = chip } else { chipO = chip } }
    }

    private func syncHp(_ hp: DiceHpSnap) {
        withAnimation(.easeInOut(duration: 0.3)) {
            playerHp = max(0, hp.p)
            enemyHp = max(0, hp.o)
        }
    }

    private func popup(text: String, color: Color, crit: Bool, onEnemy: Bool) {
        if damagePopups.count >= 5 { damagePopups.removeFirst() }
        let p = DamagePopup(text: text, color: color, isCrit: crit, onDefender: onEnemy)
        damagePopups.append(p)
        let id = p.id
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.1))
            self?.damagePopups.removeAll { $0.id == id }
        }
    }

    private func refreshChips() {
        guard let m = match else { return }
        chipP = Self.chip(m.preview.p, stunned: m.p.stunned)
        chipO = Self.chip(m.preview.o, stunned: m.o.stunned)
    }

    static func chip(_ p: DiceStrikePreview?, stunned: Bool) -> Chip {
        if stunned { return Chip(text: tr("Stunned", "Оглушён"), style: .miss) }
        guard let p else { return Chip(text: "—", style: .wait) }
        var parts: [String] = []
        if p.missChance > 0 { parts.append(tr("\(Int((p.missChance * 100).rounded()))% MISS", "\(Int((p.missChance * 100).rounded()))% ПРОМАХ")) }
        if p.opens { parts.append(tr("SWEEP", "РАЗМАХ")) }
        if p.halved { parts.append(tr("CUT", "СРЕЗАН")) }
        let detail = parts.isEmpty ? nil : parts.joined(separator: " · ")
        switch p.out {
        case "blocked": return Chip(text: tr("Blocked", "Блок"), detail: detail, style: .blocked)
        case "miss": return Chip(text: tr("Miss", "Промах"), detail: detail, style: .miss)
        case "crit": return Chip(text: tr("CRIT ~\(p.expected)", "КРИТ ~\(p.expected)"), detail: detail, style: .crit)
        case "pierce": return Chip(text: tr("PIERCE ~\(p.expected)", "ПРОБОЙ ~\(p.expected)"), detail: detail, style: .pierce)
        default: return Chip(text: tr("HIT ~\(p.expected)", "УДАР ~\(p.expected)"), detail: detail, style: .hit)
        }
    }

    private static func dotName(_ kind: String?) -> String {
        switch kind {
        case "poison": return "poison"
        case "burn": return "burn"
        default: return "bleed"
        }
    }

    private static func message(for error: Error, kind: DiceKind) -> String {
        if case APIError.clientError(_, let msg, let body) = error {
            switch body?["error"] as? String ?? msg {
            case "not_enough_focus": return tr("Not enough Focus.", "Не хватает фокуса.")
            case "frozen": return tr("Your attack die is frozen this round.", "В этом раунде твоя кость атаки заморожена.")
            case "blood_throws": return tr("The blood throws your attack die this round.", "В этом раунде твою кость атаки бросает кровь.")
            case "already_acted": return tr("One action per round.", "Одно действие за раунд.")
            case "same_face": return tr("That face is already up.", "Эта грань и так наверху.")
            default: return msg
            }
        }
        return (error as? APIError)?.errorDescription ?? tr("Action failed", "Не вышло")
    }
}
