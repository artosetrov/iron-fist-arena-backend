import SwiftUI

// MARK: - Drop model

/// A single falling drop in the Gold Mine mini-game. Visual-only — the final
/// reward is always capped server-side. `id` must be stable so SwiftUI can
/// track the view across frames.
struct FallingDrop: Identifiable, Equatable {
    enum Kind: Equatable {
        case gold(Int)
        case gem
    }

    let id: UUID = UUID()
    let kind: Kind
    let xFraction: CGFloat   // 0..1 horizontal position
    let spawnedAt: Date
    let fallDurationSec: Double
    var caught: Bool = false

    /// Progress 0..1 from top to bottom based on elapsed time.
    func progress(at now: Date) -> CGFloat {
        let elapsed = now.timeIntervalSince(spawnedAt)
        return max(0, min(1, CGFloat(elapsed / fallDurationSec)))
    }

    /// Visual coin value or nil for gems.
    var goldValue: Int {
        if case .gold(let v) = kind { return v }
        return 0
    }

    /// Whether this is a "rare" drop (5+ gold or a gem).
    var isRare: Bool {
        switch kind {
        case .gold(let v): return v >= 5
        case .gem: return true
        }
    }

    /// Weighted random drop factory. Gem chance and gold weights vary by wave.
    static func random(
        xFraction: CGFloat,
        spawnedAt: Date,
        wave: MinigameWave
    ) -> FallingDrop {
        let gemRoll = Int.random(in: 0..<100)
        if gemRoll < wave.gemChancePercent {
            return FallingDrop(
                kind: .gem,
                xFraction: xFraction,
                spawnedAt: spawnedAt,
                fallDurationSec: Double.random(in: wave.gemFallRange)
            )
        }
        // Weighted pick across gold values.
        let drops = wave.goldDrops
        let total = drops.reduce(0) { $0 + $1.weight }
        var roll = Int.random(in: 0..<total)
        for entry in drops {
            if roll < entry.weight {
                return FallingDrop(
                    kind: .gold(entry.value),
                    xFraction: xFraction,
                    spawnedAt: spawnedAt,
                    fallDurationSec: Double.random(in: wave.goldFallRange)
                )
            }
            roll -= entry.weight
        }
        // Fallback — should never hit.
        return FallingDrop(
            kind: .gold(1),
            xFraction: xFraction,
            spawnedAt: spawnedAt,
            fallDurationSec: 3.0
        )
    }
}

// MARK: - Wave system

/// Defines pacing waves within the 60-second minigame. Each wave has its
/// own spawn rate, drop weights, gem chance, and fall speed.
enum MinigameWave: CaseIterable {
    case warmup       // 0–15s: Easy intro
    case building     // 15–30s: Faster, richer
    case goldRush     // 30–45s: Peak action
    case gemStorm     // 45–52s: High gem chance
    case finalFrenzy  // 52–60s: Maximum speed

    /// Which wave is active at a given elapsed time.
    static func current(elapsed: Double) -> MinigameWave {
        switch elapsed {
        case ..<15: return .warmup
        case ..<30: return .building
        case ..<45: return .goldRush
        case ..<52: return .gemStorm
        default:    return .finalFrenzy
        }
    }

    var spawnInterval: Double {
        switch self {
        case .warmup:      return 0.50
        case .building:    return 0.40
        case .goldRush:    return 0.32
        case .gemStorm:    return 0.38
        case .finalFrenzy: return 0.25
        }
    }

    var goldDrops: [(value: Int, weight: Int)] {
        switch self {
        case .warmup:
            return [(1, 55), (2, 25), (3, 12), (5, 6), (10, 2)]
        case .building:
            return [(1, 40), (2, 28), (3, 18), (5, 10), (10, 4)]
        case .goldRush:
            return [(1, 25), (2, 25), (3, 22), (5, 18), (10, 10)]
        case .gemStorm:
            return [(1, 35), (2, 25), (3, 20), (5, 14), (10, 6)]
        case .finalFrenzy:
            return [(1, 20), (2, 22), (3, 25), (5, 20), (10, 13)]
        }
    }

    var gemChancePercent: Int {
        switch self {
        case .warmup:      return 3
        case .building:    return 4
        case .goldRush:    return 5
        case .gemStorm:    return 10
        case .finalFrenzy: return 6
        }
    }

    var goldFallRange: ClosedRange<Double> {
        switch self {
        case .warmup:      return 2.6...3.4
        case .building:    return 2.3...3.1
        case .goldRush:    return 2.0...2.8
        case .gemStorm:    return 2.2...3.0
        case .finalFrenzy: return 1.8...2.5
        }
    }

    var gemFallRange: ClosedRange<Double> {
        switch self {
        case .warmup:      return 3.0...3.8
        case .building:    return 2.6...3.4
        case .goldRush:    return 2.4...3.2
        case .gemStorm:    return 2.2...3.0
        case .finalFrenzy: return 2.0...2.6
        }
    }

    var bannerText: String? {
        switch self {
        case .warmup: return nil
        case .building: return nil
        case .goldRush: return "GOLD RUSH!"
        case .gemStorm: return "GEM STORM!"
        case .finalFrenzy: return "FINAL FRENZY!"
        }
    }
}

// MARK: - Cap meter

/// Indicator showing how much of the 15% gold cap has been filled.
/// Opacity-based feedback only (no scale animation — per project rule).
struct CapMeterView: View {
    let filled: Int
    let total: Int

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1.0, Double(filled) / Double(total))
    }

    private var isFull: Bool { filled >= total && total > 0 }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image("icon-mine-bonus")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                HStack {
                    Text("Bonus Gold")
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .tracking(1.2)
                    Spacer()
                    Text(isFull ? "FULL" : "\(filled)/\(total)")
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(isFull ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary)
                        .contentTransition(.numericText())
                        .animation(MotionConstants.smooth, value: filled)
                }
                // The kit's forged bar: the gold pours in as coins are caught.
                ForgedProgressBar(fraction: fraction, height: 18)
                    .animation(MotionConstants.smooth, value: fraction)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Bonus gold \(filled) of \(total)")
    }
}

// MARK: - Mini-game view

/// 60-second falling-drops mini-game triggered after a Collect All.
/// Server-authoritative: the final reward is capped in /slot-minigame/submit.
///
/// Lifecycle:
///   onAppear  → start spawn timer, preload SFX
///   tick      → move drops, remove expired, spawn new, check wave transitions
///   tap drop  → catch effect + burst + coin fly + SFX + combo
///   onEnd/skip→ call bonus endpoint, dismiss
struct GoldMineMiniGameView: View {
    let session: MinigameSessionInfo
    let character: Character?
    /// Called with the raw /slot-minigame/submit response dict so the VM can
    /// patch gold/gems/slots without a strict Codable hop. Shaft state is
    /// owned by /collect-all and /collect — this payload never touches it.
    let onFinish: (GoldMineSlotMinigameSubmitResponse) -> Void
    let onSkip: () -> Void

    @Environment(\.dismiss) private var dismiss

    /// Game-loop ticker. Built once per view instead of inside `body`, where a
    /// fresh 60 Hz timer was created and resubscribed on every redraw. The
    /// loop is driven by `now`, so the cadence change doesn't affect play.
    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    // MARK: Game state
    @State private var drops: [FallingDrop] = []
    @State private var caughtGold: Int = 0
    @State private var caughtGems: Int = 0
    @State private var spawnedCount: Int = 0
    @State private var caughtCount: Int = 0
    @State private var remainingSec: Double = 60
    @State private var startedAt: Date = Date()
    @State private var lastTick: Date = Date()
    @State private var lastSpawn: Date = Date()
    @State private var gameEnded: Bool = false
    @State private var isSubmitting: Bool = false
    @State private var showSkipConfirm: Bool = false
    @State private var showResults: Bool = false
    @State private var serverResponse: GoldMineSlotMinigameSubmitResponse?

    /// What the SERVER actually credited, once it has answered.
    ///
    /// The local `caughtGold` / `caughtGems` are what the player saw fall into
    /// the basket; the server computes the reward from the share of spawned
    /// coins caught and caps it at the slot cap. Showing the local numbers in
    /// the summary meant the screen could promise "+150, +1 gem" while the
    /// account received less. Before the response arrives (or if the submit
    /// failed) the local tally is the honest best guess.
    private var awardedGold: Int { serverResponse?.bonusGold ?? caughtGold }
    private var awardedGems: Int { serverResponse?.bonusGems ?? caughtGems }

    // MARK: Wave state
    @State private var currentWave: MinigameWave = .warmup
    @State private var showWaveBanner: Bool = false
    @State private var waveBannerText: String = ""

    // MARK: Combo & effects
    @State private var combo: Int = 0
    @State private var catchEffects: [CatchEffect] = []
    @State private var showNearMissFlash: Bool = false
    @State private var showRareCatchFlash: Bool = false
    @State private var goldCounterPosition: CGPoint = CGPoint(x: 200, y: 60)

    // MARK: Results entrance
    @State private var resultsPhase: Int = 0

    // MARK: Fading drops at game end
    @State private var endFadeOpacity: Double = 1.0
    /// The coin by the catch counter hops as a caught coin lands on it.
    @State private var counterHop = false
    @State private var shownTotal = 0

    private let totalSec: Double = 60
    private let maxSpawns: Int = 160

    var body: some View {
        ZStack {
            background
                .ignoresSafeArea()

            playField
                .opacity(endFadeOpacity)
                .ignoresSafeArea()

            // Catch effects (burst + float + coin-fly)
            MinigameCatchEffectOverlay(
                effects: catchEffects,
                goldCounterPosition: goldCounterPosition
            )
            .ignoresSafeArea()

            // Near-miss red flash at bottom
            NearMissFlashView(showFlash: $showNearMissFlash)

            // Rare catch golden vignette
            RareCatchFlashView(showFlash: $showRareCatchFlash)

            if !showResults {
                VStack(spacing: LayoutConstants.spaceMD) {
                    // Standard back arrow (HubLogoButton) — matches all other
                    // screens. Triggers the skip confirmation dialog so the
                    // player can't accidentally burn the bonus round.
                    HStack {
                        HubLogoButton(action: { showSkipConfirm = true })
                            .disabled(isSubmitting)
                        Spacer()
                    }
                    topHud
                    // Wave banner
                    WaveBannerView(text: waveBannerText, isVisible: $showWaveBanner)
                    // Combo banner
                    ComboBannerView(combo: combo)
                        .animation(MotionConstants.snappy, value: combo)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, LayoutConstants.spaceMD)
                .padding(.vertical, LayoutConstants.spaceMD)
                .transition(.opacity)
            }

            if showResults {
                resultsOverlay
                    .transition(.opacity)
            }

            // "Counting loot..." interstitial while submitting
            if gameEnded && !showResults {
                submittingOverlay
                    .transition(.opacity)
            }
        }
        .animation(MotionConstants.smooth, value: showResults)
        .animation(MotionConstants.smooth, value: gameEnded)
        .onAppear {
            startedAt = Date()
            lastTick = startedAt
            lastSpawn = startedAt
            // Preload minigame SFX for instant playback
            SFXManager.shared.preload([.coinsJingle, .magicShimmer, .uiRewardClaim])
        }
        .onReceive(ticker) { now in
            guard !gameEnded else { return }
            tick(now: now)
        }
        .forgedDialog(
            "Skip the Bonus Round?",
            isPresented: $showSkipConfirm,
            medal: .flag,
            message: "The bonus run is optional — your cart's gold stays safe. You only give up the bonus.",
            actions: [
                ForgedDialogAction(title: "Skip", role: .destructive) {
                    Task { await submit(skipped: true) }
                },
                .cancel("Keep Playing"),
            ]
        )
    }

    // MARK: - Subviews

    private var background: some View {
        GeometryReader { geo in
            ZStack {
                Image(session.shaftKey.backgroundAssetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                // 3× darker than the previous 0.55 → 0.85 gradient:
                // image visibility reduced from ~45%/15% → ~15%/5%, so the
                // playfield reads as a mood-lit cavern rather than a lit scene.
                LinearGradient(
                    colors: [
                        DarkFantasyTheme.bgPrimary.opacity(0.6),
                        DarkFantasyTheme.bgPrimary.opacity(0.85),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }

    /// One forged panel (the kit's «Плита»): the hourglass and the time on the
    /// left, the coin and the catch on the right (coins fly to it), the bonus
    /// bar under them.
    private var topHud: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image("icon-hourglass")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 34, height: 34)
                    .rotationEffect(.degrees(remainingSec < 10 ? (Int(remainingSec) % 2 == 0 ? -8 : 8) : 0))
                    .animation(MotionConstants.snappy, value: Int(remainingSec))
                    .accessibilityHidden(true)
                Text("\(Int(max(0, remainingSec).rounded(.up)))s")
                    .font(DarkFantasyTheme.numeralLarge)
                    .foregroundStyle(timerColor)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(MotionConstants.smooth, value: Int(remainingSec))
                    .accessibilityLabel("\(Int(max(0, remainingSec).rounded(.up))) seconds left")
                Spacer()
                // Caught counter — anchor for coin-fly target
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image("icon-gold")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 34, height: 34)
                        .scaleEffect(counterHop ? 1.18 : 1)
                        .animation(MotionConstants.snappy, value: counterHop)
                        .background(
                            GeometryReader { proxy in
                                Color.clear.preference(
                                    key: GoldCounterAnchorKey.self,
                                    value: proxy.frame(in: .global).center
                                )
                            }
                        )
                        .accessibilityHidden(true)
                    Text("\(caughtCount)")
                        .font(DarkFantasyTheme.numeralLarge)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(MotionConstants.smooth, value: caughtCount)
                    Text("/\(spawnedCount)")
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Caught \(caughtCount) of \(spawnedCount)")
            }
            ForgedDivider(showsBoss: false, railHeight: 6)
            CapMeterView(filled: min(caughtGold, session.capGold), total: session.capGold)
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.vertical, LayoutConstants.spaceMD)
        .forgedPanel(glow: remainingSec < 10 ? DarkFantasyTheme.danger.opacity(0.45) : .clear)
        .onPreferenceChange(GoldCounterAnchorKey.self) { point in
            if let point { goldCounterPosition = point }
        }
    }

    private var timerColor: Color {
        if remainingSec < 5 { return DarkFantasyTheme.danger }
        if remainingSec < 10 { return DarkFantasyTheme.goldBright }
        return DarkFantasyTheme.textPrimary
    }

    private var playField: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(drops) { drop in
                    if !drop.caught {
                        dropView(drop, in: proxy.size)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func dropView(_ drop: FallingDrop, in size: CGSize) -> some View {
        let now = Date()
        let progress = drop.progress(at: now)
        let y = -40 + progress * (size.height + 80)
        let x = drop.xFraction * size.width
        // Each drop tumbles as it falls (its own speed and way, from its id)
        // and leaves a fading trail of itself behind.
        let seed = Double(abs(drop.id.hashValue % 1000)) / 1000
        let spin = (seed < 0.5 ? -1.0 : 1.0) * (220 + 260 * seed) * Double(progress)
        let wobble = sin(Double(progress) * 9 + seed * 6) * 10
        ZStack {
            ForEach(1..<4, id: \.self) { k in
                dropArt(drop)
                    .opacity(0.22 / Double(k))
                    .scaleEffect(1 - 0.08 * CGFloat(k))
                    .offset(y: -CGFloat(k) * 13)
                    .rotationEffect(.degrees(spin - Double(k) * 18))
                    .blur(radius: CGFloat(k))
            }
            dropArt(drop)
                .rotation3DEffect(.degrees(wobble * 3), axis: (x: 0, y: 1, z: 0))
                .rotationEffect(.degrees(spin * 0.35))
            // A glint runs over the rare ones.
            if drop.isRare {
                Image("fx-sparks")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 70, height: 70)
                    .rotationEffect(.degrees(spin * 1.4))
                    .opacity(0.55 + 0.35 * sin(Double(progress) * 30))
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: 72, height: 72)
        .contentShape(Rectangle())
        .onTapGesture {
            catchDrop(drop.id, at: CGPoint(x: x, y: y))
        }
        // Grace zone: allow tapping slightly past the bottom (progress 1.05)
        .allowsHitTesting(progress < 1.05)
        .position(x: x, y: y)
    }

    @ViewBuilder
    private func dropArt(_ drop: FallingDrop) -> some View {
        switch drop.kind {
        case .gold(let value): goldDropView(value: value)
        case .gem: gemDropView
        }
    }

    private func goldDropView(value: Int) -> some View {
        let (assetName, size) = goldDropAsset(for: value)
        return Image(assetName)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .shadow(
                color: value >= 5
                    ? DarkFantasyTheme.goldBright.opacity(0.7)
                    : DarkFantasyTheme.gold.opacity(0.5),
                radius: value >= 5 ? 14 : 8,
                y: 4
            )
    }

    /// Maps gold drop value → asset name + display size. Tiered from single
    /// coin to progressively larger gold bags for higher-value drops.
    private func goldDropAsset(for value: Int) -> (String, CGFloat) {
        switch value {
        case ...2:  return ("relic_old_coin",    LayoutConstants.mineDropCoinSize)
        case 3:     return ("shop-gold-tier1",   LayoutConstants.mineDropBagSmSize)
        case 4...5: return ("shop-gold-tier2",   LayoutConstants.mineDropBagMdSize)
        default:    return ("shop-gold-tier3",   LayoutConstants.mineDropBagLgSize)
        }
    }

    private var gemDropView: some View {
        Image("icon-gems")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: LayoutConstants.mineDropGemSize, height: LayoutConstants.mineDropGemSize)
            .shadow(color: DarkFantasyTheme.cyan.opacity(0.55), radius: 12, y: 4)
    }

    // MARK: - Submitting interstitial

    private var submittingOverlay: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            ProgressView()
                .tint(DarkFantasyTheme.gold)
            Text("Counting Loot...")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.gold)
                .tracking(0.5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DarkFantasyTheme.bgPrimary.opacity(0.8).ignoresSafeArea())
    }

    // MARK: - Results overlay

    private var accuracy: Int {
        guard spawnedCount > 0 else { return 0 }
        return Int((Double(caughtCount) / Double(spawnedCount) * 100).rounded())
    }

    private var totalGold: Int { session.passiveGoldAmount + awardedGold }

    /// The chest bursts open, coins fountain out of it, the haul is counted
    /// row by row on forged tiles and the total rolls up on the gold plate.
    private var resultsOverlay: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            Spacer(minLength: 0)

            // Phase 1–2: the chest and its fountain, the ribbon over it
            ZStack {
                if resultsPhase >= 1 {
                    Image("fx-ring")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 260, height: 260)
                        .blendMode(.plusLighter)
                        .opacity(0.55)
                        .rotationEffect(.degrees(resultsPhase >= 2 ? 40 : 0))
                        .animation(.easeOut(duration: 1.6), value: resultsPhase)
                        .accessibilityHidden(true)
                    LootFountainView(burst: resultsPhase >= 2)
                        .frame(width: 320, height: 240)
                        .accessibilityHidden(true)
                    Image("mine-chest-open")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 150, height: 150)
                        .scaleEffect(resultsPhase >= 2 ? 1 : 0.6)
                        .offset(y: resultsPhase >= 2 ? 0 : 30)
                        .animation(MotionConstants.springBouncy, value: resultsPhase)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
            }
            .frame(height: 200)

            if resultsPhase >= 2 {
                HeroNameRibbon(text: "Loot!", width: 240)
                    .transition(.opacity.combined(with: .offset(y: -12)))
                    .accessibilityAddTraits(.isHeader)
            }

            // Phase 3: accuracy on a small plate
            if resultsPhase >= 3 {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text("Accuracy")
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .tracking(1.2)
                    Text("\(accuracy)%")
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                    Text("\(caughtCount)/\(spawnedCount)")
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                    if combo >= 3 {
                        Text("· COMBO x\(combo)")
                            .font(DarkFantasyTheme.badge)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceLG)
                .padding(.vertical, LayoutConstants.spaceSM)
                .forgedPanel(small: true)
                .transition(.opacity)
            }

            // Phase 4: the haul, row by row
            if resultsPhase >= 4 {
                VStack(spacing: LayoutConstants.spaceSM) {
                    resultRow(icon: "shop-gold-tier1", label: "Passive income",
                              value: "+\(session.passiveGoldAmount)", color: DarkFantasyTheme.textPrimary)
                    resultRow(icon: "shop-gold-tier2",
                              label: awardedGold >= session.capGold ? "Bonus gold · cap" : "Bonus gold",
                              value: "+\(awardedGold)", color: DarkFantasyTheme.goldBright)
                    if awardedGems > 0 {
                        resultRow(icon: "icon-gems", label: "Bonus gems",
                                  value: "+\(awardedGems)", color: DarkFantasyTheme.cyan)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceSM)
                .transition(.opacity.combined(with: .offset(y: 16)))
            }

            // Phase 5: the total rolls up on the gold plate
            if resultsPhase >= 5 {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image("icon-gold")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                        .accessibilityHidden(true)
                    Text("Total")
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.textOnGold)
                        .tracking(0.5)
                    Spacer()
                    Text("+\(shownTotal)")
                        .font(DarkFantasyTheme.numeralHuge)
                        .foregroundStyle(DarkFantasyTheme.textOnGold)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, LayoutConstants.spaceXL)
                .frame(height: 64)
                .background(ForgedPlate(family: .gold, state: .normal))
                .padding(.horizontal, LayoutConstants.spaceSM)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Total gold \(totalGold)")
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                .onAppear { rollTotal() }
            }

            // Submit failed — say so instead of showing rewards that were
            // never credited. The rows above fall back to the local tally when
            // the server never answered, which reads as a promise.
            if resultsPhase >= 4 && serverResponse == nil {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(DarkFantasyTheme.textDanger)
                    Text("Not saved — connection lost. Your mine keeps the gold; try collecting again.")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textDanger)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, LayoutConstants.spaceMD)
                .transition(.opacity)
            }

            // Phase 6: Collect button
            if resultsPhase >= 6 {
                Button {
                    if let response = serverResponse {
                        onFinish(response)
                    }
                    dismiss()
                } label: {
                    Text("Collect")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .padding(.horizontal, LayoutConstants.spaceLG)
                .transition(.opacity)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .background(
            DarkFantasyTheme.bgAbyss.opacity(0.82)
                .ignoresSafeArea()
        )
        .onAppear {
            startResultsEntrance()
        }
    }

    /// The total counts up from 0 in ~0.9 s, a coin chink per step.
    private func rollTotal() {
        let target = totalGold
        let steps = 14
        for k in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06 * Double(k)) {
                withAnimation(.easeOut(duration: 0.08)) {
                    shownTotal = Int((Double(target) * Double(k) / Double(steps)).rounded())
                }
                if k % 4 == 0 { HapticManager.light() }
                if k == steps { SFXManager.shared.play(.coinsJingle) }
            }
        }
    }

    @ViewBuilder
    private func resultRow(
        icon: String?,
        label: String,
        value: String,
        color: Color
    ) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if let icon {
                Image(icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
            }
            Text(label)
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
            Text(value)
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.vertical, LayoutConstants.spaceSM)
        .forgedPanel(small: true)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Results entrance animation

    private func startResultsEntrance() {
        SFXManager.shared.play(.uiRewardClaim)
        HapticManager.success()

        let delays: [Double] = [0.1, 0.35, 0.8, 1.1, 1.5, 2.2]
        for (phase, delay) in delays.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(MotionConstants.smooth) {
                    resultsPhase = phase + 1
                }
            }
        }
    }

    // MARK: - Game loop

    private func tick(now: Date) {
        let elapsedTotal = now.timeIntervalSince(startedAt)
        remainingSec = max(0, totalSec - elapsedTotal)

        // Check wave transitions
        let newWave = MinigameWave.current(elapsed: elapsedTotal)
        if newWave != currentWave {
            currentWave = newWave
            if let banner = newWave.bannerText {
                waveBannerText = banner
                withAnimation(MotionConstants.smooth) {
                    showWaveBanner = true
                }
                // SFX for wave transition
                SFXManager.shared.play(.magicShimmer)
                HapticManager.medium()
            }
        }

        // Remove expired drops that were not caught → trigger near-miss.
        let expiredUncaught = drops.filter { !$0.caught && $0.progress(at: now) >= 1.0 }
        if !expiredUncaught.isEmpty {
            combo = 0 // Reset combo on miss
            showNearMissFlash = true
        }
        drops.removeAll { !$0.caught && $0.progress(at: now) >= 1.0 }

        // Spawn new drop on cadence, bounded by maxSpawns.
        if remainingSec > 0 && spawnedCount < maxSpawns {
            if now.timeIntervalSince(lastSpawn) >= currentWave.spawnInterval {
                let x = CGFloat.random(in: 0.1...0.9)
                drops.append(FallingDrop.random(
                    xFraction: x,
                    spawnedAt: now,
                    wave: currentWave
                ))
                spawnedCount += 1
                lastSpawn = now
            }
        }

        // Clean up expired catch effects
        catchEffects.removeAll { now.timeIntervalSince($0.spawnedAt) > $0.lifetime }

        // End of session.
        if remainingSec <= 0 && !gameEnded {
            endGame()
        }

        lastTick = now
    }

    // MARK: - Catch logic

    private func catchDrop(_ id: UUID, at position: CGPoint) {
        guard let idx = drops.firstIndex(where: { $0.id == id && !$0.caught }) else { return }
        let drop = drops[idx]
        drops[idx].caught = true
        caughtCount += 1
        combo += 1

        switch drop.kind {
        case .gold(let v):
            caughtGold = min(caughtGold + v, session.passiveGoldAmount)
        case .gem:
            caughtGems = min(caughtGems + 1, session.gemCap)
        }

        // Spawn catch effect
        catchEffects.append(CatchEffect(
            position: position,
            kind: drop.kind,
            isRare: drop.isRare,
            spawnedAt: Date()
        ))

        // The flying coin lands on the counter ~0.45 s later: the coin hops.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            counterHop = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { counterHop = false }
        }

        // SFX + haptics (tiered by rarity)
        if drop.isRare {
            SFXManager.shared.play(.magicShimmer)
            HapticManager.medium()
            showRareCatchFlash = true
        } else {
            SFXManager.shared.play(.coinsJingle)
            HapticManager.light()
        }

        // Combo SFX at milestones
        if combo == 5 || combo == 10 || combo == 15 || combo == 20 {
            HapticManager.coinCascade(count: min(combo, 8))
        }
    }

    // MARK: - End game

    private func endGame() {
        gameEnded = true
        // Fade out remaining drops
        withAnimation(.easeOut(duration: 0.3)) {
            endFadeOpacity = 0
        }
        // Submit to server
        Task { await submit(skipped: false) }
    }

    // MARK: - Submit

    private func submit(skipped: Bool) async {
        guard !isSubmitting else { return }
        isSubmitting = true
        gameEnded = true

        do {
            let data: GoldMineSlotMinigameSubmitResponse = try await APIClient.shared.post(
                APIEndpoints.goldMineSlotMinigameSubmit,
                body: GoldMineSlotMinigameSubmitRequest(
                    characterId: character?.id ?? "",
                    slotIndex: session.slotIndex,
                    sessionId: session.id,
                    caughtCount: caughtCount,
                    spawnedCount: spawnedCount,
                    goldClaimedInSession: caughtGold,
                    gemsClaimedInSession: caughtGems,
                    skipped: skipped
                )
            )
            HapticManager.success()
            serverResponse = data
            showResults = true
        } catch {
            // On error, still show results with local data so the player
            // sees what they caught. Collect button will dismiss without
            // calling onFinish (serverResponse is nil).
            showResults = true
        }
    }
}

// MARK: - Gold Counter Anchor Preference Key

private struct GoldCounterAnchorKey: PreferenceKey {
    static let defaultValue: CGPoint? = nil
    static func reduce(value: inout CGPoint?, nextValue: () -> CGPoint?) {
        if let next = nextValue() { value = next }
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

// MARK: - Loot fountain

/// Coins and a few gems leap out of the opened chest and fall back past it —
/// a one-shot burst drawn on a timeline (no state per coin).
private struct LootFountainView: View {
    let burst: Bool
    @State private var startedAt: Date?

    private struct Coin { let vx: Double; let vy: Double; let spin: Double; let size: Double; let delay: Double; let gem: Bool }
    private static let coins: [Coin] = (0..<26).map { i in
        let r = Double((i * 7919) % 1000) / 1000
        let q = Double((i * 104729) % 1000) / 1000
        return Coin(vx: (r - 0.5) * 300, vy: -(260 + 200 * q), spin: (q - 0.5) * 900,
                    size: 20 + 16 * r, delay: Double(i % 9) * 0.045, gem: i % 9 == 4)
    }

    var body: some View {
        TimelineView(.animation(paused: startedAt == nil)) { context in
            Canvas { gc, size in
                guard let startedAt else { return }
                let t = context.date.timeIntervalSince(startedAt)
                let coin = gc.resolve(Image("relic_old_coin"))
                let gem = gc.resolve(Image("icon-gems"))
                for c in Self.coins {
                    let lt = t - c.delay
                    guard lt > 0, lt < 1.8 else { continue }
                    let x = size.width / 2 + c.vx * lt
                    let y = size.height * 0.62 + c.vy * lt + 0.5 * 620 * lt * lt
                    var g = gc
                    g.opacity = max(0, min(1, (1.8 - lt) / 0.5))
                    g.translateBy(x: x, y: y)
                    g.rotate(by: .degrees(c.spin * lt))
                    let rect = CGRect(x: -c.size / 2, y: -c.size / 2, width: c.size, height: c.size)
                    g.draw(c.gem ? gem : coin, in: rect)
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: burst) { _, on in
            if on, startedAt == nil, !UIAccessibility.isReduceMotionEnabled {
                startedAt = Date()
                SFXManager.shared.play(.coinsJingle)
                HapticManager.coinCascade(count: 6)
            }
        }
    }
}
