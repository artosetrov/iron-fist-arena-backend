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

    private var objectives: [FTUEObjective] { FTUEObjective.allCases }
    private var keeperText: String {
        finale ? "Three seals, three scars. Hexbound is yours now, Gatebreaker." : shownObjective.gateLine
    }
    private var finale: Bool { brokenShown >= objectives.count }
    /// The trial on the card: the first seal not drawn as broken.
    private var shownObjective: FTUEObjective {
        objectives[min(brokenShown, objectives.count - 1)]
    }

    var body: some View {
        ZStack {
            GateAmbience(finale: finale)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.bgAbyss.opacity(0.75), location: 0),
                .init(color: .clear, location: 0.18),
                .init(color: .clear, location: 0.42),
                .init(color: DarkFantasyTheme.bgAbyss.opacity(0.92), location: 0.6),
                .init(color: DarkFantasyTheme.bgPrimary, location: 0.74),
            ], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)

            GeometryReader { geo in
                sealRow
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.27)

                if let stampText {
                    GateStamp(text: stampText)
                        .rotationEffect(.degrees(-4))
                        .offset(y: stampDown ? 0 : -LayoutConstants.spaceXL)
                        .opacity(stampDown ? 1 : 0)
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.27 - 92)
                        .accessibilityAddTraits(.isHeader)
                }
            }

            VStack(spacing: LayoutConstants.spaceMS) {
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
        // Grothmund speaks his line (QA 2026-12-21: the gate was the one
        // NPC panel with no voice). The line changes as a seal breaks.
        .onChange(of: keeperText, initial: true) { _, line in
            NPCVoice.shared.speak(line)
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
            Text("Gate of Hexbound")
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
        HStack(alignment: .center, spacing: LayoutConstants.spaceLG) {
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
            ? "All three seals broken. The gate is open."
            : "Seal \(shownObjective.numeral) of three: \(shownObjective.trialName)")
    }

    private func face(for index: Int) -> GateSeal.Face {
        if index < brokenShown { return .broken(open: true) }
        if cracking == index { return .broken(open: crackOpen) }
        if index == brokenShown { return .current }
        return .locked
    }

    // MARK: - Grothmund

    private static let keeperSize: CGFloat = 132

    private var keeperLine: some View {
        // Waist up at the edge of his panel, as the other NPCs stand (Art,
        // 2026-12-24): his head rises over the frame.
        ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text("Grothmund · Tavern Keeper")
                    .font(DarkFantasyTheme.heroRibbonName)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.gold)
                Text(keeperText)
                    .font(DarkFantasyTheme.gateQuote)
                    .foregroundStyle(DarkFantasyTheme.gateParchment)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(finale ? "finale" : shownObjective.id)
                    .transition(.opacity)
            }
            .padding(.leading, Self.keeperSize - LayoutConstants.spaceSM)
            .padding(.trailing, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceMS)
            .frame(maxWidth: .infinity, minHeight: Self.keeperSize - LayoutConstants.spaceXL, alignment: .leading)
            .forgedPanel(small: true)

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
                Text("Trial \(objective.numeral) of III")
                    .font(DarkFantasyTheme.heroRibbonName)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.gateLabel)
                Spacer()
                if objective == .firstBattle {
                    // A small iron plate of the kit.
                    Text("A Loss Counts Too")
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
            Text(objective.gateGoal)
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.gateBody)
                .fixedSize(horizontal: false, vertical: true)
            rewardTiles(gold: objective.rewardGold, xp: objective.rewardXP, gems: objective.rewardGems)
                .padding(.top, LayoutConstants.spaceSM)
            Text("Break all three seals to open the gate.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                .padding(.top, LayoutConstants.spaceXS)
        }
        .padding(LayoutConstants.spaceMD)
        .background(gateCardBackground)
        .id(objective.id)
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }

    private var finaleCard: some View {
        let gold = objectives.reduce(0) { $0 + $1.rewardGold }
        let xp = objectives.reduce(0) { $0 + $1.rewardXP }
        let gems = objectives.reduce(0) { $0 + $1.rewardGems }
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            Text("All Trials Complete")
                .font(DarkFantasyTheme.heroRibbonName)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.gateLabel)
            Text("Gatebreaker")
                .font(DarkFantasyTheme.gateTrialTitle)
                .foregroundStyle(DarkFantasyTheme.gateTitleGold)
            Text("Arena, armor, dungeon — you’ve seen it all. The city is yours.")
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.gateBody)
                .fixedSize(horizontal: false, vertical: true)
            rewardTiles(gold: gold, xp: xp, gems: gems)
                .padding(.top, LayoutConstants.spaceSM)
        }
        .padding(LayoutConstants.spaceMD)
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

    @ViewBuilder
    private func rewardTiles(gold: Int, xp: Int, gems: Int) -> some View {
        // One reward is a tile, not a bar across the card (Art, 2026-12-24).
        let alone = [gold, xp, gems].filter { $0 > 0 }.count == 1
        HStack(spacing: LayoutConstants.spaceSM) {
            if gold > 0 {
                RewardTile(icon: "icon-gold", value: gold, label: "Gold", tint: DarkFantasyTheme.goldBright, alone: alone)
            }
            if xp > 0 {
                RewardTile(icon: "icon-xp", value: xp, label: "XP", tint: DarkFantasyTheme.xpRing, alone: alone)
            }
            if gems > 0 {
                RewardTile(icon: "icon-gems", value: gems, label: "Gems", tint: DarkFantasyTheme.cyan, alone: alone)
            }
        }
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
                Text(finale ? "TO THE CITY" : shownObjective.gateCTA)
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
            Text("Skip the Trials")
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
            stampText = "The Gate Is Open"
            stampDown = true
        }
        withAnimation(MotionConstants.smooth.delay(MotionConstants.instant)) { appeared = true }

        guard pending else { return }
        if reduceMotion {
            stampText = done == total ? "The Gate Is Open" : "Seal \(objectives[done - 1].numeral) Broken"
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
        stampText = last ? "The Gate Is Open" : "Seal \(objectives[index].numeral) Broken"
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

    private let current: CGFloat = 76
    private let small: CGFloat = 62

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

    private var label: String {
        if case .broken = face { return "\(objective.numeral) · BROKEN" }
        return objective.numeral
    }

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
    /// The only tile in its row: it keeps its own width.
    var alone = false

    /// Side by side when one or two share the row; three (the finale) stack
    /// icon over value over label, else "+150" and "GOLD" broke letter by
    /// letter (QA 2026-12-21).
    var body: some View {
        ViewThatFits(in: .horizontal) {
            wide
            narrow
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .frame(maxWidth: alone ? nil : .infinity)
        .forgedPanel(small: true, glow: tint.opacity(0.22))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label.lowercased())")
    }

    private var wide: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            iconView
            VStack(alignment: .leading, spacing: 0) {
                valueText
                labelText
            }
            .fixedSize()
            if !alone { Spacer(minLength: 0) }
        }
    }

    private var narrow: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            iconView
            valueText
            labelText
        }
        .frame(maxWidth: .infinity)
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

// MARK: - Ambience (backdrop drift, fog, embers)

/// The gate backdrop with slow camera drift, a fog band and rising embers.
/// One `TimelineView` of pure time functions, like `AmbientStormView`:
/// 30 fps, paused off screen and with Reduce Motion (still frame).
private struct GateAmbience: View {
    let finale: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || scenePhase != .active)) { context in
            scene(at: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate)
        }
    }

    // `scene` and `drawFogAndEmbers` used to be one expression inside `body`.
    // Xcode 16 (CI) gave up on it: "unable to type-check this expression in
    // reasonable time". Same picture, split up, with the time-driven numbers typed.
    private func scene(at t: TimeInterval) -> some View {
        let driftX = CGFloat(sin(t / 23) * 6)
        let driftY = CGFloat(sin(t / 17) * 8)
        let glow: Double = 0.7 + 0.2 * sin(t * 1.6)
        return GeometryReader { geo in
            ZStack {
                Image("bg-title")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(1.1) // static: room for the drift
                    .offset(x: driftX, y: driftY)
                    .clipped()

                if finale {
                    RadialGradient(
                        colors: [DarkFantasyTheme.gateSealLight, DarkFantasyTheme.gateDoorLight.opacity(0.55), .clear],
                        center: UnitPoint(x: 0.5, y: 0.47), startRadius: 0, endRadius: geo.size.width * 0.42)
                        .opacity(glow)
                        .blendMode(.screen)
                }

                Canvas { gc, size in
                    drawFogAndEmbers(in: &gc, size: size, t: t)
                }
            }
        }
    }

    private func drawFogAndEmbers(in gc: inout GraphicsContext, size: CGSize, t: TimeInterval) {
        // Fog band across the gate
        let fogWidth: CGFloat = size.width * 1.3
        let fogSway = CGFloat(sin(t / 9) * 30)
        let fogRect = CGRect(x: (size.width - fogWidth) / 2 + fogSway,
                             y: size.height * 0.36, width: fogWidth, height: size.height * 0.16)
        gc.drawLayer { layer in
            layer.addFilter(.blur(radius: 28))
            layer.fill(Path(ellipseIn: fogRect), with: .color(DarkFantasyTheme.gateFog.opacity(0.16)))
        }
        // Embers rising from the bottom
        for i in 0..<14 {
            let seed = Double(i)
            let period: Double = 6.0 + seed.truncatingRemainder(dividingBy: 4)
            let p: Double = (t / period + seed * 0.618).truncatingRemainder(dividingBy: 1)
            let baseX: Double = abs(sin(seed * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
            let x: CGFloat = CGFloat(baseX) * size.width + CGFloat(sin(t * 0.8 + seed) * 10)
            let y: CGFloat = size.height * 0.92 - CGFloat(p) * size.height * 0.55
            let a: Double = sin(p * .pi)
            let r: CGFloat = i.isMultiple(of: 3) ? 1.2 : 1.8
            gc.fill(Path(ellipseIn: CGRect(x: x - r * 3, y: y - r * 3, width: r * 6, height: r * 6)),
                    with: .color(DarkFantasyTheme.gateEmber.opacity(0.18 * a)))
            gc.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                    with: .color(DarkFantasyTheme.gateEmber.opacity(0.9 * a)))
        }
    }
}
