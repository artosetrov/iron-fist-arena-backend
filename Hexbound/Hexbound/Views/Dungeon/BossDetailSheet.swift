import SwiftUI

/// Boss dossier — opened from the dungeon stage (tap the boss or the dossier
/// button). Always a NavigationStack push; the name is historical.
///
/// Layout (2026-12-20, canvas board Б2): the boss in a painted card frame over
/// its pit, its level in the frame's socket; SPARRING / BOSS and the stage on
/// plates, the name, HP / level / energy on small forged panels, the hook line
/// and the lore on parchment ("Read more" expands), possible loot under a
/// forged header, FIGHT pinned at the bottom.
/// The old blurred full-screen backdrop was `scaledToFill` without a clip
/// and widened the whole screen, pushing the lore off the right edge.
struct BossDetailSheet: View {
    let boss: BossInfo
    let state: BossState
    let bossIndex: Int
    let stamina: Int
    let energyCost: Int
    let isFighting: Bool
    let onFight: () -> Void
    let onLootTap: (LootPreview) -> Void
    var totalStages: Int = 10
    /// A dungeon run is open — energy was paid when it started, so this
    /// fight is free and the button shows no cost.
    var runActive: Bool = false

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var selectedLootForModal: LootPreview? = nil
    @State private var showLootModal = false
    @State private var loreExpanded = false

    private static let tileHeight: CGFloat = 64
    /// The boss's card: the painted frame (`card-frame-1`, 403 × 540) and its window.
    private static let cardWidth: CGFloat = 272
    private static var cardHeight: CGFloat { cardWidth * 540 / 403 }

    /// The dungeon this boss lives in — its pit is the backdrop.
    private var dungeonId: String? {
        EnemyPortraitResolver.dungeonId(forBossName: boss.name, cache: cache)
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgDungeonGradient.ignoresSafeArea()
            BossPitBackdrop(dungeonId: dungeonId, bossIndex: boss.id)
                .ignoresSafeArea()
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.82), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.4), location: 0.22),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.78), location: 0.5),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.95), location: 0.72)
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            ScrollView {
                VStack(spacing: 0) {
                    heroSection

                    VStack(spacing: LayoutConstants.sectionGap) {
                        statTiles
                        if state != .locked {
                            loreSection
                        }
                        if state != .locked {
                            powersSection
                        }
                        if !boss.loot.isEmpty {
                            lootSection
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.top, LayoutConstants.spaceMD)
                }
                .padding(.bottom, state == .current ? 112 : LayoutConstants.spaceLG)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)

            // Sticky fight button at bottom (only for current boss)
            if state == .current {
                VStack {
                    Spacer()
                    stickyFightButton
                }
                .ignoresSafeArea(.container, edges: .bottom)
            }

            // Fullscreen loading overlay when fight is in progress
            if isFighting {
                ZStack {
                    DarkFantasyTheme.bgAbyss.opacity(0.75)
                        .ignoresSafeArea()

                    VStack(spacing: LayoutConstants.spaceMD) {
                        HexPulseLoader(.standard, message: tr("PREPARING FOR BATTLE", "ГОТОВИМ БОЙ"))
                    }
                    .padding(LayoutConstants.spaceLG)
                    .forgedPanel(glow: DarkFantasyTheme.gold.opacity(0.18))
                }
                .transition(.opacity)
            }
        }
        // Loot detail modal — renders ON TOP of boss detail (FIX #4)
        .overlay {
            if showLootModal, let loot = selectedLootForModal {
                LootPreviewSheet(loot: loot, boss: loot.isTrophy ? boss : nil, onClose: {
                    withAnimation(MotionConstants.snappy) {
                        showLootModal = false
                    }
                })
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton { dismiss() }
            }
            .noGlassPlatter()
            ToolbarItem(placement: .navigationBarTrailing) {
                statusPill
            }
            .noGlassPlatter()
        }
    }

    // MARK: - Hero

    private var heroSection: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            bossCard
                .padding(.top, LayoutConstants.spaceSM)

            HStack(spacing: LayoutConstants.spaceSM) {
                Text(boss.isRealBoss ? tr("BOSS", "БОСС") : tr("SPARRING", "СПАРРИНГ"))
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(2)
                    .foregroundStyle(ForgedPlateFamily.crimson.ink)
                    .shadow(color: ForgedPlateFamily.crimson.inkShadow, radius: 0, y: 1)
                    .padding(.horizontal, LayoutConstants.spaceMD)
                    .frame(height: 30)
                    .background(ForgedPlate(family: .crimson))
                    .fixedSize()
                ForgedTag(text: tr("STAGE \(bossIndex + 1) OF \(totalStages)", "ЭТАП \(bossIndex + 1) ИЗ \(totalStages)"), ink: DarkFantasyTheme.gold, height: 30)
            }
            .padding(.top, LayoutConstants.spaceXS)

            Text(state == .locked ? "???" : boss.name)
                .font(DarkFantasyTheme.cinematicTitle)
                .tracking(0.5)
                .foregroundStyle(state == .current ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, LayoutConstants.screenPadding)
        }
        .accessibilityElement(children: .combine)
    }

    /// The boss in a painted card frame, over its pit; the level in the frame's socket.
    private var bossCard: some View {
        let w = Self.cardWidth
        let h = Self.cardHeight
        let window = CGRect(x: w * 0.196, y: h * 0.161, width: w * 0.605, height: h * 0.68)
        return ZStack(alignment: .topLeading) {
            BossPitBackdrop(dungeonId: dungeonId, bossIndex: boss.id)
                .frame(width: window.width + 8, height: window.height + 8)
                .clipped()
                .overlay(DarkFantasyTheme.bgAbyss.opacity(0.35))
                .offset(x: window.minX - 4, y: window.minY - 4)
            RadialGradient(colors: [DarkFantasyTheme.bossBorderPurple.opacity(state == .current ? 0.45 : 0.15), .clear],
                           center: .center, startRadius: 0, endRadius: window.width * 0.7)
                .frame(width: window.width, height: window.height)
                .offset(x: window.minX, y: window.minY)
            BossStageArt(boss: boss, style: BossArtStyle(state), light: DarkFantasyTheme.gold)
                .bossIdle(amplitude: state == .current ? 3 : 0)
                .frame(width: window.width + 36, height: window.height + 10)
                .offset(x: window.minX - 18, y: window.minY)
            Image("card-frame-1")
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: h)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 5)
                .allowsHitTesting(false)
            Text("\(boss.level)")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textOnGold)
                .frame(width: 38, height: 38)
                .background(Image("hero-level-seal").resizable().scaledToFit())
                .position(x: w * 0.147, y: h * 0.115)
                .accessibilityLabel(Text("Level \(boss.level)"))
        }
        .frame(width: w, height: h)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var statusPill: some View {
        switch state {
        case .defeated:
            ForgedTag(text: tr("Defeated", "Побеждён"), icon: "slot-seal-claimed", ink: DarkFantasyTheme.textStatusGood, height: 30)
        case .current:
            ForgedTag(text: tr("Ready to Fight", "Готов к бою"), ink: DarkFantasyTheme.textStatusGood, height: 30, dot: DarkFantasyTheme.success)
        case .locked:
            ForgedTag(text: tr("Locked", "Закрыто"), icon: "icon-padlock", ink: DarkFantasyTheme.textSecondary, height: 30)
        }
    }

    // MARK: - Stat Tiles

    private var statTiles: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            statTile(value: "\(boss.hp)", label: tr("HP", "Здоровье"), color: DarkFantasyTheme.diceSheetHitText)
            statTile(value: "\(boss.level)", label: tr("Level", "Уровень"), color: DarkFantasyTheme.goldBright, icon: "hero-level-seal")
            // A run already paid for costs nothing more: "20" stood here on the eighth boss too.
            statTile(value: runActive ? tr("Paid", "Оплачено") : "\(energyCost)", label: tr("Stamina", "Выносливость"), color: DarkFantasyTheme.xpRing, icon: "icon-stamina")
        }
    }

    private func statTile(value: String, label: String, color: Color, icon: String? = nil) -> some View {
        // By their ink: as line boxes the label stood on the panel's rim.
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceXS) {
                if let icon {
                    Image(icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                }
                Text(value)
                    .font(DarkFantasyTheme.numeralLarge)
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .inkLine(26 * DarkFantasyTheme.numeralCapHeight)
            }
            Text(label)
                .font(DarkFantasyTheme.diceRibbon)
                .tracking(2)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                .inkLine(16 * DarkFantasyTheme.numeralCapHeight)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, LayoutConstants.spaceSM)  // text stays off the panel's rails
        .frame(maxWidth: .infinity)
        .frame(height: Self.tileHeight + 8)
        .background(ForgedPanel(small: true))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Lore

    /// The lore without the hook line it usually starts with.
    private var loreBody: String {
        let full = boss.extendedLore
        let hook = boss.hookLine
        guard full.hasPrefix(hook) else { return full }
        return String(full.dropFirst(hook.count)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var loreSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            if !boss.hookLine.isEmpty {
                Text("\u{201C}\(boss.hookLine)\u{201D}")
                    .font(DarkFantasyTheme.body.italic())
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            }

            if !loreBody.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text(loreBody)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.scrollParchmentInk)
                        .lineSpacing(4)
                        .lineLimit(loreExpanded ? nil : 3)
                        .fixedSize(horizontal: false, vertical: true)

                    if loreBody.count > 140 {
                        Button {
                            withAnimation(.easeInOut(duration: MotionConstants.fast)) {
                                loreExpanded.toggle()
                            }
                        } label: {
                            Text(loreExpanded ? tr("Show less", "Свернуть") : tr("Read more", "Читать дальше"))
                                .underline()
                                .font(DarkFantasyTheme.body.weight(.semibold))
                                .foregroundStyle(DarkFantasyTheme.bossSealInk)
                                .frame(minHeight: LayoutConstants.touchMin, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceMD + 2)
                .padding(.top, LayoutConstants.spaceMD)
                .padding(.bottom, loreBody.count > 140 ? 0 : LayoutConstants.spaceMD)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    // The lore on parchment, like a letter in the raven post.
                    Image(decorative: "scroll-parchment")
                        .resizable(capInsets: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14), resizingMode: .stretch)
                        .interpolation(.high)
                        .dualShadow(glowColor: .clear, depth: .panel)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Powers

    private var powersSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            StatGroupHeader(tr("His powers", "Что он умеет"))

            ForEach(BossPower.all) { power in
                HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
                    Image(power.icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 36, height: 36)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                        Text(power.name.en)
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                        Text(power.text.en)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(LayoutConstants.spaceMS)
                .background(ForgedPanel(small: true))
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: - Loot

    private var lootSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            StatGroupHeader(tr("Possible loot", "Возможная добыча"))

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: LayoutConstants.spaceSM),
                    GridItem(.flexible(), spacing: LayoutConstants.spaceSM),
                ],
                spacing: LayoutConstants.spaceSM
            ) {
                ForEach(boss.loot) { loot in
                    lootTile(loot)
                }
            }
            // Long names on plates of their own: half a row cut "Ruud's Hundred…".
            Group {
                if let nest = boss.nest {
                    tile(nest.name, detail: tr("Dice nest · \(nest.chance)%", "Гнездо для костей · \(nest.chance)%"), rarity: nest.itemRarity) {
                        DiceNestImage(key: nest.key, side: 36)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let held = boss.finger {
                    tile(held.finger.title, detail: tr("Bone of the hand", "Кость руки"), rarity: .legendary) {
                        HandFingerImage(finger: held.finger, side: 36)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(held.terms)
                }
            }
        }
    }

    private func lootTile(_ loot: LootPreview) -> some View {
        Button {
            selectedLootForModal = loot
            withAnimation(MotionConstants.snappy) { showLootModal = true }
        } label: {
            tile(loot.name, detail: loot.detail, rarity: loot.rarity) {
                lootIcon(loot)
                    .frame(width: 36, height: 36)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(loot.name), \(loot.detail)"))
    }

    private func tile(_ name: String, detail: String, rarity: ItemRarity, @ViewBuilder icon: () -> some View) -> some View {
        let rarityColor = DarkFantasyTheme.rarityColor(for: rarity)
        return HStack(spacing: LayoutConstants.spaceSM) {
            icon()
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(detail)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(rarity == .common ? DarkFantasyTheme.textSecondary : rarityColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .frame(height: Self.tileHeight + 6)
        .background(ForgedPanel(small: true))
        .shadow(color: rarity == .common ? .clear : rarityColor.opacity(0.25), radius: 8)
    }

    @ViewBuilder
    private func lootIcon(_ loot: LootPreview) -> some View {
        if let key = loot.resolvedImageKey, UIImage(named: key) != nil {
            Image(key)
                .resizable()
                .scaledToFit()
        } else {
            GameGlyph(loot.icon)
                .font(DarkFantasyTheme.iconMedium)
                .foregroundStyle(DarkFantasyTheme.rarityColor(for: loot.rarity))
        }
    }

    // MARK: - Sticky Fight Button

    private var stickyFightButton: some View {
        let hasEnergy = runActive || stamina >= energyCost

        return VStack(spacing: 0) {
            // Top fade gradient
            LinearGradient(
                colors: [Color.clear, DarkFantasyTheme.bgAbyss.opacity(0.95)],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: LayoutConstants.spaceXL)

            VStack(spacing: LayoutConstants.spaceXS) {
                Button {
                    guard hasEnergy else {
                        // No dead end: the toast carries the refill.
                        HapticManager.error()
                        CharacterService.showOutOfStamina(appState: appState)
                        return
                    }
                    HapticManager.heavy()
                    onFight()
                } label: {
                    if isFighting {
                        ForgedCogLoader()
                    } else {
                        // BUG-42: Training Camp practice enemies are not
                        // "bosses" — only real bosses get "FIGHT BOSS".
                        HStack(spacing: LayoutConstants.spaceSM) {
                            Text(boss.isRealBoss ? tr("FIGHT BOSS", "БИТЬ БОССА") : tr("FIGHT", "В БОЙ"))
                            if !runActive {
                                HStack(spacing: LayoutConstants.space2XS) {
                                    Image("icon-stamina")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                                    Text("\(energyCost)")
                                }
                                .opacity(hasEnergy ? 1 : 0.6)
                            }
                        }
                    }
                }
                .buttonStyle(.primary)
                .disabled(isFighting)
                .accessibilityLabel(Text(runActive
                                         ? tr("Fight \(boss.name)", "В бой: \(boss.name.tr)")
                                         : tr("Fight \(boss.name), costs \(energyCost) stamina", "В бой: \(boss.name.tr), стоит \(energyCost) выносливости")))

                if !hasEnergy {
                    Text(tr("Not enough stamina: \(stamina) of \(energyCost)", "Не хватает выносливости: \(stamina) из \(energyCost)"))
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.danger)
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceSM)
            .padding(.bottom, LayoutConstants.spaceMD)
            .background(DarkFantasyTheme.bgAbyss.opacity(0.95))
        }
    }
}
