import SwiftUI

struct CombatDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var viewModel: CombatViewModel?
    @State private var screenShake: CGFloat = 0
    @State private var critFlashOpacity: Double = 0
    @State private var animatePulse = false
    @State private var showForfeitConfirmation = false
    @State private var playTask: Task<Void, Never>?

    /// Preparation had no way out: if `appState.combatData` never arrived the
    /// screen pulsed "PREPARING BATTLE" forever, with no back button (the view
    /// hides the nav bar). The arena path is guarded — BattlePreloader returns
    /// nil and navigation never happens — but the dungeon and rush paths push
    /// this screen and set the data separately, so a failure there stranded the
    /// player. After this timeout the screen offers retry and a way back.
    @State private var preparationTimedOut = false
    @State private var preparationTimeoutTask: Task<Void, Never>?

    private static let preparationTimeout: Duration = .seconds(12)

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()

            if let vm = viewModel {
                VStack(spacing: 0) {
                    // Round Header
                    roundHeader(vm)

                    // Battle Area with fighters
                    battleArea(vm)

                    // Action Indicators (Attack / Defend zones)
                    if !vm.isFinished {
                        actionIndicators(vm)
                    }

                    // Combat Log
                    combatLogPanel(vm)

                    // Bottom Controls (1X, 2X, SKIP or CONTINUE)
                    bottomBar(vm)
                }
                .offset(x: screenShake)

                // PNG FX Image Layer (between UI and particles)
                CombatFXImageOverlay(fxManager: vm.fxImageManager)

                // VFX Particle Layer (above PNG FX, below popups)
                CombatVFXOverlay(
                    vfxManager: vm.vfxManager,
                    speedMultiplier: vm.speedMultiplier
                )

                // Damage Popups Overlay
                damagePopupsOverlay(vm)

                // Crit flash overlay (brief red flash on critical hits)
                Rectangle()
                    .fill(DarkFantasyTheme.danger)
                    .opacity(critFlashOpacity)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                // Victory/Defeat tint
                if vm.isFinished {
                    Rectangle()
                        .fill(vm.combatData.result.isWin
                              ? DarkFantasyTheme.goldBright.opacity(0.06)
                              : DarkFantasyTheme.danger.opacity(0.06))
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            } else if preparationTimedOut {
                ErrorStateView.battleInit {
                    preparationTimedOut = false
                    startPreparationTimeout()
                    setupCombatIfReady()
                }
            } else {
                preparationView
            }
        }
        .navigationBarHidden(true)
        .confirmationDialog(
            "FORFEIT BATTLE",
            isPresented: $showForfeitConfirmation,
            titleVisibility: .visible
        ) {
            Button("Forfeit", role: .destructive) {
                viewModel?.forfeit()
            }
            Button("Keep Fighting", role: .cancel) {}
        } message: {
            Text("You will lose the battle and any rewards. Are you sure?")
        }
        .onAppear {
            SFXManager.shared.play(.gongHit)
            AmbientManager.shared.setZone(.arenaFight)
            setupCombatIfReady()
            startPreparationTimeout()
        }
        .onDisappear {
            // D02 FIX (2026-04-13): cancel playTask when the combat SCREEN goes
            // away, not when the preparation sub-view disappears. Attaching
            // this to preparationView.onDisappear killed the animation the
            // instant the battle UI swapped in — every fight opened to an
            // already-finished log. See finishCombat() fallback.
            playTask?.cancel()
            playTask = nil
            preparationTimeoutTask?.cancel()
            preparationTimeoutTask = nil
            // Tells an in-flight arena prepare the player has left.
            appState.combatScreenToken = nil
        }
        .onChange(of: appState.combatData != nil) { _, hasData in
            if hasData {
                setupCombatIfReady()
            }
        }
    }

    // MARK: - Combat Event Handler (haptics + shake + flash)

    private func handleCombatEvent(_ event: CombatViewModel.CombatEventType) {
        switch event {
        case .crit:
            // Heavy haptic + extended shake + red flash
            HapticManager.heavy()
            triggerScreenShake(magnitude: 14, cycles: 4)
            triggerCritFlash()
        case .hit:
            // Medium haptic + standard shake
            HapticManager.medium()
            triggerScreenShake(magnitude: MotionConstants.shakeIntensity, cycles: MotionConstants.shakeCycles)
        case .block:
            // Light haptic + mild shake
            HapticManager.light()
            triggerScreenShake(magnitude: MotionConstants.shakeLightIntensity, cycles: 2)
        case .dodge:
            // Selection haptic only — no shake (they dodged!)
            HapticManager.selection()
        case .miss:
            // No haptic — whiff feel
            break
        }
    }

    private func triggerScreenShake(magnitude: CGFloat, cycles: Int) {
        let stepDuration: Double = MotionConstants.shakeDuration / Double(cycles * 2)
        var delay: Double = 0

        for i in 0..<cycles {
            let fraction = 1.0 - (CGFloat(i) / CGFloat(cycles)) // diminishes each cycle
            let mag = magnitude * fraction

            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.linear(duration: stepDuration)) { screenShake = mag }
            }
            delay += stepDuration

            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.linear(duration: stepDuration)) { screenShake = -mag * 0.7 }
            }
            delay += stepDuration
        }

        // Settle to zero
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation(.linear(duration: stepDuration)) { screenShake = 0 }
        }
    }

    private func triggerCritFlash() {
        withAnimation(.easeIn(duration: 0.05)) {
            critFlashOpacity = 0.3
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.easeOut(duration: MotionConstants.instant)) {
                critFlashOpacity = 0
            }
        }
    }

    // MARK: - Enemy Portrait Lookup
    //
    // Boss/rush portrait resolution lives in `EnemyPortraitResolver` so the
    // interactive battle screen can render the same enemy art instead of
    // falling back to a class icon. See `EnemyPortraitResolver.swift`.

    @MainActor
    private func bossPortraitImage(for name: String) -> String? {
        EnemyPortraitResolver.bossPortraitImage(for: name, cache: cache)
    }

    @MainActor
    private func rushEnemyPortrait(for name: String) -> String? {
        EnemyPortraitResolver.rushEnemyPortrait(for: name)
    }

    // MARK: - Setup

    private func setupCombatIfReady() {
        guard let data = appState.combatData, viewModel == nil else { return }
        let vm = CombatViewModel(appState: appState, combatData: data)
        vm.onCombatEvent = { event in self.handleCombatEvent(event) }
        viewModel = vm
        playTask = Task { await vm.play() }
        preparationTimeoutTask?.cancel()
        preparationTimeoutTask = nil
    }

    /// Arms the preparation timeout. Cancelled as soon as combat data lands.
    @MainActor
    private func startPreparationTimeout() {
        guard appState.combatData == nil else { return }
        preparationTimeoutTask?.cancel()
        preparationTimeoutTask = Task { @MainActor in
            try? await Task.sleep(for: Self.preparationTimeout)
            guard !Task.isCancelled else { return }
            if appState.combatData == nil && viewModel == nil {
                preparationTimedOut = true
            }
        }
    }

    // MARK: - Preparation Animation

    @ViewBuilder
    private var preparationView: some View {
        VStack(spacing: LayoutConstants.spaceLG) {
            Spacer()

            // Pulsing swords icon
            GameGlyph(GameIcon.battle)
                .font(.system(size: 72)) // keep — SF Symbol decorative, no DS token for 72pt
                .shadow(color: DarkFantasyTheme.goldBright.opacity(0.5), radius: animatePulse ? 20 : 8)
                .animation(
                    MotionConstants.pulse,
                    value: animatePulse
                )

            Text("PREPARING BATTLE")
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .shadow(color: DarkFantasyTheme.goldBright.opacity(0.3), radius: 12)

            // Animated loading dots
            HStack(spacing: LayoutConstants.spaceSM) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(DarkFantasyTheme.gold)
                        .frame(width: 8, height: 8)
                        .opacity(animatePulse ? 1 : 0.3)
                        .animation(
                            .easeInOut(duration: MotionConstants.tickUpDuration)
                                .repeatForever(autoreverses: true)
                                .delay(Double(i) * 0.15),
                            value: animatePulse
                        )
                }
            }

            Spacer()
        }
        .onAppear { animatePulse = true }
        .onDisappear {
            animatePulse = false
        }
    }

    // MARK: - Round Header

    @ViewBuilder
    private func roundHeader(_ vm: CombatViewModel) -> some View {
        Text(vm.turnLabel)
            .font(vm.isFinished ? DarkFantasyTheme.title : DarkFantasyTheme.section)
            .foregroundStyle(vm.turnLabelColor)
            .shadow(color: vm.turnLabelColor.opacity(0.4), radius: 8)
            .padding(.top, LayoutConstants.spaceLG)
            .padding(.bottom, LayoutConstants.spaceSM)
    }

    // MARK: - Battle Area

    @ViewBuilder
    private func battleArea(_ vm: CombatViewModel) -> some View {
        HStack(alignment: .top, spacing: 0) {
            // Player Side
            fighterPanel(
                fighter: vm.combatData.player,
                currentHp: vm.playerHp,
                maxHp: vm.playerMaxHp,
                slideX: vm.playerSlideX,
                isFlashing: vm.playerFlash,
                statuses: vm.playerStatuses,
                isPlayer: true
            )

            // VS label
            Text("VS")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .padding(.top, LayoutConstants.combatVsTopInset)

            // Enemy Side
            fighterPanel(
                fighter: vm.combatData.enemy,
                currentHp: vm.enemyHp,
                maxHp: vm.enemyMaxHp,
                slideX: vm.enemySlideX,
                isFlashing: vm.enemyFlash,
                statuses: vm.enemyStatuses,
                isPlayer: false
            )
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Fighter Panel

    @ViewBuilder
    private func fighterPanel(
        fighter: CombatFighter,
        currentHp: Int,
        maxHp: Int,
        slideX: CGFloat,
        isFlashing: Bool,
        statuses: [StatusEffect],
        isPlayer: Bool
    ) -> some View {
        let borderColor = isPlayer ? DarkFantasyTheme.success : DarkFantasyTheme.danger

        VStack(spacing: LayoutConstants.spaceSM) {
            // YOU / ENEMY label
            Text(isPlayer ? "YOU" : "ENEMY")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(borderColor)

            // Avatar box with colored border
            ZStack {
                RadialGlowBackground(
                    baseColor: DarkFantasyTheme.bgSecondary,
                    glowColor: DarkFantasyTheme.bgTertiary,
                    glowIntensity: 0.3,
                    cornerRadius: LayoutConstants.panelRadius
                )

                GeometryReader { geo in
                    let side = min(geo.size.width, geo.size.height)

                    if !isPlayer, let bossPortrait = bossPortraitImage(for: fighter.characterName),
                       UIImage(named: bossPortrait) != nil {
                        // Dungeon boss portrait
                        Image(bossPortrait)
                            .resizable()
                            .scaledToFill()
                            .frame(width: side, height: side)
                            .scaleEffect(x: -1, y: 1)
                            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                    } else if !isPlayer, let rushPortrait = rushEnemyPortrait(for: fighter.characterName) {
                        // Rush enemy portrait (Flame Sprite, Cursed Bandit, etc.)
                        Image(rushPortrait)
                            .resizable()
                            .scaledToFill()
                            .frame(width: side, height: side)
                            .scaleEffect(x: -1, y: 1)
                            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                    } else {
                        // Player avatar or unknown enemy fallback
                        AvatarImageView(
                            skinKey: fighter.avatar,
                            characterClass: fighter.characterClass,
                            size: side
                        )
                        .scaleEffect(x: isPlayer ? 1 : -1, y: 1)
                        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                        .frame(width: side, height: side)
                    }
                }
            }
            .frame(width: 130, height: 130)
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.panelRadius)
                    .stroke(borderColor, lineWidth: 2.5)
            )
            .brightness(isFlashing ? 0.8 : 0)
            .offset(x: slideX)

            // Character Name
            Text(fighter.characterName.uppercased())
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            // Level + Class — BUG-28: use displayName (fantasy name) for
            // consistency with onboarding / Arena / Comparison (Assassin /
            // Guardian instead of raw Rogue / Tank).
            Text("Lv.\(fighter.level) \(fighter.characterClass.displayName)")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)

            // HP Bar
            VStack(spacing: LayoutConstants.space2XS) {
                HPBarView(currentHp: currentHp, maxHp: maxHp, size: .compact)
                    .accessibilityLabel("Health \(currentHp) of \(maxHp)")

                Text("\(currentHp)/\(maxHp)")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.hpBlood)
                    .contentTransition(.numericText())
                    .animation(MotionConstants.smooth, value: currentHp)
            }

            // Status Effects
            if !statuses.isEmpty {
                HStack(spacing: LayoutConstants.spaceXS) {
                    ForEach(statuses) { status in
                        HStack(spacing: LayoutConstants.space2XS) {
                            GameGlyph(status.icon)
                                .font(DarkFantasyTheme.body.weight(.semibold))
                            Text(status.abbreviation)
                                .font(DarkFantasyTheme.body.bold())
                        }
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .padding(.horizontal, LayoutConstants.spaceXS)
                        .padding(.vertical, LayoutConstants.space2XS)
                        .background(status.color.opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS))
                        .accessibilityLabel(status.name)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Action Indicators

    @ViewBuilder
    private func actionIndicators(_ vm: CombatViewModel) -> some View {
        HStack(spacing: LayoutConstants.spaceLG) {
            // Attack zone
            VStack(spacing: LayoutConstants.spaceXS) {
                Text("Attack")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                Text(vm.currentAttackZone ?? "—")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(zoneColor(vm.currentAttackZone))
                    .padding(.horizontal, LayoutConstants.spaceMS)
                    .padding(.vertical, LayoutConstants.spaceXS)
                    .background(
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                            .stroke(zoneColor(vm.currentAttackZone).opacity(0.5), lineWidth: 1)
                    )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LayoutConstants.spaceMS)
            .background(DarkFantasyTheme.bgSecondary.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.panelRadius))

            // Defend zone
            VStack(spacing: LayoutConstants.spaceXS) {
                Text("Defend")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                Text(vm.currentDefendZone ?? "—")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(zoneColor(vm.currentDefendZone))
                    .padding(.horizontal, LayoutConstants.spaceMS)
                    .padding(.vertical, LayoutConstants.spaceXS)
                    .background(
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                            .stroke(zoneColor(vm.currentDefendZone).opacity(0.5), lineWidth: 1)
                    )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LayoutConstants.spaceMS)
            .background(DarkFantasyTheme.bgSecondary.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.panelRadius))
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceSM)
    }

    private func zoneColor(_ zone: String?) -> Color {
        switch zone?.uppercased() {
        case "HEAD": DarkFantasyTheme.zoneHead
        case "CHEST": DarkFantasyTheme.zoneChest
        case "LEGS": DarkFantasyTheme.zoneLegs
        default: DarkFantasyTheme.textTertiary
        }
    }

    // MARK: - Combat Log Panel

    @ViewBuilder
    private func combatLogPanel(_ vm: CombatViewModel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("COMBAT LOG")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.danger)
                .padding(.bottom, LayoutConstants.spaceSM)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(vm.visibleLogEntries) { entry in
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(spacing: LayoutConstants.spaceXS) {
                                    Text(entry.text)
                                        .font(DarkFantasyTheme.body)
                                        .foregroundStyle(DarkFantasyTheme.textSecondary)

                                    Text("→")
                                        .font(DarkFantasyTheme.body)
                                        .foregroundStyle(DarkFantasyTheme.textTertiary)

                                    Text(entry.result)
                                        .font(DarkFantasyTheme.body.bold())
                                        .foregroundStyle(entry.resultColor)

                                    if let label = entry.damageTypeLabel, let color = entry.damageTypeColor {
                                        HStack(spacing: LayoutConstants.space2XS) {
                                            if let icon = entry.damageTypeIcon {
                                                GameGlyph(icon)
                                                    .font(DarkFantasyTheme.body.weight(.semibold))
                                            }
                                            Text(label)
                                                .font(DarkFantasyTheme.body.bold())
                                        }
                                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                                        .padding(.horizontal, LayoutConstants.spaceXS)
                                        .padding(.vertical, LayoutConstants.space2XS)
                                        .background(color.opacity(0.7))
                                        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS))
                                    }
                                }
                                .padding(.vertical, LayoutConstants.spaceXS)

                                EtchedGroove()
                            }
                            .id(entry.id)
                        }
                    }
                }
                .onChange(of: vm.visibleLogEntries.count) { _, _ in
                    DispatchQueue.main.async {
                        if let last = vm.visibleLogEntries.last {
                            withAnimation(MotionConstants.snappy) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .padding(LayoutConstants.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.cardRadius
            )
        )
        .surfaceLighting(cornerRadius: LayoutConstants.cardRadius, topHighlight: 0.06, bottomShadow: 0.10)
        .innerBorder(cornerRadius: LayoutConstants.cardRadius - 2, inset: 2, color: DarkFantasyTheme.danger.opacity(0.08))
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
        .cornerBrackets(color: DarkFantasyTheme.danger.opacity(0.3), length: 12, thickness: 1.5)
        .cardShadow()
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceSM)
        .frame(maxHeight: .infinity)
    }

    // MARK: - Bottom Bar

    @ViewBuilder
    private func bottomBar(_ vm: CombatViewModel) -> some View {
        if vm.isFinished {
            Button {
                Task { await vm.goToResult() }
            } label: {
                if vm.isNavigatingToResult {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        ForgedCogLoader()
                            .tint(DarkFantasyTheme.textOnGold)
                        Text("LOADING...")
                    }
                } else {
                    Text("CONTINUE")
                }
            }
            .buttonStyle(.primary)
            .disabled(vm.isNavigatingToResult)
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceMD)
        } else {
            HStack(spacing: LayoutConstants.spaceSM) {
                // 1X button
                Button {
                    if vm.speedMode != 0 { vm.toggleSpeed() }
                } label: {
                    Text("1X")
                }
                .buttonStyle(.combatToggle(isActive: vm.speedMode == 0))
                .accessibilityLabel("Normal speed 1X")

                // 2X button
                Button {
                    if vm.speedMode != 1 { vm.toggleSpeed() }
                } label: {
                    Text("2X")
                }
                .buttonStyle(.combatToggle(isActive: vm.speedMode == 1))
                .accessibilityLabel("Fast speed 2X")

                // SKIP button
                Button {
                    vm.skip()
                } label: {
                    Text("SKIP")
                }
                .buttonStyle(.combatControl)
                .accessibilityLabel("Skip battle")

                // FORFEIT button
                Button {
                    showForfeitConfirmation = true
                } label: {
                    Image(systemName: "flag.fill")
                        .font(DarkFantasyTheme.body)
                }
                .buttonStyle(.combatForfeit)
                .accessibilityLabel("Forfeit battle")
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceMD)
        }
    }

    // MARK: - Damage Popups

    @ViewBuilder
    private func damagePopupsOverlay(_ vm: CombatViewModel) -> some View {
        GeometryReader { geo in
            ForEach(vm.damagePopups) { popup in
                DamagePopupBubble(popup: popup)
                    .position(
                        x: popup.onDefender
                            ? geo.size.width * 0.25
                            : geo.size.width * 0.75,
                        y: geo.size.height * 0.3
                    )
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Damage Popup Bubble

struct DamagePopupBubble: View {
    let popup: DamagePopup
    @State private var offsetY: CGFloat = 0
    @State private var opacity: Double = 1
    @State private var scale: CGFloat = 1

    var body: some View {
        Text(popup.text)
            .font(popup.isCrit ? DarkFantasyTheme.cinematicTitle : DarkFantasyTheme.section)
            .foregroundStyle(popup.color)
            .shadow(color: popup.color.opacity(0.5), radius: 4)
            .scaleEffect(scale)
            .offset(y: offsetY)
            .opacity(opacity)
            .onAppear {
                if popup.isCrit {
                    scale = 1.5
                    withAnimation(.easeOut(duration: 0.3)) {
                        scale = 1.0
                    }
                }
                withAnimation(.easeOut(duration: MotionConstants.tickUpLong)) {
                    offsetY = -70
                }
                withAnimation(.easeIn(duration: 0.4).delay(0.4)) {
                    opacity = 0
                }
            }
    }
}
