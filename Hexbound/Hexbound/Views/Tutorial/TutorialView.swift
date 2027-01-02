import SwiftUI

// MARK: - Tutorial View — Gate of Trials (FTUE 3-step onboarding)

/// Full-screen "Gate of Trials", shown after character creation and again
/// after each finished trial. The three FTUE objectives are three seals on the
/// chained gate: the current one glows, a finished one cracks apart (played
/// once, when the player comes back from the trial), and the third one opens
/// the gate. Design: direction A of the 2026-12-17 tutorial canvas.
struct TutorialView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let tutorial = TutorialManager.shared

    /// Seals drawn as broken. Lags `ftueCompletedCount` while a break plays.
    @State private var brokenShown: Int = 0
    /// Seal that is cracking right now.
    @State private var cracking: Int?
    @State private var crackOpen = false
    @State private var burst = false
    @State private var stampText: String?
    @State private var stampDown = false
    @State private var appeared = false
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private var objectives: [FTUEObjective] { FTUEObjective.allCases }
    private var keeperText: String {
        finale ? "Three seals, three scars. Now you live here. Congratulations, or my condolences." : shownObjective.gateLine
    }
    private var keeperWords: NPCLine { NPCLine.said(keeperText, in: language) }
    @State private var keeperTyping = NPCTyping()
    private var finale: Bool { brokenShown >= objectives.count }
    /// The trial on the card: the first seal not drawn as broken.
    private var shownObjective: FTUEObjective {
        objectives[min(brokenShown, objectives.count - 1)]
    }

    var body: some View {
        ZStack {
            GateAmbience(broken: brokenShown, total: objectives.count, open: finale)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.bgAbyss.opacity(0.7), location: 0),
                .init(color: .clear, location: 0.15),
                .init(color: .clear, location: 0.42),
                .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 0.58),
                .init(color: DarkFantasyTheme.bgPrimary, location: 0.7),
            ], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)

            // The backdrop measures the whole screen, so the seals do too.
            GeometryReader { geo in
                let sealsY = GateLayout(size: geo.size).sealsY
                sealRow
                    // The open doors take the seals with them.
                    .opacity(finale ? 0 : 1)
                    .animation(.easeOut(duration: 0.5), value: finale)
                    .position(x: geo.size.width / 2, y: sealsY)

                if let stampText {
                    GateStamp(text: stampText)
                        .rotationEffect(.degrees(-4))
                        .offset(y: stampDown ? 0 : -LayoutConstants.spaceXL)
                        .opacity(stampDown ? 1 : 0)
                        // Over the skull's teeth, under its eyes.
                        .position(x: geo.size.width / 2, y: sealsY - 82)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .ignoresSafeArea()

            VStack(spacing: LayoutConstants.spaceSM) {
                Spacer(minLength: 0)
                keeperLine
                if finale { finaleCard } else { trialCard }
                ctaButton
                if !finale { skipButton }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, LayoutConstants.spaceSM)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : MotionConstants.cardSlideDistance * 2)
        }
        .background(DarkFantasyTheme.bgPrimary)
        .overlay(alignment: .top) { topBar }
        .navigationBarHidden(true)
        .onAppear(perform: start)
        // What the quests behind the trials pay, and whether they have paid.
        .task {
            guard let id = appState.currentCharacter?.id else { return }
            await tutorial.fetchTutorialState(characterId: id)
        }
        // Grotmund speaks his line (QA 2026-12-21: the gate was the one
        // NPC panel with no voice). The line changes as a seal breaks.
        .onChange(of: keeperText, initial: true) { _, line in
            NPCVoice.shared.speak(line, in: language)
        }
        .onDisappear { NPCVoice.shared.stop(keeperText) }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            // QA 2026-12-16: back keeps the tutorial; Skip ends it for good.
            HubLogoButton()
                .accessibilityLabel("Back to the city")
            Spacer()
            Text(tr("Gate of Dregmar", "Ворота Дрегмара"))
                .font(DarkFantasyTheme.section)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.gateTitleGold)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 8)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            // The count on the kit's round stud (gold once the gate is open).
            Text("\(brokenShown)/\(objectives.count)")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(finale ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.forgedInkIron)
                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                .background(ForgedIconPlate(kind: finale ? .gold : .round))
                .accessibilityLabel("\(brokenShown) of \(objectives.count) trials done")
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Seals

    private var sealRow: some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceXS) {
            ForEach(Array(objectives.enumerated()), id: \.element.id) { index, objective in
                GateSeal(
                    objective: objective,
                    face: face(for: index),
                    burst: cracking == index && burst
                )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(finale
            ? tr("All three seals broken. The gate is open.", "Все три печати сломаны. Ворота открыты.")
            : tr("Seal \(shownObjective.numeral) of three: \(shownObjective.trialName)", "Печать \(shownObjective.numeral) из трёх: \(shownObjective.trialName)"))
    }

    private func face(for index: Int) -> GateSeal.Face {
        if index < brokenShown { return .broken(open: true) }
        if cracking == index { return .broken(open: crackOpen) }
        if index == brokenShown { return .current }
        return .locked
    }

    // MARK: - Grotmund

    private static let keeperSize: CGFloat = 132

    private var keeperLine: some View {
        // Waist up at the edge of his panel, as the other NPCs stand (Art,
        // 2026-12-24): his head rises over the frame.
        ZStack(alignment: .bottomLeading) {
            NPCSpokenLine(line: keeperWords, typing: keeperTyping, size: .note)
                .padding(.leading, Self.keeperSize - LayoutConstants.spaceMS)
                .frame(maxWidth: .infinity, minHeight: Self.keeperSize - LayoutConstants.space2XL - LayoutConstants.spaceMD, alignment: .topLeading)
                .npcBubble(name: language.city(NPCSpeaker.tavern.name))
                .contentShape(Rectangle())
                .onTapGesture { keeperTyping.finish(keeperWords) }

            Image(NPCSpeaker.tavern.portrait)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: Self.keeperSize, height: Self.keeperSize, alignment: .bottom)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 6, y: 3)
                // Down to the panel's inner rim, inside its left corner.
                .offset(x: -LayoutConstants.spaceXS, y: -5)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Trial card

    private var trialCard: some View {
        let objective = shownObjective
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack {
                Text(tr("Trial \(objective.numeral) of III", "Испытание \(objective.numeral) из III"))
                    .font(DarkFantasyTheme.heroRibbonName)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.gateLabel)
                Spacer()
                if objective == .firstBattle {
                    // A small iron plate of the kit.
                    Text(tr("A Loss Counts Too", "Поражение тоже считается"))
                        .font(DarkFantasyTheme.heroRibbonName)
                        .foregroundStyle(DarkFantasyTheme.textSuccess)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, LayoutConstants.spaceMD)
                        .frame(height: 34)
                        .background(ForgedPlate(family: .iron))
                }
            }
            Text(objective.trialName)
                .font(DarkFantasyTheme.gateTrialTitle)
                .foregroundStyle(DarkFantasyTheme.gateTitleGold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(language.city(objective.gateGoal))
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.gateBody)
                .fixedSize(horizontal: false, vertical: true)
            let gold = tutorial.questGold(for: objective)
            if gold > 0 {
                rewardTile(gold: gold)
            } else if let spoils = objective.gateSpoils {
                rewardNote(spoils)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.top, LayoutConstants.spaceMD)
        // The last line stood between the panel's iron corners (Art, 2026-12-28).
        .padding(.bottom, LayoutConstants.spaceLG)
        .background(gateCardBackground)
        .id(objective.id)
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }

    private var finaleCard: some View {
        let gold = tutorial.ftueGoldToClaim
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            Text(tr("All Trials Complete", "Все испытания пройдены"))
                .font(DarkFantasyTheme.heroRibbonName)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.gateLabel)
            Text(tr("Gatebreaker", "Сломавший ворота"))
                .font(DarkFantasyTheme.gateTrialTitle)
                .foregroundStyle(DarkFantasyTheme.gateTitleGold)
            Text(language.city("Arena, armour, dungeon: you have seen it all. The city is open."))
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.gateBody)
                .fixedSize(horizontal: false, vertical: true)
            if gold > 0 {
                rewardTile(gold: gold)
                rewardNote("Claim it from your quest in the city.")
            }
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.top, LayoutConstants.spaceMD)
        // The last line stood between the panel's iron corners (Art, 2026-12-28).
        .padding(.bottom, LayoutConstants.spaceLG)
        .background(gateCardBackground)
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }

    /// The kit's forged panel (2026-12-19, Art: "все плашки кастомные из ассетов").
    private var gateCardBackground: some View {
        ForgedPanel()
            .shadow(color: DarkFantasyTheme.gateSealMid.opacity(0.18), radius: 18)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 20, y: 10)
    }

    /// A third of the row (Art, 2026-12-24: one size on every card).
    private func rewardTile(gold: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            RewardTile(icon: "icon-gold", value: gold, label: tr("Gold", "Золото"), tint: DarkFantasyTheme.goldBright)
            ForEach(0..<2, id: \.self) { _ in
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .padding(.top, LayoutConstants.spaceSM)
    }

    private func rewardNote(_ text: String) -> some View {
        Text(language.city(text))
            .font(DarkFantasyTheme.uiLabel)
            .foregroundStyle(DarkFantasyTheme.gateLabel)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, LayoutConstants.spaceXS)
    }

    // MARK: - Buttons

    private var ctaButton: some View {
        Button {
            HapticManager.medium()
            if finale {
                tutorial.dismissFTUE()
                appState.mainPath = NavigationPath()
            } else {
                navigate(to: shownObjective)
            }
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                if !finale {
                    GameGlyph(shownObjective.fallbackIcon)
                        .font(DarkFantasyTheme.body.bold())
                }
                Text(finale ? tr("TO THE CITY", "В ГОРОД") : shownObjective.gateCTA)
            }
        }
        .buttonStyle(.primary(enabled: cracking == nil))
        .disabled(cracking != nil)
        .shimmer(isActive: cracking == nil)
        .accessibilityLabel(finale ? "To the city" : shownObjective.gateCTA.capitalized)
    }

    private var skipButton: some View {
        Button {
            HapticManager.light()
            tutorial.dismissFTUE()
            appState.mainPath = NavigationPath()
        } label: {
            Text(tr("Skip the Trials", "Пропустить испытания"))
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
        }
        .buttonStyle(.ghost)
        .disabled(cracking != nil)
        .accessibilityLabel("Skip the tutorial")
    }

    private func navigate(to objective: FTUEObjective) {
        switch objective {
        case .firstBattle:
            // No tab bar: clear the path and push the Arena (fixed 2026-10-14).
            appState.mainPath = NavigationPath()
            appState.mainPath.append(AppRoute.arena)
        case .gearUp:
            appState.mainPath.append(AppRoute.shop)
        case .exploreDungeon:
            // Straight onto the Training Camp road: the bare dungeon map has no
            // header when pushed from here, its top ran under the notch
            // (QA 2026-12-21).
            appState.selectedDungeonId = "training_camp"
            appState.mainPath.append(AppRoute.dungeonTrail)
        }
    }

    // MARK: - Sequence

    private func start() {
        let total = objectives.count
        let done = tutorial.ftueCompletedCount
        let seen = min(tutorial.ftueSealsSeen, done)
        // The finale replays the last seal if it was counted before the
        // gate was shown (e.g. the dungeon floor finished on another launch).
        let finalePending = done == total && !tutorial.ftueFinaleSeen
        let from = (finalePending && seen == done) ? done - 1 : seen
        let pending = from < done

        brokenShown = (pending && !reduceMotion) ? from : done
        if !pending && done == total {
            stampText = tr("The Gate Is Open", "Ворота открыты")
            stampDown = true
        }
        withAnimation(MotionConstants.smooth.delay(MotionConstants.instant)) { appeared = true }

        guard pending else { return }
        if reduceMotion {
            stampText = done == total ? tr("The Gate Is Open", "Ворота открыты") : tr("Seal \(objectives[done - 1].numeral) Broken", "Печать \(objectives[done - 1].numeral) сломана")
            stampDown = true
            tutorial.markSealsSeen()
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            for index in from..<done {
                await playBreak(index)
            }
            tutorial.markSealsSeen()
        }
    }

    @MainActor
    private func playBreak(_ index: Int) async {
        cracking = index
        crackOpen = false
        burst = false
        try? await Task.sleep(for: .milliseconds(350))

        let last = index == objectives.count - 1
        HapticManager.heavy()
        SFXManager.shared.play(.dungeonUnlock)
        withAnimation(MotionConstants.dramatic) { crackOpen = true }
        withAnimation(.easeOut(duration: MotionConstants.reward)) { burst = true }
        stampText = last ? tr("The Gate Is Open", "Ворота открыты") : tr("Seal \(objectives[index].numeral) Broken", "Печать \(objectives[index].numeral) сломана")
        stampDown = false
        withAnimation(MotionConstants.springBouncy.delay(MotionConstants.instant)) { stampDown = true }

        try? await Task.sleep(for: .milliseconds(900))
        withAnimation(MotionConstants.smooth) {
            brokenShown = index + 1
            cracking = nil
        }
        if last {
            SFXManager.shared.play(.dungeonDoorOpen)
            HapticManager.victory()
        }
        try? await Task.sleep(for: .milliseconds(300))
    }
}

// MARK: - Seal

private struct GateSeal: View {
    enum Face: Equatable {
        case current
        case locked
        case broken(open: Bool)
    }

    let objective: FTUEObjective
    let face: Face
    /// Shards fly out (only while this seal cracks).
    let burst: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    private let current: CGFloat = 60
    private let small: CGFloat = 54

    var body: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            ZStack {
                switch face {
                case .current: currentFace
                case .locked: lockedFace
                case .broken(let open): brokenFace(open: open)
                }
            }
            .frame(width: current + LayoutConstants.spaceMS, height: current + LayoutConstants.spaceMS)

            Text(label)
                .font(DarkFantasyTheme.heroRibbonName)
                .foregroundStyle(face == .locked ? DarkFantasyTheme.gateIronGlyph : DarkFantasyTheme.gateSealLight)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .fixedSize()
        }
        .onAppear {
            guard !reduceMotion else { glow = true; return }
            withAnimation(MotionConstants.pulse) { glow = true }
        }
    }

    /// The numeral alone: the split wax says "broken".
    private var label: String { objective.numeral }

    private var currentFace: some View {
        ZStack {
            Circle()
                .stroke(DarkFantasyTheme.gateSealRing, lineWidth: 2)
                .frame(width: current + LayoutConstants.spaceMS, height: current + LayoutConstants.spaceMS)
                .opacity(glow ? 0.9 : 0.2)
            // The painted gold seal with the trial's shield (`gate-seal-open`).
            Image(decorative: "gate-seal-open")
                .resizable()
                .frame(width: current, height: current)
                .shadow(color: DarkFantasyTheme.gateSealMid.opacity(glow ? 0.9 : 0.45), radius: glow ? 22 : 10)
        }
    }

    private var lockedFace: some View {
        ZStack {
            Image(decorative: "gate-seal-locked")
                .resizable()
                .frame(width: small, height: small)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 8, y: 4)
        }
    }

    private func brokenFace(open: Bool) -> some View {
        let size = open ? small : current
        return ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.gateSealLight.opacity(0.55), DarkFantasyTheme.gateDoorLight.opacity(0.15), .clear],
                    center: .center, startRadius: 0, endRadius: current))
                .frame(width: current * 1.8, height: current * 1.8)
                .opacity(open ? 1 : 0)
            half(size: size, leading: true)
                .rotationEffect(.degrees(open ? -14 : 0))
                .offset(x: open ? -7 : 0)
            half(size: size, leading: false)
                .rotationEffect(.degrees(open ? 16 : 0))
                .offset(x: open ? 8 : 0, y: open ? 6 : 0)
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) / 8 * 2 * .pi + 0.3
                Rectangle()
                    .fill(i.isMultiple(of: 2) ? DarkFantasyTheme.gateSealRing : DarkFantasyTheme.gateSealMid)
                    .frame(width: 7, height: 7)
                    .rotationEffect(.degrees(Double(i) * 37))
                    .offset(x: burst ? cos(angle) * 70 : 0, y: burst ? sin(angle) * 70 : 0)
                    .opacity(burst ? 0 : 1)
                    .opacity(open ? 1 : 0)
            }
        }
    }

    private func half(size: CGFloat, leading: Bool) -> some View {
        // The painted cracked wax, cut down the middle; the halves drift apart.
        Image(decorative: "gate-seal-broken")
            .resizable()
            .frame(width: size, height: size)
            .mask(
                Rectangle()
                    .frame(width: size / 2, height: size)
                    .offset(x: leading ? -size / 4 : size / 4)
            )
            .shadow(color: DarkFantasyTheme.gateSealMid.opacity(0.7), radius: 10)
    }
}

// MARK: - Reward tile

private struct RewardTile: View {
    let icon: String
    let value: Int
    let label: String
    let tint: Color

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            iconView
            valueText
            labelText
        }
        .padding(.vertical, LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity)
        .forgedPanel(small: true, glow: tint.opacity(0.22))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label.lowercased())")
    }

    private var iconView: some View {
        Image(icon)
            .resizable()
            .scaledToFit()
            .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
    }

    private var valueText: some View {
        Text("+\(value)")
            .font(DarkFantasyTheme.gateRewardValue)
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var labelText: some View {
        Text(label)
            .font(DarkFantasyTheme.body.weight(.semibold))
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}

// MARK: - Stamp

private struct GateStamp: View {
    let text: String

    /// Width of the painted plaque, and its width ÷ height.
    private static let width: CGFloat = 312
    private static let aspect: CGFloat = 936.0 / 300.0

    /// The painted plaque (`gate-stamp`); the word is type.
    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.title)
            .foregroundStyle(DarkFantasyTheme.gateSealLight)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: Self.width * 0.52)
            .offset(y: Self.width / Self.aspect * -0.143)
            .frame(width: Self.width, height: Self.width / Self.aspect)
            .background {
                Image(decorative: "gate-stamp")
                    .resizable()
                    .interpolation(.high)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 8, y: 5)
            .shadow(color: DarkFantasyTheme.gateSealMid.opacity(0.4), radius: 18)
    }
}

// MARK: - The gate, in layers

/// Where things are on the painted gate, in fractions of its canvas (9 : 16,
/// written by scripts/gate_layers.py). The seals hang on the doors, so the
/// screen asks here too.
struct GateLayout {
    let size: CGSize

    /// The painting is wider than the screen: room for the drift.
    var artWidth: CGFloat { size.width * 1.15 }
    var artHeight: CGFloat { artWidth * 16 / 9 }
    /// The plates stop here: below it the cards cover the steps.
    static let cut: CGFloat = 0.74
    static let doors = CGRect(x: 0.2576, y: 0.2880, width: 0.4858, height: 0.3566)
    /// Where the leaves meet.
    static let seam: CGFloat = 0.4984
    static let eyes = [CGPoint(x: 0.427, y: 0.196), CGPoint(x: 0.575, y: 0.196)]

    /// The middle of the row of seals, from the top of the screen.
    var sealsY: CGFloat { min(size.width * 0.755, size.height * 0.35) }
    var origin: CGPoint {
        CGPoint(x: (size.width - artWidth) / 2, y: sealsY - 0.395 * artHeight)
    }

    func rect(_ unit: CGRect) -> CGRect {
        CGRect(x: origin.x + unit.minX * artWidth, y: origin.y + unit.minY * artHeight,
               width: unit.width * artWidth, height: unit.height * artHeight)
    }

    func point(_ unit: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + unit.x * artWidth, y: origin.y + unit.y * artHeight)
    }
}

/// The dead god's skull over two doors, five planes deep (Art, 2026-12-24:
/// "wow, animation, atmosphere and depth"): sky, the burning city behind the
/// doors, the gate, its leaves, and a frame of thorns and chains close to the
/// eye. Each plane drifts by its own depth. A broken seal wakes the skull's
/// eyes a little more; the last one swings the doors open on the city.
/// One `TimelineView` of pure time functions, 30 fps, paused off screen and
/// with Reduce Motion (still frame).
private struct GateAmbience: View {
    let broken: Int
    let total: Int
    let open: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geo in
            let layout = GateLayout(size: geo.size)
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || scenePhase != .active)) { context in
                scene(layout, at: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipped()
        }
        .background(DarkFantasyTheme.bgAbyss)
    }

    /// How far a plane has moved: near ones more than far ones.
    private func drift(_ depth: CGFloat, _ t: TimeInterval) -> CGSize {
        CGSize(width: CGFloat(sin(t / 4.1)) * depth, height: CGFloat(sin(t / 5.7 + 1)) * depth * 0.45)
    }

    private func scene(_ layout: GateLayout, at t: TimeInterval) -> some View {
        let flicker: Double = 0.82 + 0.12 * sin(t * 5.3) + 0.06 * sin(t * 12.7)
        return ZStack(alignment: .topLeading) {
            sky(layout, t: t)
            Canvas { gc, size in drawCrows(in: &gc, size: size, t: t) }
            city(layout, t: t, flicker: flicker)
            gate(layout, flicker: flicker)
                .offset(drift(5, t))
            Canvas { gc, size in drawFogAndEmbers(in: &gc, size: size, t: t) }
            frame(layout)
                .offset(drift(15, t))
        }
    }

    // MARK: Planes

    private func sky(_ layout: GateLayout, t: TimeInterval) -> some View {
        // A far flash behind the clouds every eleven seconds or so.
        let beat = t.truncatingRemainder(dividingBy: 11.3)
        let flash: Double = reduceMotion || beat > 0.5 ? 0 : sin(beat / 0.5 * .pi) * 0.16
        return Image(decorative: "gate-sky")
            .resizable()
            .frame(width: layout.artWidth, height: layout.artHeight * GateLayout.cut)
            .brightness(flash)
            .position(x: layout.size.width / 2, y: layout.origin.y + layout.artHeight * GateLayout.cut / 2)
            .offset(drift(-6, t))
    }

    /// Seen only through the open doors.
    private func city(_ layout: GateLayout, t: TimeInterval, flicker: Double) -> some View {
        let hole = layout.rect(GateLayout.doors)
        let sway = drift(-5, t)
        return ZStack {
            Image(decorative: "gate-city")
                .resizable()
                .scaledToFill()
                .frame(width: hole.width + 24, height: hole.height + 24)
                .offset(sway)
            RadialGradient(
                colors: [DarkFantasyTheme.gateEmber.opacity(0.32), DarkFantasyTheme.hoardFire.opacity(0.14), .clear],
                center: UnitPoint(x: 0.5, y: 0.3), startRadius: 0, endRadius: hole.width * 0.7)
                .opacity(open ? flicker : 0)
                .blendMode(.screen)
        }
        .frame(width: hole.width, height: hole.height)
        .clipped()
        .offset(x: hole.minX, y: hole.minY)
        .offset(drift(5, t))
    }

    private func gate(_ layout: GateLayout, flicker: Double) -> some View {
        let doors = layout.rect(GateLayout.doors)
        let seam = layout.origin.x + GateLayout.seam * layout.artWidth
        let awake = open ? 1 : Double(broken) / Double(max(total, 1)) * 0.75
        return ZStack(alignment: .topLeading) {
            leaf("gate-door-left", width: seam - doors.minX, height: doors.height, hinge: .leading)
                .offset(x: doors.minX, y: doors.minY)
            leaf("gate-door-right", width: doors.maxX - seam, height: doors.height, hinge: .trailing)
                .offset(x: seam, y: doors.minY)

            Image(decorative: "gate-arch")
                .resizable()
                .frame(width: layout.artWidth, height: layout.artHeight * GateLayout.cut)
                .offset(x: layout.origin.x, y: layout.origin.y)

            // The fire behind the doors falls out onto the steps.
            Ellipse()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.gateEmber.opacity(0.3), .clear],
                    center: .center, startRadius: 0, endRadius: doors.width * 0.75))
                .frame(width: doors.width * 1.5, height: doors.height * 1.2)
                .position(x: doors.midX, y: doors.midY)
                .opacity(open ? flicker * 0.7 : 0)
                .blendMode(.screen)

            ForEach(Array(GateLayout.eyes.enumerated()), id: \.offset) { _, eye in
                GateEye(radius: layout.artWidth * 0.04)
                    .position(layout.point(eye))
                    .opacity(awake * flicker)
            }
        }
        .animation(.easeInOut(duration: 1.4), value: open)
        .animation(.easeOut(duration: 0.6), value: broken)
    }

    /// One leaf on its hinge; it swings away from the viewer.
    private func leaf(_ name: String, width: CGFloat, height: CGFloat, hinge: UnitPoint) -> some View {
        Image(decorative: name)
            .resizable()
            .frame(width: width, height: height)
            .brightness(open ? -0.25 : 0)
            .rotation3DEffect(.degrees(open ? (hinge == .leading ? 74 : -74) : 0),
                              axis: (x: 0, y: 1, z: 0), anchor: hinge, perspective: 0.55)
    }

    /// Thorns, spikes and chains at the very front, out of focus and dark.
    private func frame(_ layout: GateLayout) -> some View {
        let width = layout.size.width * 1.2
        let height = width * 16 / 9 * GateLayout.cut
        return Image(decorative: "gate-frame")
            .resizable()
            .frame(width: width, height: height)
            .position(x: layout.size.width / 2, y: height / 2 - 34)
    }

    // MARK: Air

    private func drawCrows(in gc: inout GraphicsContext, size: CGSize, t: TimeInterval) {
        for i in 0..<4 {
            let seed = Double(i)
            let period: Double = 19 + seed * 5
            let p: Double = (t / period + seed * 0.37).truncatingRemainder(dividingBy: 1)
            let x = CGFloat(p) * (size.width + 80) - 40
            let y = size.height * CGFloat(0.09 + 0.035 * seed) + CGFloat(sin(t * 0.9 + seed * 2)) * 9
            let span = CGFloat(6 + seed.truncatingRemainder(dividingBy: 2) * 3)
            let lift = CGFloat(sin(t * (7 + seed))) * span * 0.55
            var wings = Path()
            wings.move(to: CGPoint(x: x - span, y: y - lift))
            wings.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - span * 0.4, y: y - lift - 3))
            wings.addQuadCurve(to: CGPoint(x: x + span, y: y - lift), control: CGPoint(x: x + span * 0.4, y: y - lift - 3))
            gc.stroke(wings, with: .color(DarkFantasyTheme.bgAbyss.opacity(0.9)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
    }

    private func drawFogAndEmbers(in gc: inout GraphicsContext, size: CGSize, t: TimeInterval) {
        // Three slow banks of fog at the foot of the doors.
        for i in 0..<3 {
            let seed = Double(i)
            let width: CGFloat = size.width * 1.1
            let x = size.width * CGFloat(0.5 + 0.34 * sin(t / (8 + seed * 3) + seed * 2.1))
            let y = size.height * CGFloat(0.40 + 0.04 * seed)
            var bank = gc
            bank.translateBy(x: x, y: y)
            bank.scaleBy(x: 1, y: 0.22)
            bank.fill(Path(ellipseIn: CGRect(x: -width / 2, y: -width / 2, width: width, height: width)),
                      with: .radialGradient(Gradient(colors: [DarkFantasyTheme.gateFog.opacity(0.20), .clear]),
                                            center: .zero, startRadius: 0, endRadius: width / 2))
        }
        // Embers: small far ones, a few big ones near the eye. The open doors
        // let more out.
        let count = open ? 34 : 18
        for i in 0..<count {
            let seed = Double(i)
            let near = i.isMultiple(of: 6)
            let period: Double = (near ? 4.0 : 6.5) + seed.truncatingRemainder(dividingBy: 4)
            let p: Double = (t / period + seed * 0.618).truncatingRemainder(dividingBy: 1)
            let baseX: Double = abs(sin(seed * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
            let x: CGFloat = CGFloat(baseX) * size.width + CGFloat(sin(t * 0.8 + seed) * (near ? 22 : 10))
            let y: CGFloat = size.height * 0.62 - CGFloat(p) * size.height * 0.58
            let a: Double = sin(p * .pi)
            let r: CGFloat = near ? 3 : 1.5
            gc.fill(Path(ellipseIn: CGRect(x: x - r * 3, y: y - r * 3, width: r * 6, height: r * 6)),
                    with: .color(DarkFantasyTheme.gateEmber.opacity(0.16 * a)))
            gc.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                    with: .color(DarkFantasyTheme.gateEmber.opacity((near ? 0.6 : 0.9) * a)))
        }
    }
}

/// A coal in the skull's socket.
private struct GateEye: View {
    let radius: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.hoardFire.opacity(0.85), DarkFantasyTheme.hoardFire.opacity(0.25), .clear],
                    center: .center, startRadius: 0, endRadius: radius * 2.4))
                .frame(width: radius * 4.8, height: radius * 4.8)
            Circle()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.gateSealLight, DarkFantasyTheme.gateEmber, .clear],
                    center: .center, startRadius: 0, endRadius: radius * 0.55))
                .frame(width: radius * 1.1, height: radius * 1.1)
        }
        .blendMode(.screen)
    }
}
