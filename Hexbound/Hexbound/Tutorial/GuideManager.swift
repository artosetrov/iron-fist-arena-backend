import SwiftUI

// MARK: - Guided tutorial ("за ручку", 2026-12-21)
//
// Chapter I walks a new hero through the real screens: the screen goes dark
// under a smoke veil, only the thing to tap stays lit inside four forged
// brackets, a gauntlet presses on it (or an arrow points at it) and the owner
// of the place says what to do. Canvas: "Hexbound — Туториал за ручку"
// (https://claude.ai/artifact/NC8cy8pjGU7QXinabk71bD); art and jobs in
// `docs/08_prompts/GUIDE_KIT_PROMPTS.md`.
//
// How it works:
// - Screens mark what can be lit with `.guideAnchor("id")`; the anchor reports
//   its global frame here.
// - A step shows only while its screen anchor is on screen and no ceremony
//   is up, so the guide never draws over a modal or the wrong screen.
// - Hard steps (the first fight) let touches through the lit hole only.
//   Soft steps (the shop) dim the screen but block nothing, with SKIP TIPS.
// - A step moves on by a tap, by an anchor appearing (the next screen is up),
//   or by an event the game fires (`GuideManager.shared.fire(.rerolled)`).
// - Progress is saved per hero; a killed app resumes at the step that opens
//   the current part (the Arena for the fight, the shop for the shop).
// - Settings → Game plays it again (`replay`, 2026-12-29): the same steps, all
//   soft, so a seasoned hero can leave at any moment. Nothing of it is saved.

enum GuideEvent: String {
    case diceLanded
    case rerolled
    case fightPressed
    case battleEnded
    case itemBought
}

enum GuideMode: Equatable {
    /// Only the lit hole takes touches.
    case hard
    /// Dimmed but nothing blocked; SKIP TIPS ends the soft part.
    case soft
}

/// What the duel says about round 1 — the lines read it so they always
/// match the faces the server rolled.
struct GuideBattleContext: Equatable {
    var yourOut: String?
    var yourDamage: Int = 0
    var theirOut: String?
    var theirDamage: Int = 0
    var canReroll = false
    var rerollCost = 2

    /// Their blow lands on you.
    var theyGetThrough: Bool {
        guard let out = theirOut else { return false }
        return out == "hit" || out == "pierce" || out == "crit"
    }
}

struct GuideStep {
    enum Advance: Equatable {
        /// Tap anywhere (hard) or on the guide (soft).
        case tap
        /// This anchor showing up means the player got there.
        case appears(String)
        /// The game fires it.
        case event(GuideEvent)
    }

    let id: String
    var speaker: NPCSpeaker = .tavern
    /// Must be on screen for the step to show.
    var screen: String
    /// Lit inside the brackets; nil = no hole.
    var anchor: String?
    /// Air between the lit thing and the brackets.
    var holePad = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
    /// Painted scene behind the speech (an introduction).
    var scene: String?
    var mode: GuideMode = .hard
    var advance: Advance
    /// What to do, when it isn't a tap on the hole.
    var hint: String?
    /// Waits for its event without drawing anything.
    var silent = false
    /// The line talks about what is over the hole: the speech goes to the top
    /// and the veil thins, so that stays readable.
    var keepsAboveClear = false
    /// A picture of what the line says, under it in the speech box.
    var art: GuideArt?
    var line: @MainActor (GuideBattleContext) -> String = { _ in "" }
    /// The Russian of a line with numbers in it. A fixed line has its own in `TutorialTalk`.
    var russian: (@MainActor (GuideBattleContext) -> String)?
    /// What is said aloud when the line holds numbers: recordings played in a
    /// row. nil = the line itself. Every string here and every fixed line needs
    /// a recording (`scripts/npc_voice`), or the step is silent.
    var voice: (@MainActor (GuideBattleContext) -> [String])?
    var skip: @MainActor (GuideBattleContext) -> Bool = { _ in false }

    /// The line in the language of the game.
    @MainActor
    func words(_ ctx: GuideBattleContext, in language: GameLanguage) -> String {
        guard language != .en, let russian else { return language.city(line(ctx)) }
        return russian(ctx)
    }

    /// The gauntlet presses on the hole (the player must tap it) — otherwise
    /// the arrow points at it.
    var presses: Bool {
        switch advance {
        case .tap: return false
        case .appears, .event: return anchor != nil
        }
    }
}

@MainActor
@Observable
final class GuideManager {
    static let shared = GuideManager()

    private(set) var frames: [String: CGRect] = [:]
    private(set) var index: Int?
    /// Bumped on a tap that missed the hole: the speech box shakes.
    private(set) var missCount = 0
    /// The duel's view of round 1, set by `DiceBattleViewModel`.
    @ObservationIgnored var battleProvider: (@MainActor () -> GuideBattleContext?)?
    @ObservationIgnored private var heroId: String?

    private(set) var steps: [GuideStep] = GuideScript.chapterOne
    /// Asked for in Settings, by a hero who has been through it or skipped it.
    private(set) var isReplay = false

    private init() {}

    var current: GuideStep? {
        guard let i = index, steps.indices.contains(i) else { return nil }
        return steps[i]
    }

    var isRunning: Bool { index != nil }

    var battle: GuideBattleContext { battleProvider?() ?? GuideBattleContext() }

    /// The step to draw now, if its screen (and its hole) are up.
    var visibleStep: GuideStep? {
        guard let step = current, !step.silent, frames[step.screen] != nil else { return nil }
        if let anchor = step.anchor, frames[anchor] == nil { return nil }
        return step
    }

    /// The hub map brings this building to the middle of the screen.
    var hubFocus: String? {
        switch current?.anchor {
        case GuideAnchorID.hubArena: "arena"
        case GuideAnchorID.hubShop: "shop"
        default: nil
        }
    }

    // MARK: Anchors

    func setFrame(_ id: String, _ rect: CGRect?) {
        guard frames[id] != rect else { return }
        frames[id] = rect
        if rect != nil, case .appears(let wanted)? = current?.advance, wanted == id {
            advance()
        }
    }

    // MARK: Lifecycle

    /// Entering the game with a hero: start chapter I for a new hero, or
    /// resume one that was left half-way.
    func begin(heroId: String, fights: Int) {
        guard self.heroId != heroId || index == nil else { return }
        self.heroId = heroId
        index = nil
        useScript(replay: false)
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: doneKey(heroId)) else { return }
        let saved = defaults.object(forKey: stepKey(heroId)) as? Int
        guard saved != nil || fights == 0 else { return }
        index = resumeIndex(saved ?? 0, fights: fights)
        enterStep()
    }

    /// Settings: chapter I from its first step, whatever the hero has done.
    func replay(heroId: String) {
        self.heroId = heroId
        useScript(replay: true)
        index = 0
        enterStep()
    }

    /// The hero stands in the city again. A replay whose lesson he walked out of
    /// ends there; left waiting, it would hold back every other hint.
    func backInCity() {
        guard isReplay, let step = current, step.screen != GuideAnchorID.hubHero else { return }
        finish(skipped: true)
    }

    /// The shop has nothing better that this hero can pay for: a replay ends.
    func nothingToPick() {
        guard isReplay, current?.id == GuideScript.shopPick else { return }
        finish(skipped: false)
    }

    /// Back to the title or another hero.
    func suspend() {
        index = nil
        heroId = nil
        useScript(replay: false)
    }

    private func useScript(replay: Bool) {
        isReplay = replay
        steps = replay ? GuideScript.chapterOneAgain : GuideScript.chapterOne
    }

    func fire(_ event: GuideEvent) {
        guard let step = current else { return }
        if case .event(let wanted) = step.advance, wanted == event {
            advance()
            return
        }
        // A replay blocks nothing: FIGHT can be pressed before its step.
        if isReplay, event == .fightPressed, let i = index, let wait = position(of: GuideScript.waitBattle), i < wait {
            jump(to: wait)
        }
        // The fight ended before the lesson did (AUTO, a fast KO): go on to the shop part.
        if event == .battleEnded, let i = index, let wait = position(of: GuideScript.waitBattle), i < wait {
            jump(to: wait + 1)
        }
        if event == .itemBought, let i = index, let shop = position(of: GuideScript.shopIntro), i >= shop {
            finish(skipped: false)
        }
    }

    /// A tap on the veil or in the hole of a tap step.
    func tapped(inHole: Bool) {
        guard let step = current else { return }
        if step.advance == .tap {
            advance()
        } else if !inHole, step.mode == .hard {
            missCount += 1
            HapticManager.warning()
        }
    }

    /// SKIP TIPS: the soft part is over.
    func skipTips() {
        track(current?.id ?? "", "skip")
        finish(skipped: true)
    }

    // MARK: Steps

    private func advance() {
        guard let i = index else { return }
        if let step = current {
            track(step.id, "done")
        }
        jump(to: i + 1)
    }

    private func jump(to next: Int) {
        guard next < steps.count else {
            finish(skipped: false)
            return
        }
        index = next
        enterStep()
    }

    /// Skips the steps that don't apply (no reroll lesson when your guard
    /// already holds), then saves where the hero is.
    private func enterStep() {
        while let step = current, step.skip(battle), let i = index {
            guard i + 1 < steps.count else {
                finish(skipped: false)
                return
            }
            index = i + 1
        }
        missCount = 0
        guard let i = index, let heroId else { return }
        // A replay is not taken up again after the app is closed.
        if !isReplay { UserDefaults.standard.set(i, forKey: stepKey(heroId)) }
        if let step = current, !step.silent {
            track(step.id, "shown")
        }
    }

    /// Can the player reach the step's hole? At least half of it has to be on
    /// screen: an anchor that reports a frame past the edge is not enough.
    func isHoleReachable(in screen: CGRect) -> Bool {
        guard let anchor = current?.anchor else { return true }
        guard let hole = frames[anchor], hole.width > 0, hole.height > 0 else { return false }
        let seen = hole.intersection(screen)
        guard !seen.isNull else { return false }
        return seen.width * seen.height >= hole.width * hole.height * 0.5
    }

    /// The hole is out of reach: move on rather than leave the player stuck
    /// behind the veil. The next step waits for its own screen, so the veil
    /// lifts and the player is free to walk there.
    func holeUnreachable(stepId: String) {
        guard current?.id == stepId else { return }
        track(stepId, "anchor_missing")
        advance()
    }

    private func finish(skipped: Bool) {
        if let heroId {
            UserDefaults.standard.set(true, forKey: doneKey(heroId))
            UserDefaults.standard.removeObject(forKey: stepKey(heroId))
            // Its merchant used to pop up right over the finished purchase.
            NPCHintManager.shared.markSeen([.arena, .shop], for: heroId)
        }
        track("chapter_1", skipped ? "skipped" : "complete")
        index = nil
        useScript(replay: false)
    }

    /// A replay goes under its own names, or it would spoil the new players' funnel.
    private func track(_ step: String, _ action: String) {
        AnalyticsService.shared.track(.onboardingStep, [
            "step": .string(isReplay ? "again.\(step)" : step), "action": .string(action),
        ])
    }

    private func position(of id: String) -> Int? {
        steps.firstIndex { $0.id == id }
    }

    /// A step inside the fight can't be resumed outside it: start again at
    /// "go to the Arena". Past the fight, wait for the shop.
    private func resumeIndex(_ saved: Int, fights: Int) -> Int {
        let toArena = position(of: GuideScript.toArena) ?? 0
        let wait = position(of: GuideScript.waitBattle) ?? toArena
        if fights > 0 { return max(saved, wait + 1) }
        if saved > toArena && saved <= wait { return toArena }
        return min(saved, steps.count - 1)
    }

    private func stepKey(_ hero: String) -> String { "guide.chapter1.step.\(hero)" }
    private func doneKey(_ hero: String) -> String { "guide.chapter1.done.\(hero)" }
}

// MARK: - Anchors

enum GuideAnchorID {
    static let hubHero = "hub.hero"
    static let hubArena = "hub.arena"
    static let hubShop = "hub.shop"
    static let arenaFight = "arena.fight"
    static let battleTable = "battle.table"
    static let battleTray = "battle.tray"
    static let battleStrikeLane = "battle.strikeLane"
    static let battleGuardLane = "battle.guardLane"
    static let battleReroll = "battle.reroll"
    static let battleFight = "battle.fight"
    static let shopScreen = "shop.screen"
    static let shopPick = "shop.pick"
    static let shopBuy = "shop.buy"
}

extension View {
    /// Reports this view's frame to the guide so a step can light it.
    /// `nil` marks nothing.
    func guideAnchor(_ id: String?) -> some View {
        modifier(GuideAnchorModifier(id: id))
    }
}

private struct GuideAnchorModifier: ViewModifier {
    let id: String?

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                if let id { GuideManager.shared.setFrame(id, frame) }
            }
            .onDisappear {
                if let id { GuideManager.shared.setFrame(id, nil) }
            }
    }
}

// MARK: - Chapter I «First Blood»

enum GuideScript {
    static let toArena = "hub.toArena"
    static let waitBattle = "battle.wait"
    static let shopIntro = "shop.intro"
    static let shopPick = "shop.pick"
    static let arenaFight = "arena.fight"

    static let chapterOne: [GuideStep] = [
        GuideStep(
            id: "hub.welcome", screen: GuideAnchorID.hubHero,
            scene: "guide-scene-tavern", advance: .tap,
            line: { _ in "Welcome to Dregmar, stranger. I am Grotmund. Stay close, and I will show you how not to die. Not today, at least." }
        ),
        GuideStep(
            id: "hub.hero", screen: GuideAnchorID.hubHero, anchor: GuideAnchorID.hubHero, advance: .tap,
            line: { _ in "That is you. Win fights and the ring fills with experience. When it is full, you gain a level, and more doors in the city open." }
        ),
        GuideStep(
            id: toArena, screen: GuideAnchorID.hubHero, anchor: GuideAnchorID.hubArena,
            // Its sign and the free-fights flag hang under it (Art, 2026-12-25:
            // the arena was squeezed into its square).
            holePad: EdgeInsets(top: 8, leading: 24, bottom: 96, trailing: 24),
            advance: .appears(GuideAnchorID.arenaFight),
            line: { _ in "The arena. Every fight pays gold and experience, even a lost one. Go on, tap it." }
        ),
        GuideStep(
            id: "arena.intro", speaker: .arena, screen: GuideAnchorID.arenaFight,
            scene: "guide-scene-arena", advance: .tap,
            line: { _ in "Fresh one? Good. Here they fight for gold and for a place on the board. Swipe to choose a rival." }
        ),
        GuideStep(
            id: arenaFight, speaker: .arena, screen: GuideAnchorID.arenaFight, anchor: GuideAnchorID.arenaFight,
            advance: .appears(GuideAnchorID.battleTable),
            line: { _ in "This one is free, and he is weak. Tap FIGHT." }
        ),
        GuideStep(
            id: "battle.throw", screen: GuideAnchorID.battleTable, anchor: GuideAnchorID.battleTray,
            advance: .event(.diceLanded), hint: "HOLD, SHAKE, FLICK UP", art: .dice,
            line: { _ in "Your bones. Red strikes, blue guards. Hold them, shake them and flick them up the table." }
        ),
        GuideStep(
            id: "battle.strikeLane", screen: GuideAnchorID.battleTable, anchor: GuideAnchorID.battleStrikeLane,
            advance: .tap,
            line: { _ in "This is your blow. The arrow shows where you strike, the shield shows what he covers. Same place? He blocks it." }
        ),
        GuideStep(
            id: "battle.guardLane", screen: GuideAnchorID.battleTable, anchor: GuideAnchorID.battleGuardLane,
            advance: .tap,
            line: { ctx in verdictLine(ctx, in: .en) },
            russian: { ctx in verdictLine(ctx, in: .ru) },
            voice: { ctx in verdictVoice(ctx) }
        ),
        GuideStep(
            id: "battle.reroll", screen: GuideAnchorID.battleTable, anchor: GuideAnchorID.battleReroll,
            advance: .event(.rerolled),
            line: { ctx in "Do not put up with that. REROLL throws the blue bone again for \(ctx.rerollCost) Focus. You are lucky today." },
            russian: { ctx in "Не терпи такое. REROLL бросит синюю кость ещё раз. Цена в Фокусе: \(ctx.rerollCost). Сегодня тебе везёт." },
            voice: { _ in ["Do not put up with that. REROLL throws the blue bone again for a little Focus. You are lucky today."] },
            skip: { ctx in !ctx.theyGetThrough || !ctx.canReroll }
        ),
        GuideStep(
            id: "battle.fight", screen: GuideAnchorID.battleTable, anchor: GuideAnchorID.battleFight,
            advance: .event(.fightPressed),
            line: { _ in "Happy with that? Tap FIGHT. First your blow, then his." }
        ),
        GuideStep(
            id: waitBattle, screen: GuideAnchorID.battleTable, advance: .event(.battleEnded), silent: true
        ),
        GuideStep(
            id: shopIntro, speaker: .merchant, screen: GuideAnchorID.shopScreen,
            scene: "guide-scene-merchant", mode: .soft, advance: .tap,
            line: { _ in "A new face! Everything here makes you harder to kill. The previous owners did not wear it properly. Let us see what fits your purse." }
        ),
        GuideStep(
            id: shopPick, speaker: .merchant, screen: GuideAnchorID.shopScreen, anchor: GuideAnchorID.shopPick,
            mode: .soft, advance: .appears(GuideAnchorID.shopBuy),
            line: { _ in "This is better than what you are wearing, and you can afford it. I checked. Tap it." }
        ),
        GuideStep(
            id: "shop.buy", speaker: .merchant, screen: GuideAnchorID.shopBuy, anchor: GuideAnchorID.shopBuy,
            mode: .soft, advance: .event(.itemBought), keepsAboveClear: true, art: .upgrade,
            line: { _ in "Green numbers mean you get stronger. One tap, and it is bought and on you." }
        ),
    ]

    /// The same chapter from Settings. All of it is soft (SKIP TIPS on every step,
    /// nothing blocked): the hero may have no stamina, or no wish to fight. The
    /// rival is no longer "free and weak", and nobody else leads him to the shop.
    /// Both lines here already have their recordings.
    static let chapterOneAgain: [GuideStep] = chapterOne.flatMap { original -> [GuideStep] in
        var step = original
        step.mode = .soft
        switch step.id {
        case arenaFight:
            step.line = { _ in "Pick a rival. The ring on each card is your win chance — green is safer. Free fights today show up top." }
            return [step]
        case shopIntro:
            return [
                GuideStep(
                    id: "hub.toShop", screen: GuideAnchorID.hubHero, anchor: GuideAnchorID.hubShop,
                    // Its sign hangs under it.
                    holePad: EdgeInsets(top: 8, leading: 24, bottom: 48, trailing: 24),
                    mode: .soft, advance: .appears(GuideAnchorID.shopScreen),
                    line: { _ in "Well done! Now visit the Shop and equip something useful. Even the simplest armor is better than bare skin!" }
                ),
                step,
            ]
        default:
            return [step]
        }
    }

    /// Round 1's two verdicts in words, from the server's preview.
    @MainActor
    static func verdictLine(_ ctx: GuideBattleContext, in language: GameLanguage) -> String {
        let yours: String
        switch ctx.yourOut {
        case "crit": yours = language("Your blow is a critical: \(ctx.yourDamage).", "Твой удар критический: \(ctx.yourDamage).")
        case "hit", "pierce": yours = language("Your blow lands: \(ctx.yourDamage).", "Твой удар пройдёт: \(ctx.yourDamage).")
        case "blocked": yours = language("He blocks your blow.", "Он закроется от твоего удара.")
        case "miss": yours = language("Your blow misses.", "Ты промажешь.")
        default: yours = language("These plates say what will happen.", "Эти таблички говорят, что будет.")
        }
        let theirs: String
        switch ctx.theirOut {
        case "blocked": theirs = language("You block his: he strikes where your blue bone is.", "Его удар ты отобьёшь: он бьёт туда, где стоит твоя синяя кость.")
        case "miss": theirs = language("He misses you.", "Он по тебе промажет.")
        case "crit": theirs = language("His is a critical on you: \(ctx.theirDamage).", "А тебе прилетит критический: \(ctx.theirDamage).")
        case "hit", "pierce": theirs = language("But his gets through: \(ctx.theirDamage).", "Но его удар пройдёт: \(ctx.theirDamage).")
        default: theirs = language("Nobody has struck yet.", "Пока никто не ударил.")
        }
        return "\(yours) \(theirs)"
    }

    /// The same verdicts as two recordings, without the damage numbers.
    @MainActor
    static func verdictVoice(_ ctx: GuideBattleContext) -> [String] {
        let yours: String
        switch ctx.yourOut {
        case "crit": yours = "Ha! Your blow is a critical hit."
        case "hit", "pierce": yours = "Good. Your blow lands."
        case "blocked": yours = "He blocks your blow."
        case "miss": yours = "Your blow misses."
        default: return []
        }
        switch ctx.theirOut {
        case "blocked": return [yours, "And you block his: he strikes where your blue bone is."]
        case "miss": return [yours, "And his swing misses you."]
        case "crit": return [yours, "But his hits you hard. A critical."]
        case "hit", "pierce": return [yours, "But his gets through to you."]
        default: return [yours]
        }
    }
}
