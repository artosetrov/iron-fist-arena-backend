import SwiftUI

/// Session summary — "Victory Ledger" (design 2026-10-15).
///
/// Order is by importance: the verdict (score + W/L run), where the player
/// stands on the ladder now, what they earned, what's left today, and a way
/// straight back into a fight. On-demand (Hero → Session Stats) and shown by
/// itself only after a series of fights (`AppState.leaveCombatToHub`).
struct SessionSummaryView: View {
    let characterId: String
    /// For the pictures (`DuelPreviewView`): this one, and no server asked.
    var shown: SessionSummaryData? = nil
    let onDismiss: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: SessionSummaryViewModel?
    @State private var showLoot = false

    var body: some View {
        Group {
            if let vm {
                content(vm: vm)
                    .transaction { $0.animation = nil }
            } else {
                HexPulseLoader(.compact)
                    .tint(DarkFantasyTheme.gold)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(backdrop)
        .task {
            let newVM = SessionSummaryViewModel(characterId: characterId, summary: shown)
            vm = newVM
            if shown == nil { await newVM.load() }
        }
    }

    @ViewBuilder
    private func content(vm: SessionSummaryViewModel) -> some View {
        if vm.isLoading && vm.summary == nil {
            HexPulseLoader(.compact)
                .tint(DarkFantasyTheme.gold)
        } else if let summary = vm.summary {
            // One painted card (Art, 2026-12-23, variant C of the "итоги сессии"
            // canvas): the verdict, your hero in his frame, one forged panel with
            // the rank and what the session paid. No daily quests here — they
            // had nothing to do with these fights.
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: LayoutConstants.spaceMS) {
                        cardHeader(summary)
                            .staggeredAppear(index: 0)
                        heroCard
                            .staggeredAppear(index: 1)
                        resultPanel(summary)
                            .staggeredAppear(index: 2)
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.top, LayoutConstants.spaceMD)
                    .padding(.bottom, LayoutConstants.spaceMD)
                }
                .scrollBounceBehavior(.basedOnSize)
                actions
            }
            .sheet(isPresented: $showLoot) {
                lootSheet(summary.loot ?? [])
                    .presentationDetents([.medium, .large])
            }
        } else if vm.showsErrorState {
            ErrorStateView.loadFailed(message: vm.errorMessage) {
                Task { await vm.load() }
            }
            .accessibilityLabel("Session summary failed to load")
        }
    }

    // MARK: - Backdrop

    /// The arena painting, dimmed hard, with a vignette so the panels read.
    private var backdrop: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss
            Image("bg-arena")
                .resizable()
                .scaledToFill()
                .opacity(0.32)
                .blur(radius: 2)
            LinearGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.2), DarkFantasyTheme.bgAbyss.opacity(0.85), DarkFantasyTheme.bgAbyss],
                startPoint: .top, endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: - Card

    /// "ARENA SESSION" over "Undefeated · 4 – 0".
    private func cardHeader(_ summary: SessionSummaryData) -> some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Text(tr("ARENA SESSION", "СЕССИЯ НА АРЕНЕ"))
                .font(DarkFantasyTheme.diceRibbon)
                .tracking(2)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Text("\(Self.titleCase(summary.verdict)) · \(summary.wins) – \(summary.losses)")
                .font(DarkFantasyTheme.title)
                .foregroundStyle(summary.wins >= summary.losses ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Your hero, the same card as at the Gate (frame by level, class room).
    @ViewBuilder
    private var heroCard: some View {
        if let character = appState.currentCharacter {
            let width = min(240, UIScreen.main.bounds.width * 0.6)
            GateHeroCard(character: character, isSelected: false)
                .frame(width: width, height: GateHeroCard.height(forWidth: width))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 18, y: 10)
                .accessibilityLabel("\(character.characterName), level \(character.level)")
        }
    }

    /// Rank (crest, tier · rating, change, bar, points to next) over the session's
    /// gold and XP, and the loot only when there is some.
    private func resultPanel(_ summary: SessionSummaryData) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            if let rating = summary.rating {
                HStack(spacing: LayoutConstants.spaceSM) {
                    rankEmblem(rating.tierKey)
                        .frame(width: 40, height: 44)
                    Text("\(rating.label) · \(rating.current.formatted())")
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: LayoutConstants.spaceXS)
                    if summary.ratingChange != 0 {
                        Text("\(summary.ratingChange > 0 ? "+" : "−")\(abs(summary.ratingChange))")
                            .font(DarkFantasyTheme.numeralLarge)
                            .foregroundStyle(summary.ratingChange > 0 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.textDanger)
                            .monospacedDigit()
                    }
                }
                ForgedProgressBar(fraction: max(0.02, min(1, rating.progress)), height: 16)
                if let next = rating.nextLabel, let pts = rating.pointsToNext {
                    Text(tr("\(pts) to \(next)", "ещё \(pts) до: \(next)"))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                ForgedDivider(showsBoss: false)
            }
            HStack(spacing: LayoutConstants.spaceMD) {
                earned(icon: "icon-gold", value: summary.goldEarned, suffix: nil, color: DarkFantasyTheme.goldBright)
                // At the top level XP goes nowhere; no other card promises it
                if appState.currentCharacter?.earnsXp ?? true {
                    earned(icon: "icon-xp", value: summary.xpEarned, suffix: tr("XP", "Опыт"), color: DarkFantasyTheme.textPrimary)
                }
                if let loot = summary.loot, !loot.isEmpty {
                    Spacer(minLength: 0)
                    Button {
                        HapticManager.light()
                        showLoot = true
                    } label: {
                        ForgedTag(text: tr("\(loot.count) loot", "добыча: \(loot.count)"), ink: DarkFantasyTheme.gold, height: 30)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the items")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(LayoutConstants.spaceMD)
        .forgedPanel(glow: DarkFantasyTheme.gold.opacity(0.25))
    }

    private func earned(icon: String, value: Int, suffix: String?, color: Color) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
            HStack(spacing: 0) {
                Text("+").font(DarkFantasyTheme.numeralLarge).foregroundStyle(color)
                NumberTickUpText(value: value, color: color, font: DarkFantasyTheme.numeralLarge)
                if let suffix {
                    Text(" \(suffix)").font(DarkFantasyTheme.numeralLarge).foregroundStyle(color)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Plus \(value) \(suffix ?? "gold")")
    }

    /// "BLOODIED" → "Bloodied", "EVEN BLADES" → "Even Blades".
    static func titleCase(_ text: String) -> String {
        text.lowercased().split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
            .replacingOccurrences(of: "-f", with: "-F")
    }

    /// The tier's painted arena crest; the old rank emblem, then a shield, as fallbacks.
    @ViewBuilder
    private func rankEmblem(_ key: String) -> some View {
        if let crest = ArenaRankMedallion.crestAsset(forTierKey: key) {
            Image(crest).resizable().scaledToFit()
        } else if UIImage(named: "achievement-rank-\(key)") != nil {
            Image("achievement-rank-\(key)").resizable().scaledToFit()
        } else {
            GameGlyph("shield.lefthalf.filled")
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.gold)
        }
    }

    // MARK: - Actions

    /// The run is still going: what leaving now leaves on the table.
    private var streak: WinStreakHook? {
        guard let run = appState.currentCharacter?.pvpWinStreak, run > 0 else { return nil }
        return WinStreakHook(run: run, bonuses: cache.gameConfig?.winStreakBonuses ?? AppConstants.winStreakBonuses)
    }

    private var actions: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                // Summary is pushed from the hub root — go straight to the arena.
                appState.mainPath = NavigationPath()
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
                    appState.mainPath.append(AppRoute.arena)
                }
            } label: {
                // On the button itself: in the panel over it the line was scrolled away.
                if let streak {
                    PlateTwoLines(title: tr("Fight Again", "Драться ещё"), caption: tr("\(streak.run) in a row. \(streak.text)", "\(streak.run) подряд. \(streak.text)"))
                        .frame(maxWidth: .infinity)
                } else {
                    Text(tr("Fight Again", "Драться ещё"))
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.primary)

            Button {
                onDismiss()
            } label: {
                Text(tr("Return to City", "В город"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
        .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Loot sheet

    /// The same chronicle as the combat log: a forged title over the arena, a
    /// forged row for each thing (it was a flat system sheet, QA 2026-12-28).
    private func lootSheet(_ loot: [SessionLoot]) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Loot This Session", "Добыча за сессию"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, LayoutConstants.spaceLG)
                .padding(.horizontal, LayoutConstants.screenPadding)
                .accessibilityAddTraits(.isHeader)
            ForgedDivider(railHeight: 7)
                .frame(height: 14)
                .padding(.horizontal, LayoutConstants.spaceXL)
            ScrollView {
                VStack(spacing: LayoutConstants.spaceSM) {
                    ForEach(Array(loot.enumerated()), id: \.offset) { _, item in
                        lootRow(item)
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.spaceLG)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationDragIndicator(.visible)
        .presentationBackground {
            ZStack {
                DarkFantasyTheme.bgAbyss
                Image("bg-arena")
                    .resizable()
                    .scaledToFill()
                    .opacity(0.22)
                LinearGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.2), DarkFantasyTheme.bgAbyss.opacity(0.9)],
                               startPoint: .top, endPoint: .bottom)
            }
            .clipped()
        }
    }

    private func lootRow(_ item: SessionLoot) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            ItemImageView(imageKey: item.imageKey, imageUrl: nil)
                .frame(width: 48, height: 48)
                .shadow(color: item.rarityColor.opacity(0.6), radius: 4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name.tr)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(item.rarity.capitalized)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(item.rarityColor)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM)
        .forgedWell(tint: item.rarityColor)
        .accessibilityElement(children: .combine)
    }
}
