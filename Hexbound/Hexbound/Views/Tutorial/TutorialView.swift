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
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.27 - 84)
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
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            // QA 2026-12-16: back keeps the tutorial; Skip ends it for good.
            HubLogoButton()
                .background(Circle().fill(DarkFantasyTheme.bgAbyss.opacity(0.7)))
                .overlay(Circle().stroke(DarkFantasyTheme.gateCardEdge.opacity(0.4), lineWidth: 1))
                .accessibilityLabel("Back to the city")
            Spacer()
            Text("GATE OF HEXBOUND")
                .font(DarkFantasyTheme.section)
                .tracking(2)
                .foregroundStyle(DarkFantasyTheme.gateTitleGold)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 8)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Text("\(brokenShown)/\(objectives.count)")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(finale ? DarkFantasyTheme.gateSealLight : DarkFantasyTheme.gateTitleGold)
                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                .background(Circle().fill(DarkFantasyTheme.bgAbyss.opacity(0.7)))
                .overlay(Circle().stroke(
                    finale ? DarkFantasyTheme.gateSealRing : DarkFantasyTheme.gateCardEdge.opacity(0.4),
                    lineWidth: 1))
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

    private var keeperLine: some View {
        HStack(alignment: .bottom, spacing: LayoutConstants.spaceMS) {
            Image(NPCSpeaker.tavern.face)
                .resizable()
                .scaledToFill()
                .frame(width: LayoutConstants.icon3XL, height: LayoutConstants.icon3XL)
                .clipShape(Circle())
                .overlay(Circle().stroke(DarkFantasyTheme.gateCardEdge, lineWidth: 2))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text("GROTHMUND · TAVERN KEEPER")
                    .font(DarkFantasyTheme.badge)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.gold)
                Text(finale
                     ? "Three seals, three scars. Hexbound is yours now, Gatebreaker."
                     : shownObjective.gateLine)
                    .font(DarkFantasyTheme.gateQuote)
                    .foregroundStyle(DarkFantasyTheme.gateParchment)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(finale ? "finale" : shownObjective.id)
                    .transition(.opacity)
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
            .padding(.vertical, LayoutConstants.spaceSM)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: LayoutConstants.radiusXL,
                    bottomLeadingRadius: LayoutConstants.radiusXS,
                    bottomTrailingRadius: LayoutConstants.radiusXL,
                    topTrailingRadius: LayoutConstants.radiusXL)
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.88))
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: LayoutConstants.radiusXL,
                        bottomLeadingRadius: LayoutConstants.radiusXS,
                        bottomTrailingRadius: LayoutConstants.radiusXL,
                        topTrailingRadius: LayoutConstants.radiusXL)
                    .stroke(DarkFantasyTheme.gold.opacity(0.28), lineWidth: 1))
            )
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Trial card

    private var trialCard: some View {
        let objective = shownObjective
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack {
                Text("TRIAL \(objective.numeral) OF III")
                    .font(DarkFantasyTheme.gateNumeral)
                    .tracking(3)
                    .foregroundStyle(DarkFantasyTheme.gateLabel)
                Spacer()
                if objective == .firstBattle {
                    Text("A LOSS COUNTS TOO")
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(DarkFantasyTheme.textSuccess)
                        .padding(.horizontal, LayoutConstants.spaceSM)
                        .padding(.vertical, LayoutConstants.space2XS)
                        .overlay(Capsule().stroke(DarkFantasyTheme.textSuccess.opacity(0.4), lineWidth: 1))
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
                .font(DarkFantasyTheme.caption)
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
            Text("ALL TRIALS COMPLETE")
                .font(DarkFantasyTheme.gateNumeral)
                .tracking(3)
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

    private var gateCardBackground: some View {
        RoundedRectangle(cornerRadius: LayoutConstants.radiusXL)
            .fill(LinearGradient(
                colors: [DarkFantasyTheme.gateCardTop, DarkFantasyTheme.gateCardBottom],
                startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusXL)
                .stroke(DarkFantasyTheme.gateCardEdge, lineWidth: 1))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 20, y: 10)
    }

    @ViewBuilder
    private func rewardTiles(gold: Int, xp: Int, gems: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if gold > 0 {
                RewardTile(icon: "icon-gold", value: gold, label: "GOLD", tint: DarkFantasyTheme.goldBright)
            }
            if xp > 0 {
                RewardTile(icon: "icon-xp", value: xp, label: "XP", tint: DarkFantasyTheme.xpRing)
            }
            if gems > 0 {
                RewardTile(icon: "icon-gems", value: gems, label: "GEMS", tint: DarkFantasyTheme.cyan)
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
                    Image(systemName: shownObjective.fallbackIcon)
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
            Text("SKIP THE TRIALS")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(2)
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
            appState.mainPath.append(AppRoute.dungeonMap)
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
            stampText = "THE GATE IS OPEN"
            stampDown = true
        }
        withAnimation(MotionConstants.smooth.delay(MotionConstants.instant)) { appeared = true }

        guard pending else { return }
        if reduceMotion {
            stampText = done == total ? "THE GATE IS OPEN" : "SEAL \(objectives[done - 1].numeral) BROKEN"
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
        stampText = last ? "THE GATE IS OPEN" : "SEAL \(objectives[index].numeral) BROKEN"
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
                .font(DarkFantasyTheme.gateNumeral)
                .foregroundStyle(face == .locked ? DarkFantasyTheme.gateIronGlyph : DarkFantasyTheme.gateSealLight)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4)
                .lineLimit(1)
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

    private var goldFill: RadialGradient {
        RadialGradient(
            colors: [DarkFantasyTheme.gateSealLight, DarkFantasyTheme.gateSealMid, DarkFantasyTheme.gateSealDeep],
            center: UnitPoint(x: 0.4, y: 0.35), startRadius: 2, endRadius: current * 0.6)
    }

    private var currentFace: some View {
        ZStack {
            Circle()
                .stroke(DarkFantasyTheme.gateSealRing, lineWidth: 2)
                .frame(width: current + LayoutConstants.spaceMS, height: current + LayoutConstants.spaceMS)
                .opacity(glow ? 0.9 : 0.2)
            Circle()
                .fill(goldFill)
                .frame(width: current, height: current)
                .shadow(color: DarkFantasyTheme.gateSealMid.opacity(glow ? 0.9 : 0.45), radius: glow ? 22 : 10)
            Image(systemName: objective.fallbackIcon)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(DarkFantasyTheme.gateSealInk)
        }
    }

    private var lockedFace: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.gateIronLight, DarkFantasyTheme.gateIronDark],
                    center: UnitPoint(x: 0.4, y: 0.35), startRadius: 2, endRadius: small * 0.6))
                .overlay(Circle().stroke(DarkFantasyTheme.gateIronEdge, lineWidth: 2))
                .frame(width: small, height: small)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 8, y: 4)
            Image(systemName: "lock.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(DarkFantasyTheme.gateIronGlyph)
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
                SealShard(index: i, burst: burst, visible: open)
            }
        }
    }

    private func half(size: CGFloat, leading: Bool) -> some View {
        Circle()
            .fill(goldFill)
            .frame(width: size, height: size)
            .mask(
                Rectangle()
                    .frame(width: size / 2, height: size)
                    .offset(x: leading ? -size / 4 : size / 4)
            )
            .shadow(color: DarkFantasyTheme.gateSealMid.opacity(0.7), radius: 10)
    }
}

// MARK: - Shard

private struct SealShard: View {
    let index: Int
    let burst: Bool
    let visible: Bool

    var body: some View {
        let angle: Double = Double(index) / 8 * 2 * Double.pi + 0.3
        let dx: CGFloat = burst ? CGFloat(cos(angle) * 70) : 0
        let dy: CGFloat = burst ? CGFloat(sin(angle) * 70) : 0
        let color: Color = index.isMultiple(of: 2) ? DarkFantasyTheme.gateSealRing : DarkFantasyTheme.gateSealMid
        return Rectangle()
            .fill(color)
            .frame(width: 7, height: 7)
            .rotationEffect(.degrees(Double(index) * 37))
            .offset(x: dx, y: dy)
            .opacity(burst || !visible ? 0 : 1)
    }
}

// MARK: - Reward tile

private struct RewardTile: View {
    let icon: String
    let value: Int
    let label: String
    let tint: Color

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
            VStack(alignment: .leading, spacing: 0) {
                Text("+\(value)")
                    .font(DarkFantasyTheme.gateRewardValue)
                    .foregroundStyle(tint)
                Text(label)
                    .font(DarkFantasyTheme.badge)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).fill(tint.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).stroke(tint.opacity(0.25), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label.lowercased())")
    }
}

// MARK: - Stamp

private struct GateStamp: View {
    let text: String

    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.gateStamp)
            .tracking(3)
            .foregroundStyle(DarkFantasyTheme.gateSealLight)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceSM)
            .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .fill(DarkFantasyTheme.gateStampFill.opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .stroke(DarkFantasyTheme.gateSealRing, lineWidth: 2))
            .shadow(color: DarkFantasyTheme.gateSealMid.opacity(0.55), radius: 18)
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
            let t: Double = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                frame(t: t, size: geo.size)
            }
        }
    }

    // Split into small typed pieces: one big closure here timed out the
    // Swift type checker on CI (2026-12-17).
    @ViewBuilder
    private func frame(t: Double, size: CGSize) -> some View {
        ZStack {
            backdrop(t: t, size: size)
            if finale { doorLight(t: t, width: size.width) }
            Canvas { gc, canvasSize in
                Self.drawFog(in: &gc, size: canvasSize, t: t)
                Self.drawEmbers(in: &gc, size: canvasSize, t: t)
            }
        }
    }

    private func backdrop(t: Double, size: CGSize) -> some View {
        let dx: CGFloat = CGFloat(sin(t / 23) * 6)
        let dy: CGFloat = CGFloat(sin(t / 17) * 8)
        return Image("bg-title")
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .scaleEffect(1.1) // static: room for the drift
            .offset(x: dx, y: dy)
            .clipped()
    }

    private func doorLight(t: Double, width: CGFloat) -> some View {
        let colors: [Color] = [DarkFantasyTheme.gateSealLight, DarkFantasyTheme.gateDoorLight.opacity(0.55), .clear]
        let glow: Double = 0.7 + 0.2 * sin(t * 1.6)
        return RadialGradient(colors: colors, center: UnitPoint(x: 0.5, y: 0.47),
                              startRadius: 0, endRadius: width * 0.42)
            .opacity(glow)
            .blendMode(.screen)
    }

    /// Fog band across the gate.
    private static func drawFog(in gc: inout GraphicsContext, size: CGSize, t: Double) {
        gc.drawLayer { layer in
            layer.addFilter(.blur(radius: 28))
            let w: CGFloat = size.width * 1.3
            let x: CGFloat = (size.width - w) / 2 + CGFloat(sin(t / 9) * 30)
            let rect = CGRect(x: x, y: size.height * 0.36, width: w, height: size.height * 0.16)
            layer.fill(Path(ellipseIn: rect), with: .color(DarkFantasyTheme.gateFog.opacity(0.16)))
        }
    }

    /// Embers rising from the bottom.
    private static func drawEmbers(in gc: inout GraphicsContext, size: CGSize, t: Double) {
        for i in 0..<14 {
            let seed: Double = Double(i)
            let period: Double = 6.0 + seed.truncatingRemainder(dividingBy: 4)
            let p: Double = (t / period + seed * 0.618).truncatingRemainder(dividingBy: 1)
            let hash: Double = abs(sin(seed * 12.9898) * 43758.5453)
            let baseX: Double = hash.truncatingRemainder(dividingBy: 1)
            let x: CGFloat = CGFloat(baseX) * size.width + CGFloat(sin(t * 0.8 + seed) * 10)
            let y: CGFloat = size.height * 0.92 - CGFloat(p) * size.height * 0.55
            let a: Double = sin(p * .pi)
            let r: CGFloat = i.isMultiple(of: 3) ? 1.2 : 1.8
            let halo = CGRect(x: x - r * 3, y: y - r * 3, width: r * 6, height: r * 6)
            let core = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
            gc.fill(Path(ellipseIn: halo), with: .color(DarkFantasyTheme.gateEmber.opacity(0.18 * a)))
            gc.fill(Path(ellipseIn: core), with: .color(DarkFantasyTheme.gateEmber.opacity(0.9 * a)))
        }
    }
}
