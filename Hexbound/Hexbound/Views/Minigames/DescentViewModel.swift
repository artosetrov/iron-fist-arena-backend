import SwiftUI

/// A number or word that floats up from the enemy, the hero bar or the scene.
struct DescentFloater: Identifiable, Equatable {
    enum Anchor: Equatable { case enemy, hero, scene }
    enum Tone: Equatable { case damage, crit, hurt, heal, info }

    let id = UUID()
    let anchor: Anchor
    let text: String
    let tone: Tone
    /// -1...1, spreads simultaneous numbers sideways.
    let jitter: CGFloat
}

/// The hero's walk across the depth's map after "Take this path" (`DescentWalkOverlay`):
/// the map opens, the figure walks the route to the chosen room with the trail
/// inking in behind it, and the room appears once the walk is over and the
/// server has answered. A tap skips the walk.
struct DescentWalk: Equatable {
    /// The map as it was when the hero set off.
    let map: DescentMap
    /// The room the hero leaves; nil at the depth's entrance.
    let from: String?
    let to: String
    /// The room's name when it is known ("Monster"); nil for a dark passage.
    let destination: String?
    /// What the passage sounded like ("Claws scrape on stone.").
    let cue: String
    let started: Date
    /// Along the route; 0 with Reduce Motion (the figure is simply there).
    let duration: TimeInterval
    var skipped = false
    /// The server answered: the room is in, and the map shows it for a beat before it closes.
    var arrived = false
    /// Previews only: a fixed point along the route.
    var pinned: Double?

    /// The map fades in before the figure sets off.
    static let lead: TimeInterval = 0.25
    static let walkDuration: TimeInterval = 1.1
    /// Hops of the figure along the route, one footstep each.
    static let steps = 3

    /// 0…1 along the route at `date`.
    func progress(at date: Date) -> Double {
        if let pinned { return pinned }
        if skipped || arrived || duration <= 0 { return 1 }
        return min(max((date.timeIntervalSince(started) - Self.lead) / duration, 0), 1)
    }

    /// When the figure reaches the room — the walk alone, not the server.
    var endsAt: Date { started.addingTimeInterval(Self.lead + duration) }
}

/// Dungeon Rush v2 "The Descent".
///
/// The server owns the run: this view model sends one action at a time with the
/// run's `seq`, swaps in the snapshot it gets back and plays the `fx` beats
/// (numbers, shakes, coin rain). It never predicts an outcome.
@MainActor @Observable
final class DescentViewModel {
    enum Phase: Equatable {
        case loading
        case intro
        case playing
        case failed(String)
    }

    private let appState: AppState
    private let service: DescentService
    private let cache: GameDataCache?

    // MARK: State

    var phase: Phase = .loading
    var snapshot: DescentSnapshot?
    var staminaCost = 30
    var isBusy = false
    /// The action on its way to the server: its button or card stays lit while
    /// the others grey out (`DescentRunActions`, the depth-cleared cards).
    private(set) var pendingAction: DescentAction?
    var isStarting = false
    /// A fight round (strike, brace, potion) is on its way to the server — the dice tumble meanwhile.
    private(set) var isRollingRound = false

    /// Passage picked at a fork (client-side until "Take this path").
    var selectedNodeId: String?

    var autoFight = false
    /// Why auto-fight stopped, shown under the combat verdict.
    var autoNotice: String?

    var showMap = false
    var showBag = false
    var showAbandonConfirm = false
    /// The hero walking the map to the room just chosen (`DescentWalkOverlay`).
    var walk: DescentWalk?

    // MARK: FX beats (the views animate on token changes)

    var floaters: [DescentFloater] = []
    var shakeToken = 0
    var hurtFlashToken = 0
    var critFlashToken = 0
    var enemyHitToken = 0
    var coinRainToken = 0
    var coinRainCount = 0
    var revealToken = 0
    var revealedNodeId: String?
    var chestOpenToken = 0
    var banner: String?
    var bannerToken = 0

    /// The answer is held back until the scene has played this out (a dive through a door, an arm in a wall).
    @ObservationIgnored private var landsAt: Date?
    /// Pictures only (`DescentPreviewView`): nothing is sent.
    @ObservationIgnored var isPreview = false

    @ObservationIgnored private var autoTask: Task<Void, Never>?
    @ObservationIgnored private var duelTask: Task<Void, Never>?
    @ObservationIgnored private var bannerTask: Task<Void, Never>?
    @ObservationIgnored private var footstepTask: Task<Void, Never>?

    init(appState: AppState, cache: GameDataCache?) {
        self.appState = appState
        self.service = DescentService(appState: appState)
        self.cache = cache
    }

    // MARK: Derived

    var screen: DescentScreenKind { snapshot?.screenKind ?? .unknown }

    var selectedOption: DescentForkOption? {
        guard let id = selectedNodeId else { return nil }
        return snapshot?.fork?.options.first { $0.id == id }
    }

    /// The HUD flask works outside fights (inside a fight it is the Potion button).
    var canDrink: Bool {
        guard let s = snapshot, !isBusy else { return false }
        let k = s.screenKind
        return k != .combat && k != .result && s.hero.potions > 0 && s.hero.hp < s.hero.maxHp
    }

    var characterStamina: Int { appState.currentCharacter?.currentStamina ?? 0 }

    // MARK: - Lifecycle

    /// Screen appeared: fetch the active run (resume) or show the intro.
    /// Skipped mid-request, and while a finished run's result is on screen.
    func load() async {
        // Back from a duel on the dice board: the run already took it back.
        if let settled = appState.pendingDescentResult {
            appState.pendingDescentResult = nil
            apply(settled.view, playFx: true)
            applyRewards(settled)
            phase = .playing
            return
        }
        guard !isBusy, snapshot?.isOver != true else { return }
        await refresh()
    }

    // MARK: - The duel

    /// Every fight in the game is fought on the same dice board (Art,
    /// 2026-12-19: "one interface for every fight"). The run's foe goes to
    /// the battle screen as a `descent` match; the result comes back through
    /// `appState.pendingDescentResult` (see `load()`).
    func openDuel() {
        guard let s = snapshot, s.screenKind == .combat, let c = s.combat, !isBusy,
              let hero = appState.currentCharacter else { return }
        duelTask?.cancel()
        appState.pendingDescentResult = nil
        appState.mainPath.append(AppRoute.interactiveBattle(
            characterId: hero.id,
            opponentId: "descent_\(c.key)",
            attackerMaxHp: s.hero.maxHp,
            defenderMaxHp: c.maxHp,
            opponentType: .descent,
            dungeonRunId: s.runId,
            rival: DuelRivalHint(name: c.name, level: c.level, characterClass: .warrior, avatar: c.art),
            attackerHp: s.hero.hp,
            defenderHp: c.hp
        ))
    }

    /// The guardian's entrance on screen (`DescentGuardianIntro`), before its duel.
    struct GuardianIntro: Equatable {
        let key: String
        let name: String
        let depthKey: String
        let depthName: String
    }
    var guardianIntro: GuardianIntro?

    /// The entrance played out (or was tapped away): onto the dice board.
    func finishGuardianIntro() {
        guard guardianIntro != nil else { return }
        duelTask?.cancel()
        openDuel()
        // Leave it over the screen while the battle slides in.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.6))
            self?.guardianIntro = nil
        }
    }

    /// A fight was just entered: let the foe stand on the scene for a beat,
    /// then step onto the dice board. A guardian makes its entrance first.
    private func openDuelSoon() {
        if let s = snapshot, let c = s.combat, c.isBoss {
            duelTask?.cancel()
            guardianIntro = GuardianIntro(key: s.guardian, name: c.name, depthKey: s.depthKey, depthName: s.depthName)
            return
        }
        duelTask?.cancel()
        // The panel says "Low health — drink before you fight": let the hero do it.
        // A mimic bites and used to open the duel a second later (QA 2026-12-24).
        if let hero = snapshot?.hero, hero.isLow, hero.potions > 0 { return }
        duelTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled else { return }
            self?.openDuel()
        }
    }

    private func refresh() async {
        if snapshot == nil { phase = .loading }
        switch await service.state() {
        case .success(let res):
            staminaCost = res.staminaCost
            if res.active, let view = res.view {
                apply(view, playFx: false)
                phase = .playing
            } else {
                snapshot = nil
                phase = .intro
            }
        case .failure(let failure):
            if snapshot == nil { phase = .failed(failure.message) }
        }
    }

    func start() async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        switch await service.start() {
        case .success(let res):
            if let stamina = res.currentStamina {
                appState.currentCharacter?.currentStamina = stamina
            }
            FaceDoorStore.shared.spendFreeDescent()
            resetFx()
            apply(res.view, playFx: false)
            phase = .playing
            SFXManager.shared.play(.dungeonEnter)
            HapticManager.medium()
        case .failure(.noStamina(_)):
            CharacterService.showOutOfStamina(appState: appState)
        case .failure(.doorShut(_)):
            // The quest could not be loaded before: now the screen shows the door.
            await FaceDoorStore.shared.load(for: appState.currentCharacter)
        case .failure(let failure):
            appState.showToast(
                tr("Could not start the descent", "Спуск не начался"),
                subtitle: failure.message,
                type: .error,
                actionLabel: tr("Retry", "Ещё раз")
            ) { [weak self] in
                Task { await self?.start() }
            }
        }
    }

    func onDisappear() {
        stopAuto()
        duelTask?.cancel()
        bannerTask?.cancel()
        footstepTask?.cancel()
    }

    // MARK: - Player actions

    func perform(_ action: DescentAction) {
        guard !isBusy, snapshot != nil, !isPreview else { return }
        if action != .strike { autoNotice = nil }
        isBusy = true
        pendingAction = action
        Task { await send(action) }
    }

    /// A living room's action: the result lands when the scene has shown the move.
    func perform(_ action: DescentAction, landing seconds: TimeInterval) {
        guard !isBusy else { return }
        landsAt = .now.addingTimeInterval(seconds)
        perform(action)
    }

    private func landed() async {
        guard let at = landsAt else { return }
        landsAt = nil
        let left = at.timeIntervalSinceNow
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
    }

    func select(_ option: DescentForkOption) {
        guard selectedNodeId != option.id else { return }
        selectedNodeId = option.id
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    /// "Take this path": the map opens and the hero walks there (`walk`) while the
    /// move goes to the server.
    func enterSelected() {
        guard let option = selectedOption, let s = snapshot, !isBusy else { return }
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        walk = DescentWalk(
            map: s.map,
            from: s.map.rows.joined().first(where: { $0.current })?.id,
            to: option.id,
            destination: option.known ? option.typeName : nil,
            cue: option.cue,
            started: .now,
            duration: reduceMotion ? 0 : DescentWalk.walkDuration
        )
        SFXManager.shared.play(.scrollUnfurl)
        if !reduceMotion { playFootsteps() }
        perform(.move(nodeId: option.id))
    }

    /// A tap on the map: the figure is there at once.
    func skipWalk() {
        guard var w = walk, !w.skipped, !w.arrived else { return }
        w.skipped = true
        walk = w
        footstepTask?.cancel()
    }

    func toggleAuto() {
        autoFight.toggle()
        autoNotice = nil
        // The AUTO button's style already clicks (as on the arena).
        HapticManager.selection()
        if autoFight { runAuto() } else { stopAuto() }
    }

    func confirmAbandon() {
        showAbandonConfirm = false
        showBag = false
        perform(.abandon)
    }

    // MARK: - Network round trip

    private func send(_ action: DescentAction) async {
        isRollingRound = action == .strike || action == .brace || action == .potion
        defer {
            isBusy = false
            pendingAction = nil
            isRollingRound = false
        }
        guard let snap = snapshot else { return }
        switch await service.act(runId: snap.runId, seq: snap.seq, action: action) {
        case .success(let res):
            await finishWalk()
            await landed()
            apply(res.view, playFx: true)
            applyRewards(res)
            await arrive()
        case .failure(.stale(let view)):
            endWalk()
            if let view {
                apply(view, playFx: false)
            } else {
                await refresh()
            }
        case .failure(.runOver(let message)):
            endWalk()
            stopAuto()
            snapshot = nil
            phase = .intro
            appState.showToast(message, type: .info)
        case .failure(let failure):
            endWalk()
            stopAuto()
            SFXManager.shared.play(.uiError)
            appState.showToast(
                failure.message,
                type: .error,
                actionLabel: tr("Retry", "Ещё раз")
            ) { [weak self] in
                self?.perform(action)
            }
        }
    }

    // MARK: - The walk

    /// Holds the room back until the figure has reached it (or the walk was
    /// skipped), so the room's sounds start as the map shows the arrival.
    private func finishWalk() async {
        while let w = walk, !w.skipped, !w.arrived, w.pinned == nil {
            let left = w.endsAt.timeIntervalSinceNow
            if left <= 0 { break }
            try? await Task.sleep(for: .milliseconds(Int(min(left, 0.05) * 1000) + 1))
        }
    }

    /// The room is in: the map shows it for a beat — its token, the trail
    /// up to it — then closes.
    private func arrive() async {
        guard var w = walk else { return }
        w.arrived = true
        walk = w
        footstepTask?.cancel()
        try? await Task.sleep(for: .milliseconds(w.skipped ? 150 : 600))
        walk = nil
    }

    /// The move failed: the map closes on the fork.
    private func endWalk() {
        footstepTask?.cancel()
        walk = nil
    }

    /// One footstep per hop of the figure.
    private func playFootsteps() {
        footstepTask?.cancel()
        footstepTask = Task { [weak self] in
            let step = DescentWalk.walkDuration / Double(DescentWalk.steps)
            try? await Task.sleep(for: .seconds(DescentWalk.lead + step / 2))
            for _ in 0..<DescentWalk.steps {
                guard !Task.isCancelled, let w = self?.walk, !w.skipped, !w.arrived else { return }
                SFXManager.shared.play(.footstepStone)
                try? await Task.sleep(for: .seconds(step))
            }
        }
    }

    private func applyRewards(_ res: DescentActResponse) {
        if let sync = res.character {
            let before = appState.currentCharacter?.level
            appState.applyAuthoritativeRewardState(
                gold: sync.gold,
                xp: sync.xp,
                leveledUp: sync.leveledUp,
                newLevel: sync.newLevel,
                statPointsAwarded: sync.statPointsAwarded,
                passivePointsAwarded: sync.passivePointsAwarded,
                previousLevel: before
            )
        }
        appState.announceHalls(res.hallsWon)
        if !res.granted.items.isEmpty {
            appState.cachedInventory = nil
        }
        if res.granted.gold > 0, res.view.screenKind == .camp {
            appState.showToast(
                tr("Loot stashed", "Добыча спрятана"),
                subtitle: tr("\(res.granted.gold) gold is safe at the camp", "\(res.granted.gold) золота в безопасности у костра"),
                type: .reward
            )
        }
        if res.ended {
            stopAuto()
            Task { [weak self] in await self?.appState.reloadCharacter() }
        }
    }

    // MARK: - Applying a snapshot

    private func apply(_ view: DescentSnapshot, playFx: Bool) {
        let previous = snapshot
        snapshot = view

        // Keep the fork pick only while it is still one of the passages.
        if let fork = view.fork {
            if let id = selectedNodeId, !fork.options.contains(where: { $0.id == id }) {
                selectedNodeId = nil
            }
            if selectedNodeId == nil, fork.options.count == 1 {
                selectedNodeId = fork.options.first?.id
            }
            if let revealed = fork.options.first(where: { $0.revealed }) {
                selectedNodeId = revealed.id
            }
        } else {
            selectedNodeId = nil
        }

        if view.screenKind != .combat {
            stopAuto()
        }
        if playFx {
            playScreenChange(from: previous, to: view)
            play(view.fx, in: view)
        }
        if playFx, previous?.screenKind != .combat, view.screenKind == .combat {
            openDuelSoon()
        }
    }

    private func playScreenChange(from old: DescentSnapshot?, to new: DescentSnapshot) {
        guard old?.screen != new.screen || old?.depth != new.depth else { return }
        switch new.screenKind {
        case .depthCard:
            SFXManager.shared.play(.dungeonEnter)
        case .fork:
            if new.fork?.isBossGate == true {
                SFXManager.shared.play(.chainRattle)
            } else {
                SFXManager.shared.play(.footstepStone)
            }
        case .combat:
            if new.combat?.isBoss == true {
                SFXManager.shared.play(.dungeonBossAppear)
                HapticManager.heavy()
            } else if new.combat?.isElite == true {
                SFXManager.shared.play(.creatureGrowl)
                HapticManager.medium()
            } else {
                SFXManager.shared.play(.battleStart)
            }
        case .camp:
            SFXManager.shared.play(.torchIgnite)
        case .merchant:
            SFXManager.shared.play(.merchantGreet)
        case .event:
            SFXManager.shared.play(.magicShimmer)
        case .depthClear:
            SFXManager.shared.play(.dungeonFloorComplete)
        case .result:
            switch new.result?.outcome ?? "" {
            case "victory":
                SFXManager.shared.play(.battleVictory)
                HapticManager.victory()
            case "escaped":
                SFXManager.shared.play(.uiRewardClaim)
                HapticManager.success()
            default:
                SFXManager.shared.play(.battleDefeat)
                HapticManager.defeat()
            }
        default:
            break
        }
    }

    private func play(_ beats: [DescentFx], in view: DescentSnapshot) {
        var spread: CGFloat = -0.6
        for fx in beats {
            switch (fx.target, fx.kind) {
            case ("enemy", "dmg"):
                enemyHitToken += 1
                addFloater(.enemy, "\(fx.value ?? 0)", .damage, spread)
                SFXManager.shared.play(.hitPhysical)
                HapticManager.light()
            case ("enemy", "crit"):
                enemyHitToken += 1
                addFloater(.enemy, "\(fx.value ?? 0)!", .crit, spread)
                SFXManager.shared.play(.hitCritical)
                HapticManager.heavy()
                critFlashToken += 1
                shakeToken += 1
            case ("enemy", "heal"):
                addFloater(.enemy, "+\(fx.value ?? 0)", .heal, spread)
            case ("enemy", "info"):
                addFloater(.enemy, fx.text ?? "", .info, spread)
                SFXManager.shared.play(fx.text == tr("Dodged", "Уклон") ? .combatDodge : .combatBlock)
            case ("hero", "hurt"):
                addFloater(.hero, "−\(fx.value ?? 0)", .hurt, spread)
                hurtFlashToken += 1
                shakeToken += 1
                HapticManager.medium()
            case ("hero", "heal"):
                addFloater(.hero, "+\(fx.value ?? 0)", .heal, spread)
                SFXManager.shared.play(.potionUse)
            case ("hero", "info"):
                addFloater(.hero, fx.text ?? "", .info, spread)
                SFXManager.shared.play(.combatShield)
            case ("enemy", "slain"):
                SFXManager.shared.play(.combatDeath)
                HapticManager.success()
                showBanner(view.screenKind == .relic ? tr("Guardian slain", "Страж убит") : tr("Slain", "Убит"))
            case ("scene", "coins"):
                coinRainCount = max(8, min(40, fx.value ?? 16))
                coinRainToken += 1
                SFXManager.shared.play(.coinDrop)
                HapticManager.coinCascade(count: 4)
            case ("scene", "reveal"):
                revealedNodeId = view.fork?.options.first(where: { $0.revealed })?.id
                revealToken += 1
                SFXManager.shared.play(.torchIgnite)
                HapticManager.light()
            case ("scene", "chest_open"):
                chestOpenToken += 1
                SFXManager.shared.play(.chestOpen)
                HapticManager.medium()
            case ("scene", "feed"):
                addFloater(.scene, tr("The guardian heard that", "Страж это слышал"), .hurt, 0)
                SFXManager.shared.play(.teethClatter)
                shakeToken += 1
                HapticManager.heavy()
            case ("scene", "bite"), ("scene", "wake"):
                SFXManager.shared.play(.creatureGrowl)
                HapticManager.heavy()
            case ("scene", "mimic"):
                shakeToken += 1
                hurtFlashToken += 1
                SFXManager.shared.play(.creatureGrowl)
                HapticManager.heavy()
            default:
                break
            }
            spread += 0.6
            if spread > 0.6 { spread = -0.6 }
        }
    }

    private func addFloater(_ anchor: DescentFloater.Anchor, _ text: String, _ tone: DescentFloater.Tone, _ jitter: CGFloat) {
        guard !text.isEmpty else { return }
        let floater = DescentFloater(anchor: anchor, text: text, tone: tone, jitter: jitter)
        floaters.append(floater)
        if floaters.count > 5 { floaters.removeFirst(floaters.count - 5) }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1250))
            self?.floaters.removeAll { $0.id == floater.id }
        }
    }

    private func showBanner(_ text: String) {
        banner = text
        bannerToken += 1
        bannerTask?.cancel()
        bannerTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1700))
            guard !Task.isCancelled else { return }
            self?.banner = nil
        }
    }

    private func resetFx() {
        floaters = []
        banner = nil
        autoFight = false
        autoNotice = nil
        selectedNodeId = nil
    }

    // MARK: - Auto-fight

    private func runAuto() {
        autoTask?.cancel()
        autoTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.autoFight else { return }
                guard let snap = self.snapshot, snap.screenKind == .combat, let combat = snap.combat else {
                    self.autoFight = false
                    return
                }
                if combat.windup {
                    self.pauseAuto(tr("Auto-fight paused: a crushing blow is coming. Brace or strike?", "Автобой на паузе: летит тяжёлый удар. Закрыться или бить?"))
                    return
                }
                if snap.hero.isLow, snap.hero.potions > 0 {
                    self.pauseAuto(tr("Auto-fight paused: your health is low.", "Автобой на паузе: мало здоровья."))
                    return
                }
                if !self.isBusy {
                    self.isBusy = true
                    await self.send(.strike)
                }
                try? await Task.sleep(for: .milliseconds(650))
            }
        }
    }

    private func pauseAuto(_ notice: String) {
        autoFight = false
        autoNotice = notice
        autoTask = nil
        HapticManager.warning()
    }

    private func stopAuto() {
        autoTask?.cancel()
        autoTask = nil
        autoFight = false
    }
}
