//
//  LiveDuelHall.swift
//  Hexbound
//
//  The hall of a live duel (docs/06_game_systems/LIVE_DUELS.md, *The hall*; Art,
//  2026-12-29, on the prototype "Skargath: ожидание живого соперника"): where a
//  fighter waits for a living rival, and where the two stand before the fight.
//
//    waiting     a cellar, my piece on its stone, the rival's shadow on his, a fuse
//    he comes    something knocks, the wall bursts, He Who Remembers looks in,
//                chokes and spits the rival onto his stone
//    Ready       each says it and lights his torch; the fight begins when both have
//    silence     whoever keeps silent is taken: he goes back into the mouth and
//                his shadow stands on his stone
//    3, 2, 1     and the hall goes: the duel's own curtain is behind it, and parts
//
//  The hall lies over the duel's shut curtain (`DiceBattleView`), in place of the
//  wait panel it replaced. It decides nothing: `DiceBattleViewModel` says who is
//  awaited, what stage the hall is at and who is ready, from the server's answers;
//  this view shows it and plays the scenes. The painting is `LiveHallStage`.
//

import SwiftUI

// MARK: - Fitting the stage to a phone

/// The stage is drawn for 402 x 874 points and scaled whole to the screen's
/// height; the words and the buttons are laid over it in real points.
private struct HallFit {
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat
    let scale: CGFloat
    let origin: CGPoint

    init(size: CGSize, top: CGFloat, bottom: CGFloat) {
        self.size = size
        self.top = top
        self.bottom = bottom
        let stage = LiveHallLayout.size
        scale = max(0.1, min(size.width / stage.width, size.height / stage.height))
        origin = CGPoint(x: (size.width - stage.width * scale) / 2, y: (size.height - stage.height * scale) / 2)
    }

    /// A point of the stage, on the screen.
    func point(x: CGFloat, y: CGFloat) -> CGPoint {
        CGPoint(x: origin.x + x * scale, y: origin.y + y * scale)
    }
}

private struct HallWords: Equatable {
    let title: String
    let line: String
}

// MARK: - The shake

private struct HallJolt: Equatable {
    var id = 0
    var power: CGFloat = 0
}

/// The cellar shakes with a blow on the wall. Offsets only (`DuelScreenShake`'s pattern).
private struct HallShake: ViewModifier {
    let jolt: HallJolt

    func body(content: Content) -> some View {
        let a = jolt.power
        content.keyframeAnimator(initialValue: CGSize.zero, trigger: jolt.id) { view, off in
            view.offset(off)
        } keyframes: { _ in
            KeyframeTrack(\.width) {
                CubicKeyframe(a, duration: 0.04)
                CubicKeyframe(-a * 0.8, duration: 0.06)
                CubicKeyframe(a * 0.55, duration: 0.07)
                CubicKeyframe(-a * 0.3, duration: 0.08)
                CubicKeyframe(0, duration: 0.1)
            }
            KeyframeTrack(\.height) {
                CubicKeyframe(-a * 0.6, duration: 0.04)
                CubicKeyframe(a * 0.5, duration: 0.06)
                CubicKeyframe(-a * 0.3, duration: 0.07)
                CubicKeyframe(0, duration: 0.18)
            }
        }
    }
}

// MARK: - The hall

struct LiveDuelHall: View {
    let vm: DiceBattleViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var art: LiveHallArt?
    @State private var look = LiveHallLook()
    @State private var fx = LiveHallFX()
    /// What the scene itself says while it plays; nil = what the wait says.
    @State private var told: HallWords?
    @State private var jolt = HallJolt()
    /// The scene that is playing (the wall, the taking), the titan's idle life,
    /// and the moment the canvas of flying things may stop.
    @State private var scene: Task<Void, Never>?
    @State private var idle: Task<Void, Never>?
    @State private var calm: Task<Void, Never>?
    @State private var airUntil = Date.distantPast
    /// How long the Ready fuse was when it first showed: the wall takes some of the hall's time.
    @State private var readySpan: Double?
    @State private var ducks = false

    private typealias Plan = LiveHallLayout

    /// Pictures only (`DuelPreviewView`): a scene stands still once it has played this
    /// many seconds, so that a slow runner photographs the moment it was sent for.
    static var previewHoldsAt: Double?

    var body: some View {
        // Insets from a reader that keeps the safe area; the hall itself ignores it.
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let fit = HallFit(
                size: CGSize(width: outer.size.width + insets.leading + insets.trailing,
                             height: outer.size.height + insets.top + insets.bottom),
                top: insets.top, bottom: insets.bottom
            )
            ZStack(alignment: .topLeading) {
                // Swallows what is meant for the table behind. A tap hurries the wall.
                DarkFantasyTheme.bgAbyss
                    .contentShape(Rectangle())
                    .onTapGesture { vm.skipBreakIn() }
                    .accessibilityHidden(true)
                if let art {
                    LiveHallStage(art: art, look: look, fx: fx)
                        .scaleEffect(fit.scale, anchor: .topLeading)
                        .frame(width: Plan.size.width * fit.scale, height: Plan.size.height * fit.scale,
                               alignment: .topLeading)
                        .offset(x: fit.origin.x, y: fit.origin.y)
                        .modifier(HallShake(jolt: jolt))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                    // The names stand on the stones: not before there are stones.
                    signs(fit)
                        .transition(.opacity)
                }
                if let count = vm.hallCount {
                    RoundCountdown(seconds: count)
                        .frame(width: fit.size.width, height: fit.size.height)
                }
                words(fit)
                dock(fit)
            }
            .frame(width: fit.size.width, height: fit.size.height, alignment: .topLeading)
            .clipped()
            .ignoresSafeArea()
        }
        .background(DarkFantasyTheme.bgAbyss.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .task {
            guard art == nil else { return }
            let made = await Task.detached(priority: .userInitiated) { LiveHallArt() }.value
            withAnimation(.easeOut(duration: MotionConstants.fast)) { art = made }
        }
        .onAppear { arrive() }
        .onDisappear { depart() }
        .onChange(of: vm.hallStage) { _, stage in stageChanged(to: stage) }
        .onChange(of: vm.hallReady) { _, _ in torchesChanged() }
        .onChange(of: vm.hallRivalReady) { _, _ in torchesChanged() }
    }

    // MARK: Words

    private var myName: String { vm.attackerProfile?.name ?? tr("You", "Ты") }

    /// What stands over the hall when no scene is speaking.
    private var waitWords: HallWords {
        let name = vm.enemyName
        if vm.callAnswered {
            return HallWords(title: tr("\(name) Takes It Up", "\(name) принимает вызов"), line: tr("They are coming down to the hall.", "Спускается в зал."))
        }
        switch vm.liveWait {
        case .answer?:
            return HallWords(title: tr("Calling \(name)", "Зовём \(name)"),
                             line: tr("Your call rings on their screen. If they take it up, you both fight live.", "Твой вызов звенит у соперника на экране. Примет, и будете драться вживую."))
        case .rival?:
            return HallWords(title: tr("Waiting for \(name)", "Ждём \(name)"),
                             line: tr("They are in the city. If they don't come down, their shadow fights for them.", "Соперник в городе. Не спустится, и за него будет драться тень."))
        case nil:
            break
        }
        switch vm.hallStage {
        case .breaking?:
            return HallWords(title: tr("Something Knocks", "Что-то стучит"), line: tr("It is behind the wall.", "Оно за стеной."))
        case .gathered?:
            return gatheredWords
        case .taken?:
            return takenWords
        case .counting?:
            return HallWords(title: tr("To the Table", "К столу"),
                             line: vm.hallRivalTaken ? tr("You fight \(name)'s shadow.", "Ты дерёшься с тенью \(name).") : tr("You fight \(name), live.", "Ты дерёшься с \(name), вживую."))
        case nil:
            return HallWords(title: "", line: "")
        }
    }

    private var gatheredWords: HallWords {
        let name = vm.enemyName
        switch (vm.hallReady, vm.hallRivalReady) {
        case (false, false):
            return HallWords(title: tr("\(name) Is Here", "\(name) здесь"),
                             line: tr("Say Ready. Whoever keeps silent is taken, and their shadow fights.", "Скажи «Готов». Кто молчит, того забирают, и дерётся его тень."))
        case (true, false):
            return HallWords(title: tr("You Are Ready", "Твоё слово сказано"), line: tr("\(name) has not said it yet.", "\(name) пока молчит."))
        case (false, true):
            return HallWords(title: tr("\(name) Is Ready", "\(name): «Готов»"), line: tr("Say Ready, or He Who Remembers takes you.", "Скажи «Готов», или Помнящий заберёт тебя."))
        case (true, true):
            return HallWords(title: tr("Both Ready", "Оба готовы"), line: "")
        }
    }

    private var takenWords: HallWords {
        let name = vm.enemyName
        let why = vm.live?.shadow == "left" ? tr("They turned to leave.", "Соперник повернул к выходу.") : tr("They never said Ready.", "Соперник так и не сказал «Готов».")
        return HallWords(title: tr("\(name) Is Taken", "Помнящий забрал \(name)"), line: tr("\(why) Their shadow stays to fight.", "\(why) Драться остаётся тень."))
    }

    private func words(_ fit: HallFit) -> some View {
        let said = told ?? waitWords
        return VStack(spacing: LayoutConstants.spaceXS) {
            Text(said.title)
                .font(DarkFantasyTheme.gateTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(said.line)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 3, y: 1)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, fit.top + LayoutConstants.spaceSM)
        .frame(width: fit.size.width, height: fit.size.height, alignment: .top)
        .allowsHitTesting(false)
        .animation(.easeOut(duration: MotionConstants.fast), value: said)
        .accessibilityElement(children: .combine)
    }

    // MARK: Names and Ready

    /// A name on the front of each stone, and READY over the head of whoever has said it.
    private func signs(_ fit: HallFit) -> some View {
        let mine = fit.point(x: Plan.myStone.x, y: Plan.stoneFace)
        let theirs = fit.point(x: Plan.rivalStone.x, y: Plan.stoneFace)
        let overHead = Plan.myStone.y - Plan.figure.height / 2 - 18
        // A name may be as wide as its stone's side of the screen, and shrinks before it is cut.
        let widest = max(60, 2 * (mine.x - 6))
        let inHall = vm.hallStage == .gathered || vm.hallStage == .counting
        return ZStack(alignment: .topLeading) {
            ForgedTag(text: myName,
                      ink: vm.hallReady ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary,
                      widest: widest)
                .position(mine)
            ForgedTag(text: vm.enemyName,
                      ink: vm.hallRivalReady ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary,
                      widest: widest)
                .position(theirs)
            if inHall, vm.hallReady {
                ForgedTag(text: tr("READY", "ГОТОВ"), ink: DarkFantasyTheme.goldBright, dot: DarkFantasyTheme.glowEmber)
                    .position(fit.point(x: Plan.myStone.x, y: overHead))
                    .transition(.opacity)
            }
            if inHall, vm.hallRivalReady {
                ForgedTag(text: tr("READY", "ГОТОВ"), ink: DarkFantasyTheme.goldBright, dot: DarkFantasyTheme.glowEmber)
                    .position(fit.point(x: Plan.rivalStone.x, y: overHead))
                    .transition(.opacity)
            }
        }
        .frame(width: fit.size.width, height: fit.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .animation(.easeOut(duration: MotionConstants.fast), value: vm.hallReady)
        .animation(.easeOut(duration: MotionConstants.fast), value: vm.hallRivalReady)
        // VoiceOver hears who is ready from the model's own announcements.
        .accessibilityHidden(true)
    }

    // MARK: The fuse and the one button

    private func dock(_ fit: HallFit) -> some View {
        VStack(spacing: LayoutConstants.spaceSM + LayoutConstants.space2XS) {
            clock
                .frame(height: 28)
            button
                .frame(height: LayoutConstants.buttonHeightLG)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, fit.bottom > 0 ? fit.bottom + LayoutConstants.spaceSM : LayoutConstants.spaceMS)
        .frame(width: fit.size.width, height: fit.size.height, alignment: .bottom)
    }

    @ViewBuilder
    private var clock: some View {
        if vm.liveWait != nil, let ends = vm.liveWaitEnds {
            LiveFuse(ends: ends, span: vm.liveWaitSpan)
        } else if vm.hallStage == .gathered, let ends = vm.hallEnds {
            LiveFuse(ends: ends, span: readySpan ?? 20)
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private var button: some View {
        if vm.callAnswered {
            Color.clear
        } else if vm.liveWait == .answer {
            Button(tr("Stop Waiting", "Не ждать")) { vm.stopCalling() }
                .buttonStyle(.secondary)
                .accessibilityHint("The challenge stays in their mail for 24 hours")
        } else if vm.liveWait == .rival {
            Button(tr("Fight the Shadow Now", "Драться с тенью сейчас")) { vm.fightTheShadow() }
                .buttonStyle(.secondary)
                .accessibilityHint("Stops waiting. Their shadow takes the stone.")
        } else if vm.hallStage == .breaking {
            Button(tr("Skip", "Пропустить")) { vm.skipBreakIn() }
                .buttonStyle(.ghost)
        } else if vm.hallStage == .gathered {
            Button(vm.hallReady ? tr("You Are Ready", "Твоё слово сказано") : tr("Ready", "Готов")) { vm.sayReady() }
                .buttonStyle(.primary(enabled: !vm.hallReady))
                .disabled(vm.hallReady)
                .accessibilityHint("The fight begins when both have said it")
        } else {
            Color.clear
        }
    }

    // MARK: - Coming and going

    private static func figurine(_ fighter: FighterProfile?) -> String {
        guard let fighter else { return Character.plainFigurine }
        return "figurine-\(fighter.race.rawValue)-\(fighter.characterClass.rawValue)"
    }

    private func arrive() {
        settle(animated: false)
        SFXManager.shared.preloadData([.wallKnock, .wallSmash, .wallRoar, .wallSpit])
        if vm.hallStage == .gathered { markReadySpan() }
        if vm.hallStage == .breaking {
            scene = Task { @MainActor in await breakIn() }
        }
        idle = Task { @MainActor in await idleLife() }
    }

    private func depart() {
        scene?.cancel()
        idle?.cancel()
        calm?.cancel()
        duck(false)
    }

    private func stageChanged(to stage: DiceBattleViewModel.HallStage?) {
        switch stage {
        case .breaking?:
            scene?.cancel()
            scene = Task { @MainActor in await breakIn() }
        case .taken?:
            scene?.cancel()
            scene = Task { @MainActor in await takeRival() }
        case .gathered?, .counting?:
            // The wall is down, or was hurried down: the hall as it stands.
            scene?.cancel()
            scene = nil
            told = nil
            duck(false)
            if stage == .gathered { markReadySpan() }
            settle(animated: true)
        case nil:
            break
        }
    }

    private func markReadySpan() {
        guard readySpan == nil, let ends = vm.hallEnds else { return }
        readySpan = max(1, ends.timeIntervalSinceNow)
    }

    private func torchesChanged() {
        guard vm.hallStage == .gathered else { return }
        settle(animated: true)
    }

    /// How much of the titan the torches show.
    private static func light(_ look: LiveHallLook) -> Double {
        0.35 + (look.leftTorch ? 0.3 : 0) + (look.rightTorch ? 0.3 : 0)
    }

    /// The hall as it stands at this stage when no scene is playing.
    private func settle(animated: Bool) {
        var next = look
        next.mine = Self.figurine(vm.attackerProfile)
        next.rival = Self.figurine(vm.defenderProfile)
        switch vm.hallStage {
        case nil:
            // Somebody is awaited: the wall is whole and his shadow keeps his stone.
            next.broken = false
            next.eyesOpen = 0
            next.fingers = 0
            next.near = 0
            next.gaze = .zero
            next.rivalOnStone = .shadow
            next.facing = false
            next.goo = 0
            next.leftTorch = false
            next.rightTorch = false
        case .gathered?, .counting?:
            let isTaken = vm.hallRivalTaken
            next.broken = true
            next.eyesOpen = 3
            next.blink = nil
            next.fingers = 4
            next.near = 0
            // The blood still runs off him if he has just landed; not if the wall was hurried.
            if next.rivalOnStone != .standing || isTaken { next.goo = 0 }
            next.rivalOnStone = isTaken ? .shadow : .standing
            next.facing = true
            next.leftTorch = vm.hallReady
            next.rightTorch = vm.hallRivalReady && !isTaken
        case .breaking?, .taken?:
            // The scene's own.
            break
        }
        next.lit = next.broken ? Self.light(next) : 0
        if animated {
            withAnimation(.easeOut(duration: 0.45)) { look = next }
        } else {
            look = next
        }
    }

    // MARK: - What the scenes are made of

    /// Waits for the scene's next beat, `beat` seconds after its `start`.
    /// False: the scene was called off.
    private func reach(_ beat: Double, since start: Date) async -> Bool {
        if let hold = Self.previewHoldsAt, beat > hold {
            while !Task.isCancelled { try? await Task.sleep(for: .seconds(1)) }
            return false
        }
        let left = start.addingTimeInterval(beat).timeIntervalSinceNow
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
        return !Task.isCancelled
    }

    private func shake(_ power: CGFloat) {
        guard !reduceMotion, GraphicsLoad.shakes else { return }
        jolt = HallJolt(id: jolt.id + 1, power: power)
    }

    /// The music steps back for the titan, as it does on the title.
    private func duck(_ on: Bool) {
        guard on != ducks else { return }
        ducks = on
        if on {
            AudioManager.shared.duckBGM(for: .roar)
        } else {
            AudioManager.shared.restoreBGM(for: .roar)
        }
    }

    /// Something takes to the air: the canvas runs until the last of it has come down.
    private func fly(for seconds: Double, _ launch: (LiveHallFX) -> Void) {
        guard !reduceMotion else { return }
        fx.sweep()
        launch(fx)
        look.flies = true
        let until = Date().addingTimeInterval(seconds)
        if until > airUntil { airUntil = until }
        let wait = max(0.1, airUntil.timeIntervalSinceNow)
        calm?.cancel()
        calm = Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            fx.sweep()
            look.flies = false
        }
    }

    // MARK: - The wall comes down

    /// The beats of the prototype. Their whole length is the model's
    /// `DiceBattleViewModel.hallBreakIn`: it opens the Ready button when they are over.
    private func breakIn() async {
        let start = Date()
        duck(true)
        told = HallWords(title: tr("Something Knocks", "Что-то стучит"), line: tr("It is behind the wall.", "Оно за стеной."))
        guard await reach(0.35, since: start) else { return }
        knock(isHard: false)
        guard await reach(1.15, since: start) else { return }
        knock(isHard: true)
        guard await reach(1.75, since: start) else { return }
        burst()

        guard await reach(2.75, since: start) else { return }
        told = HallWords(title: "He Who Remembers", line: tr("He came to watch the living fight.", "Он пришёл посмотреть, как дерутся живые."))
        for group in 1...3 {
            withAnimation(.easeOut(duration: 0.16)) { look.eyesOpen = group }
            guard await reach(2.75 + Double(group) * 0.2, since: start) else { return }
        }

        guard await reach(3.7, since: start) else { return }
        for finger in 1...4 {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.62)) { look.fingers = finger }
            HapticManager.light()
            guard await reach(3.7 + Double(finger) * 0.13, since: start) else { return }
        }

        guard await reach(4.5, since: start) else { return }
        roar()

        guard await reach(5.7, since: start) else { return }
        told = HallWords(title: "He Who Remembers", line: tr("Something is stuck in his throat.", "У него что-то застряло в горле."))
        withAnimation(.easeInOut(duration: 0.3)) { look.near = 0.5 }
        guard await reach(6.1, since: start) else { return }
        withAnimation(.easeInOut(duration: 0.25)) { look.near = 0.9 }
        guard await reach(6.4, since: start) else { return }
        withAnimation(.easeIn(duration: 0.16)) { look.near = 0.3 }

        guard await reach(6.6, since: start) else { return }
        spit()
        guard await reach(6.6 + LiveHallFX.flightOut, since: start) else { return }
        land()
        // The piece is on its stone under the blood for one frame before the blood begins to run.
        guard await reach(6.6 + LiveHallFX.flightOut + 0.06, since: start) else { return }
        withAnimation(.easeIn(duration: 2.4)) { look.goo = 0 }
    }

    private func knock(isHard: Bool) {
        SFXManager.shared.play(.wallKnock, level: isHard ? 1 : 0.7)
        if isHard {
            HapticManager.heavy()
        } else {
            HapticManager.medium()
        }
        shake(isHard ? 5 : 3)
        fly(for: 1.4) { fx in
            fx.dust(isHard ? 9 : 6, x: 110...290, y: 240...430, radius: 16...34, life: 1.0, fall: 46)
        }
    }

    private func burst() {
        SFXManager.shared.play(.wallSmash)
        HapticManager.heavy()
        let stones = (art?.stones ?? []).map { LiveHallFX.Flying(image: Image(uiImage: $0.picture), stone: $0) }
        fly(for: 2.2) { fx in
            fx.stones = stones
            fx.burst = Date()
            fx.dust(16, x: 80...320, y: 210...500, radius: 44...92, life: 1.4)
        }
        // The titan is behind the wall from this frame on, unlit and with his eyes shut.
        look.broken = true
        look.eyesOpen = 0
        look.fingers = 0
        look.lit = 0
        withAnimation(.easeOut(duration: 0.5)) { look.rivalOnStone = .away }
        shake(10)
    }

    private func roar() {
        SFXManager.shared.play(.wallRoar)
        HapticManager.heavy()
        withAnimation(.easeOut(duration: 0.45)) {
            look.near = 1
            look.lit = 0.85
        }
        shake(8)
        fly(for: 1.2) { fx in
            fx.dust(8, x: 120...280, y: 380...470, radius: 26...50, life: 0.9)
        }
    }

    private func spit() {
        SFXManager.shared.play(.wallSpit)
        HapticManager.medium()
        withAnimation(.easeOut(duration: 0.12)) { look.near = 1 }
        let rival = look.rival
        let mouth = Plan.mouth
        fly(for: 3.2) { fx in
            fx.flight = LiveHallFX.Flight(asset: rival, born: Date(), back: false)
            fx.blood(26, x: Double(mouth.x), y: Double(mouth.y), power: 1)
            fx.splat(x: 96, y: 330, radius: 58)
            fx.splat(x: 318, y: 520, radius: 44)
        }
        // He lands under the blood he came out in: it is on him before he is seen.
        look.rivalOnStone = .away
        look.goo = 1
        shake(6)
    }

    private func land() {
        SFXManager.shared.play(.bodyThud)
        HapticManager.heavy()
        look.rivalOnStone = .standing
        look.facing = true
        withAnimation(.easeOut(duration: 0.6)) {
            look.near = 0
            look.lit = Self.light(look)
            look.gaze = CGSize(width: 0.7, height: 0.6)
        }
        let stone = Plan.rivalStone
        fly(for: 1.6) { fx in
            fx.dust(8, x: 286...374, y: 664...694, radius: 22...42, life: 0.8)
            fx.blood(14, x: Double(stone.x), y: Double(stone.y) + 40, power: 0.55)
        }
        shake(5)
        told = gatheredWords
    }

    // MARK: - The silent one is taken

    /// Shorter than `DiceBattleViewModel.hallTaken`, which holds the hall for it.
    private func takeRival() async {
        let start = Date()
        told = takenWords
        guard !reduceMotion else {
            withAnimation(.easeOut(duration: MotionConstants.normal)) {
                look.rivalOnStone = .shadow
                look.rightTorch = false
                look.goo = 0
                look.lit = Self.light(look)
            }
            return
        }
        duck(true)
        SFXManager.shared.play(.wallRoar, level: 0.8)
        HapticManager.heavy()
        withAnimation(.easeOut(duration: 0.4)) {
            look.near = 1
            look.lit = 0.85
            look.gaze = CGSize(width: 1, height: 0.5)
        }
        shake(7)

        // He is pulled off his stone and into the mouth.
        guard await reach(0.5, since: start) else { return }
        let rival = look.rival
        fly(for: 2.2) { fx in
            fx.flight = LiveHallFX.Flight(asset: rival, born: Date(), back: true)
        }
        look.rivalOnStone = .away
        look.rightTorch = false
        look.goo = 0

        guard await reach(0.5 + LiveHallFX.flightBack, since: start) else { return }
        SFXManager.shared.play(.boneCrunch)
        HapticManager.heavy()
        withAnimation(.easeIn(duration: 0.12)) { look.near = 0.55 }
        let mouth = Plan.mouth
        fly(for: 1.6) { fx in
            fx.blood(20, x: Double(mouth.x), y: Double(mouth.y), power: 0.8)
        }
        shake(5)

        // And his shadow comes to stand where he stood.
        guard await reach(1.9, since: start) else { return }
        withAnimation(.easeOut(duration: 0.7)) {
            look.near = 0
            look.gaze = .zero
            look.rivalOnStone = .shadow
            look.lit = Self.light(look)
        }
        duck(false)
    }

    // MARK: - The hall's own life

    /// While somebody is awaited the wall is struck from the other side now and
    /// then. Once the two stand before him, he blinks and looks at whoever has
    /// not said Ready.
    private func idleLife() async {
        var nextKnock = Date().addingTimeInterval(3)
        var knocksHeard = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2.2...4.2)))
            guard !Task.isCancelled else { return }
            guard !reduceMotion, scene == nil else { continue }

            if vm.hallStage == nil {
                guard vm.liveWait != nil, art != nil, Date() >= nextKnock else { continue }
                nextKnock = Date().addingTimeInterval(Double.random(in: 6...11))
                // Heard three times, then only seen, as the knocks at the city gate are.
                if knocksHeard < 3 {
                    knocksHeard += 1
                    SFXManager.shared.play(.wallKnock, level: 0.4)
                }
                shake(2)
                fly(for: 1.3) { fx in
                    fx.dust(4, x: 130...270, y: 260...420, radius: 14...28, life: 1.0, fall: 40)
                }
                continue
            }

            guard look.broken, look.eyesOpen == 3,
                  vm.hallStage == .gathered || vm.hallStage == .counting else { continue }
            let side: CGFloat
            if vm.hallStage == .gathered, vm.hallReady != vm.hallRivalReady {
                side = vm.hallReady ? 1 : -1
            } else {
                side = CGFloat.random(in: -1...1)
            }
            withAnimation(.easeInOut(duration: 0.5)) {
                look.gaze = CGSize(width: side, height: CGFloat.random(in: 0.1...0.9))
            }
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            look.blink = Int.random(in: 0..<3)
            try? await Task.sleep(for: .milliseconds(110))
            look.blink = nil
        }
    }
}
