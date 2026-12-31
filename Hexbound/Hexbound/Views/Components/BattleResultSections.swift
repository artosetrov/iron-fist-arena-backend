import SwiftUI

extension BattleResultCardView {

    // MARK: - Rewards

    /// Everything the fight paid, in one panel (`RewardCells`), the most
    /// important line first: the arena rating when it moved (the PvP reward),
    /// then gold and XP with the level bar. The first-win bonus is a tag on the
    /// panel's edge. Replaced a first-win pill, a rating plate and two boxed
    /// cells — four frames that read as one mush (Art, 2026-12-17).
    /// `ratingBefore` turns the rating line into "Arena rating · 1240 → 1254".
    func rewardsSection(ratingBefore: Int?) -> some View {
        rewardsPanel(ratingBefore: ratingBefore)
            .overlay {
                if config.rewardsPending { rewardsTallying }
            }
    }

    /// While the server is still counting (a dice duel's result opens before
    /// /pvp/match/complete answers): a quiet line over the waiting panel, whose
    /// amounts stay hidden until the real ones count up.
    var rewardsTallying: some View {
        Text(tr("Counting the spoils…", "Считаем добычу…"))
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .shimmer(duration: 1.6)
            .allowsHitTesting(false)
            .accessibilityLabel(Text("Counting the rewards"))
    }

    @ViewBuilder
    private func rewardsPanel(ratingBefore: Int?) -> some View {
        let change = config.ratingChange ?? 0
        let tag: String? = config.firstWinBonus ? tr("FIRST WIN ×2", "ПЕРВАЯ ПОБЕДА ×2") : nil
        if change != 0 {
            RewardCells(items: rewardCellItems, tag: tag) {
                ratingHeadline(change: change, before: ratingBefore)
                    .opacity(ratingPulseOpacity)
                    .opacity(ratingItemVisible ? 1 : 0)
            }
        } else {
            VStack(spacing: LayoutConstants.spaceSM) {
                RewardCells(items: rewardCellItems, tag: tag)
                if config.ratingRests { ratingRestsTag }
            }
        }
    }

    /// Why no rating is shown: the line used to vanish without a word (QA 2026-12-28).
    var ratingRestsTag: some View {
        ForgedTag(text: tr("Rating rests with this rival today", "Сегодня рейтинг с этим соперником не меняется"), ink: DarkFantasyTheme.textSecondary, height: 28)
            .accessibilityLabel("No more rating from this rival today")
    }

    /// The gold and XP, counted by this card's own tick-up. No balance line:
    /// the card is about what this fight paid.
    var rewardCellItems: [RewardCell.Item] {
        var items: [RewardCell.Item] = []
        if let gold = config.goldReward, gold > 0 {
            items.append(RewardCell.Item(kind: .gold, amount: gold, shown: goldDisplay,
                                         isVisible: goldItemVisible))
        }
        if let xp = config.xpReward, xp > 0 {
            items.append(RewardCell.Item(kind: .xp, amount: xp, shown: xpDisplay,
                                         level: config.xpLevel, isVisible: xpItemVisible))
        }
        return items
    }

    /// The rating change, big: the arena's own reward.
    func ratingHeadline(change: Int, before: Int?) -> some View {
        let up = change > 0
        let color = up ? DarkFantasyTheme.success : DarkFantasyTheme.danger
        let spoken = before.map { tr("Arena rating \(up ? "up" : "down") \(abs(change)), \($0) to \($0 + change)", "Рейтинг арены \(up ? "вырос" : "упал") на \(abs(change)), с \($0) до \($0 + change)") }
            ?? tr("Arena rating \(up ? "up" : "down") \(abs(change))", "Рейтинг арены \(up ? "вырос" : "упал") на \(abs(change))")

        return VStack(spacing: 0) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(up ? "reward-rating-up" : "reward-rating-down")
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                Text(ratingDisplay > 0 ? "+\(ratingDisplay)" : "\(ratingDisplay)")
                    .font(DarkFantasyTheme.cinematicTitle)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(color)
                    .shadow(color: color.opacity(0.45), radius: 10)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
            }
            if let before {
                ViewThatFits(in: .horizontal) {
                    Text(tr("Arena rating · \(before) → \(before + change)", "Рейтинг арены · \(before) → \(before + change)"))
                    Text("\(before) → \(before + change)")
                }
                .font(DarkFantasyTheme.body)
                .monospacedDigit()
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            } else {
                Text(tr("Arena rating", "Рейтинг арены"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
    }

    // MARK: - Hero XP Bar (big numbers + thick bar)

    @ViewBuilder
    func heroXpBarView(_ xpConfig: XPBarConfig) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            // Header: Level + LEVEL UP badge (same line, so the card keeps its height)
            HStack {
                Text(tr("Level \(xpConfig.displayLevel)", "Уровень \(xpConfig.displayLevel)"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.xpRing)
                    .shadow(color: DarkFantasyTheme.xpRing.opacity(0.3), radius: 6)

                Spacer()

                if xpConfig.leveledUp {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image("reward-level-up")
                            .resizable()
                            .scaledToFit()
                            .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                        Text(tr("Level Up!", "Новый уровень!"))
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .shadow(color: DarkFantasyTheme.goldBright.opacity(0.6), radius: 8)
                    }
                    .transition(.opacity)
                }
            }

            // Hero counter: big current XP / needed. At the level cap there is
            // no next level — say so instead of "444 / 6,360" (QA 2026-12-20, B47).
            if xpConfig.displayLevel >= Character.maxLevel {
                Text(tr("Max Level", "Макс. уровень"))
                    .font(DarkFantasyTheme.section)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.xpRing)
                    .frame(maxWidth: .infinity)
            } else if let xpNeeded = config.xpNeeded {
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS) {
                    Text("\(xpHeroDisplay)")
                        .font(DarkFantasyTheme.numeralHuge)
                        .foregroundStyle(DarkFantasyTheme.xpRing)
                        .shadow(color: DarkFantasyTheme.xpRing.opacity(0.4), radius: 10)
                        .monospacedDigit()
                        .contentTransition(.numericText())

                    Text("/")
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.textTertiary.opacity(0.4))

                    Text("\(xpNeeded)")
                        .font(DarkFantasyTheme.numeralLarge)
                        .foregroundStyle(DarkFantasyTheme.textTertiary.opacity(0.5))
                        .monospacedDigit()

                    // +XP gain badge
                    if let xpReward = config.xpReward, xpReward > 0 {
                        Text("+\(xpReward)")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.xpRing.opacity(0.9))
                            .padding(.horizontal, LayoutConstants.spaceSM)
                            .padding(.vertical, LayoutConstants.space2XS)
                            .background(
                                Capsule()
                                    .fill(DarkFantasyTheme.xpRing.opacity(0.12))
                                    .overlay(
                                        Capsule()
                                            .stroke(DarkFantasyTheme.xpRing.opacity(0.2), lineWidth: 1)
                                    )
                            )
                    }
                }
                .frame(maxWidth: .infinity)
            }

            // Thick XP bar — high contrast track
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .fill(DarkFantasyTheme.bgAbyss)
                        .overlay(
                            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                                .stroke(DarkFantasyTheme.xpRing.opacity(0.35), lineWidth: 1.5)
                        )
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 3, y: 1)

                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .fill(DarkFantasyTheme.xpGradient)
                        .overlay(
                            BarFillHighlight(cornerRadius: LayoutConstants.radiusLG)
                        )
                        .frame(width: geo.size.width * (xpConfig.displayLevel >= Character.maxLevel ? 1 : max(0, min(xpConfig.progress, 1.0))))
                        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG))
                        .shadow(color: DarkFantasyTheme.xpRing.opacity(0.5), radius: 10, y: 0)
                }
            }
            .frame(height: LayoutConstants.spaceLG)
        }
        .padding(.top, LayoutConstants.spaceXS)
    }

    // MARK: - Dungeon Progress

    @ViewBuilder
    func dungeonProgressBar(_ progress: DungeonProgressConfig) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack {
                // Bug #16: honour per-track progress label (Training Camp etc.)
                Text(progress.progressLabel)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                Spacer()
                Text("\(progress.defeated) / \(progress.total)")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(
                        progress.isComplete
                            ? DarkFantasyTheme.success
                            : DarkFantasyTheme.textSecondary
                    )
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: LayoutConstants.heroBarRadius)
                        .fill(DarkFantasyTheme.bgTertiary)
                    RoundedRectangle(cornerRadius: LayoutConstants.heroBarRadius)
                        .fill(
                            progress.isComplete
                                ? DarkFantasyTheme.canonicalHpGradient(percentage: 1.0)
                                : DarkFantasyTheme.progressGradient
                        )
                        .frame(width: geo.size.width * max(0, min(progress.fraction, 1)))
                        .animation(.easeOut(duration: MotionConstants.tickUpLong), value: progress.defeated)
                }
            }
            .frame(height: LayoutConstants.spaceSM)

            if progress.isComplete {
                Text(progress.completeLabel)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .padding(.top, LayoutConstants.spaceXS)
            }
        }
        .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Loot Section

    /// Tiles per row (`RewardCardLayout`).
    static var lootPerRow: Int { RewardCardLayout.lootPerRow }

    @ViewBuilder
    var lootSection: some View {
        if config.lootItems.count == 1 {
            singleLootRow(config.lootItems[0])
        } else {
            lootGrid
        }
    }

    /// One drop lies on its side, tile and name in a row: half the height of
    /// the grid, so it stays above the buttons on a full duel card (QA
    /// 2026-12-24: the drop hid under "Back to Arena").
    private func singleLootRow(_ item: LootItemDisplay) -> some View {
        let isRevealed = revealedLootIndices.contains(0)
        return HStack(spacing: LayoutConstants.spaceMS) {
            lootTileFace(item, index: 0, isRevealed: isRevealed, side: RewardCardLayout.lootTileRow)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(tr("Loot", "Добыча"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                    .accessibilityAddTraits(.isHeader)
                Text(item.name.tr)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(item.rarityColor)
                    .lineLimit(2)
                    .opacity(isRevealed ? 1 : 0)
                    .animation(.easeOut(duration: MotionConstants.fast), value: isRevealed)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var lootGrid: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Loot", "Добыча"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .tracking(2)
                .accessibilityAddTraits(.isHeader)

            // Three to a row: the card grows a row at a time. (Plain stacks, not
            // a lazy grid: the stage measures the card's ideal height.)
            VStack(spacing: LayoutConstants.spaceSM) {
                ForEach(lootRows, id: \.self) { row in
                    HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
                        ForEach(row, id: \.self) { index in
                            inlineLootCard(config.lootItems[index], index: index)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Loot indices, three to a row.
    var lootRows: [[Int]] {
        let count = config.lootItems.count
        return stride(from: 0, to: count, by: Self.lootPerRow).map { start in
            Array(start..<min(start + Self.lootPerRow, count))
        }
    }

    /// A face-down tile that flips to the item on its beat, its name appearing
    /// under it; a tap on the item opens its details.
    func inlineLootCard(_ item: LootItemDisplay, index: Int) -> some View {
        let isRevealed = revealedLootIndices.contains(index)
        return VStack(spacing: LayoutConstants.spaceXS) {
            lootTileFace(item, index: index, isRevealed: isRevealed)
            // Laid out from the start so the row keeps its height through the flip.
            RewardCardLootName(name: item.name, color: item.rarityColor)
                .opacity(isRevealed ? 1 : 0)
                .animation(.easeOut(duration: MotionConstants.fast), value: isRevealed)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    func lootTileFace(_ item: LootItemDisplay, index: Int, isRevealed: Bool, side: CGFloat = RewardCardLayout.lootTile) -> some View {
        let rarityColor = item.rarityColor

        ZStack {
            // Card back (shown before flip)
            if !isRevealed {
                RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                    .fill(
                        LinearGradient(
                            colors: [DarkFantasyTheme.bgTertiary, DarkFantasyTheme.bgSecondary],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                            .stroke(DarkFantasyTheme.borderMedium, lineWidth: 1.5)
                    )
                    .overlay(
                        Text("?")
                            .font(DarkFantasyTheme.cardTitle)
                            .foregroundStyle(DarkFantasyTheme.borderStrong)
                    )
                    .frame(width: side, height: side)
                    .rotation3DEffect(
                        .degrees(isRevealed ? -90 : 0),
                        axis: (x: 0, y: 1, z: 0)
                    )
                    .accessibilityHidden(true)
            }

            // Card front (shown after flip)
            if isRevealed {
                ItemCardView(
                    rarity: item.rarity,
                    imageKey: item.imageKey,
                    imageUrl: item.imageUrl,
                    fallbackIcon: item.fallbackIcon,
                    systemIcon: item.sfIcon,
                    systemIconColor: item.sfColor,
                    context: .loot
                ) {
                    config.onLootTap?(index)
                }
                .frame(width: side, height: side)
                .rotation3DEffect(
                    .degrees(isRevealed ? 0 : 90),
                    axis: (x: 0, y: 1, z: 0)
                )
                .accessibilityLabel(Text("\(item.name), \(item.rarityName)"))
            }
        }
        .frame(width: side, height: side)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: isRevealed)
        // Epic+ items get ambient glow pulse after reveal
        .glowPulse(color: rarityColor, intensity: item.rarityTier >= 3 ? 0.5 : 0, isActive: isRevealed && item.rarityTier >= 3)
    }

    // MARK: - Combat Log (optional)

    /// One line on the card; the rounds open in a sheet, so the card never grows
    /// (and never jumps to another size) when the player reads them.
    var combatLogSection: some View {
        Button {
            showCombatLog = true
            HapticManager.light()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image("hud-quests")
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                Text(tr("Combat Log", "Ход боя"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Spacer(minLength: 0)
                Text("\(config.combatLog.count) \(config.combatLog.count == 1 ? "strike" : "strikes")")
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                GameGlyph("chevron.right")
                    .font(DarkFantasyTheme.caption.bold())
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            .padding(.horizontal, LayoutConstants.spaceLG)
            .frame(height: 52)
            .background(ForgedPlate(family: .smoke))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Combat log, \(config.combatLog.count) strikes")
        .sheet(isPresented: $showCombatLog) {
            combatLogSheet
        }
    }

    /// The fight as a chronicle (Art, 2026-12-21: "это ужасно"): over the arena,
    /// a forged title and what each side dealt, then each blow as a forged row
    /// — yours from the left in gold, theirs from the right in red — with the
    /// kind of blow painted and the number big.
    var combatLogSheet: some View {
        let dealt = config.combatLog.filter(\.isPlayerAttacking).reduce(0) { $0 + $1.damage }
        let taken = config.combatLog.filter { !$0.isPlayerAttacking }.reduce(0) { $0 + $1.damage }
        return VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Combat Log", "Ход боя"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                .padding(.top, LayoutConstants.spaceLG)
                .accessibilityAddTraits(.isHeader)
            ForgedDivider(railHeight: 7)
                .frame(height: 14)
                .padding(.horizontal, LayoutConstants.spaceXL)
            HStack(spacing: LayoutConstants.spaceSM) {
                ForgedTag(text: tr("You dealt \(dealt)", "Нанесено: \(dealt)"), icon: "fx-physical-slash", ink: DarkFantasyTheme.goldBright, height: 30)
                ForgedTag(text: tr("You took \(taken)", "Получено: \(taken)"), icon: "fx-block-silvershield", ink: DarkFantasyTheme.textDanger, height: 30)
            }
            .padding(.bottom, LayoutConstants.spaceXS)
            ScrollView {
                VStack(spacing: LayoutConstants.spaceSM) {
                    ForEach(Array(config.combatLog.enumerated()), id: \.offset) { index, entry in
                        combatLogRow(index: index + 1, entry: entry)
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.spaceLG)
            }
        }
        .presentationDetents([.medium, .large])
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

    @ViewBuilder
    func combatLogRow(index: Int, entry: CombatLogSummaryEntry) -> some View {
        let mine = entry.isPlayerAttacking
        let (word, icon, ink): (String, String, Color) = {
            if entry.isMiss { return (tr("Miss", "Промах"), "fx-physical-arc", DarkFantasyTheme.textTertiary) }
            if entry.isDodge { return (tr("Dodged", "Уклон"), "fx-physical-arc", DarkFantasyTheme.textTertiary) }
            // A blow that also heals its owner is a blow first: with any lifesteal on, the
            // whole log read "Heal +11, Heal +4" and no damage at all (QA 2026-12-29).
            if entry.damage == 0, entry.heal > 0 { return (tr("Heal", "Лечение"), "fx-heal-nature", DarkFantasyTheme.success) }
            if entry.isCrit { return (tr("Crit", "Крит"), "icon-crit", DarkFantasyTheme.danger) }
            if entry.isBlocked { return (tr("Blocked", "Блок"), "fx-block-silvershield", DarkFantasyTheme.info) }
            // It landed and did nothing: "Hit −0" read as a mistake.
            if entry.damage == 0 { return (tr("No harm", "Без урона"), "fx-block-silvershield", DarkFantasyTheme.textTertiary) }
            return (tr("Hit", "Удар"), "fx-physical-slash", mine ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
        }()
        let number: String = {
            if entry.isMiss || entry.isDodge { return "—" }
            if entry.damage == 0 { return entry.heal > 0 ? "+\(entry.heal)" : "0" }
            return "−\(entry.damage)"
        }()
        // What the blow gave back to the one who struck it.
        let healed = entry.damage > 0 && entry.heal > 0 ? tr("+\(entry.heal) HP", "+\(entry.heal) здоровья") : nil
        let side = mine ? DarkFantasyTheme.gold : DarkFantasyTheme.danger

        HStack(spacing: LayoutConstants.spaceMS) {
            // The round, on a stud.
            Text("\(index)")
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .frame(width: 36, height: 36)
                .background(ForgedIconPlate(kind: .round))
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: 30, height: 30)
                .shadow(color: ink.opacity(0.6), radius: 4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.attackerName)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(mine ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(word)
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(ink)
                    if let healed {
                        Text(healed)
                            .font(DarkFantasyTheme.uiLabel)
                            .foregroundStyle(DarkFantasyTheme.success)
                    }
                }
            }
            Spacer(minLength: 0)
            Text(number)
                .font(DarkFantasyTheme.numeralLarge)
                .foregroundStyle(entry.isMiss || entry.isDodge ? DarkFantasyTheme.textTertiary : ink)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
                .monospacedDigit()
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell(tint: side)
        // Your blows lean in from the left, theirs from the right.
        .padding(.leading, mine ? 0 : LayoutConstants.spaceLG)
        .padding(.trailing, mine ? LayoutConstants.spaceLG : 0)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Blow \(index), \(entry.attackerName), \(word) \(number)\(healed.map { ", \($0)" } ?? "")")
    }

    // MARK: - Buttons

    @ViewBuilder
    var buttonsSection: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Three choices: the main one, and the two ways out share a row, or
            // the card's reward would scroll away on a small phone.
            // With a fourth (the smith's word after a defeat) the last two still share.
            let count = config.buttons.count
            let isShared = count >= 3
            ForEach(Array(config.buttons.prefix(isShared ? count - 2 : count).enumerated()), id: \.offset) { index, button in
                resultButton(button, index: index)
            }
            if isShared {
                HStack(spacing: LayoutConstants.spaceSM) {
                    ForEach((count - 2)..<count, id: \.self) { index in
                        resultButton(config.buttons[index], index: index)
                    }
                }
            }
        }
    }

    @ViewBuilder
    func resultButton(_ button: ResultButton, index: Int) -> some View {
        if button.style == .primary && config.isVictory {
            buttonLabel(button)
                .buttonStyle(resolveButtonStyle(button.style))
                .glowPulse(color: DarkFantasyTheme.goldBright, intensity: 0.5, isActive: showButtons)
                .shimmer(color: DarkFantasyTheme.gold, duration: 3)
        } else if button.style == .primary && !config.isVictory {
            buttonLabel(button)
                .buttonStyle(resolveButtonStyle(button.style))
                .glowPulse(color: DarkFantasyTheme.danger, intensity: 0.4, isActive: showButtons)
        } else {
            buttonLabel(button)
                .buttonStyle(resolveButtonStyle(button.style))
        }
    }

    func buttonLabel(_ button: ResultButton) -> some View {
        Button {
            HapticManager.medium()
            button.action()
        } label: {
            if let caption = button.caption {
                PlateTwoLines(title: button.title, caption: caption)
            } else if let asset = button.assetIcon {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(asset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                    Text(button.title)
                }
            } else if let icon = button.icon {
                HStack(spacing: LayoutConstants.spaceSM) {
                    GameGlyph(icon)
                        .font(DarkFantasyTheme.body.bold())
                    Text(button.title)
                }
            } else {
                Text(button.title)
            }
        }
    }

    func resolveButtonStyle(_ style: ResultButtonStyle) -> some ButtonStyle {
        switch style {
        case .primary: return AnyButtonStyle(PrimaryButtonStyle())
        case .secondary: return AnyButtonStyle(SecondaryButtonStyle())
        case .ghost: return AnyButtonStyle(GhostButtonStyle())
        }
    }

    // MARK: - Spoils layout (a won arena fight)
    // `ArenaSpoils.swift`: the beaten rival's coffin stands where the title
    // was (`RivalCoffin.swift`); under it the arena medallion (when the rating moved), gold and
    // XP on one forged panel, the loot, the combat log. No stars: they were
    // counted on the client and paid nothing (Art, 2026-12-26).

    /// The coffin in the card's header slot: the header itself is a thin strip,
    /// the coffin stands on its bottom edge over the illustration, under the
    /// frame's crest.
    func coffinHeader(_ spoils: ArenaSpoilsInfo, width: CGFloat, artRatio: CGFloat) -> some View {
        let m = RewardCardFrameMetrics.of(config.cardFamily, config.resolvedCardTier)
        let windowW = width * (1 - m.insetL - m.insetR)
        let artH = (windowW * artRatio).rounded()
        let coffinH = ArenaSpoilsLayout.coffinHeight(artHeight: artH)
        return VStack(spacing: LayoutConstants.spaceXS) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: ArenaSpoilsLayout.headerHeight)
                .overlay(alignment: .bottom) {
                    RivalCoffin(info: spoils, height: coffinH, start: coffinStart, isOver: isCoffinShut)
                }
            // A win with loot on a small phone leaves no room for the board with
            // the name: it stands under the coffin instead (QA 2026-12-28).
            if coffinH < ArenaSpoilsLayout.roomForName {
                Text(spoils.rivalName)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .opacity(showTitle ? 1 : 0)
                    // The coffin speaks it already.
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    func spoilsCardContent(_ spoils: ArenaSpoilsInfo) -> some View {
        // The ribbon's room: a first win, or one the server is still counting
        // that the hero's own record says will be (its pieces stay hidden).
        let hasFirstWinRoom = config.firstWinBonus || (config.rewardsPending && spoils.holdsFirstWinRoom)
        VStack(spacing: LayoutConstants.spaceSM) {
            if hasRewards {
                VStack(spacing: LayoutConstants.spaceSM) {
                    if let after = spoils.ratingAfter, let change = config.ratingChange, change != 0 {
                        SpoilsRatingMedallion(before: after - change, change: change, shown: ratingDisplay)
                            .opacity(ratingPulseOpacity)
                            .opacity(ratingItemVisible ? 1 : 0)
                    } else if config.ratingRests {
                        ratingRestsTag
                    }
                    if spoilsGold != nil || spoilsXp != nil {
                        SpoilsPanel(
                            gold: spoilsGold,
                            xp: spoilsXp,
                            level: config.xpLevel,
                            firstWin: hasFirstWinRoom ? spoils.firstWin : nil,
                            ribbonShown: showFirstWinRibbon,
                            sealShown: showFirstWinSeal,
                            struckShown: showFirstWinStruck
                        )
                    }
                }
                .overlay {
                    if config.rewardsPending { rewardsTallying }
                }
                .opacity(showRewards ? 1 : 0)
                .offset(y: showRewards ? 0 : 10)
            }

            if let streak = spoils.streak {
                WinStreakLine(hook: streak)
                    .opacity(showButtons && spoils.isStreakKnown ? 1 : 0)
                    .animation(MotionConstants.smooth, value: spoils.isStreakKnown)
                    .accessibilityHidden(!spoils.isStreakKnown)
            }

            if !config.lootItems.isEmpty {
                lootSection
                    .opacity(showLoot ? 1 : 0)
            }

            if !config.combatLog.isEmpty {
                combatLogSection
                    .opacity(showButtons ? 1 : 0)
            }
        }
    }

    /// The gold and the XP as the panel shows them, counted by this card.
    var spoilsGold: SpoilsPanel.Amount? {
        guard let gold = config.goldReward, gold > 0 else { return nil }
        return SpoilsPanel.Amount(amount: gold, shown: goldDisplay, isVisible: goldItemVisible)
    }

    var spoilsXp: SpoilsPanel.Amount? {
        guard let xp = config.xpReward, xp > 0 else { return nil }
        return SpoilsPanel.Amount(amount: xp, shown: xpDisplay, isVisible: xpItemVisible)
    }

    // MARK: - Duel Layout (PvP)
    // The rival is the card's illustration. Under the title: their name with
    // profile / message buttons, compact stars, the reward lines (rating with
    // before → after), the loot, a one-line level bar, the combat log; the
    // buttons sit in the card's action band.

    static let duelActionSize: CGFloat = 48
    static let duelBarHeight: CGFloat = 10

    @ViewBuilder
    func duelCardContent(_ duel: DuelResultInfo) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            duelRivalRow(duel)
                .opacity(showTitle ? 1 : 0)

            if let conditions = config.starConditions, config.isVictory, !conditions.isEmpty {
                RewardCardStars(stars: conditions, revealed: revealedStars)
            }

            if let subtitle = config.subtitle {
                subtitleText(subtitle)
            }

            if hasRewards {
                rewardsSection(ratingBefore: duel.ratingBefore)
                    .opacity(showRewards ? 1 : 0)
                    .offset(y: showRewards ? 0 : 10)
            }

            if !config.lootItems.isEmpty {
                lootSection
                    .opacity(showLoot ? 1 : 0)
            }

            // The level bar, unless the XP cell carries it
            if config.xpLevel == nil, let xpBarConfig = config.xpBarConfig {
                compactXpRow(xpBarConfig)
                    .opacity(showRewards ? 1 : 0)
            }

            if !config.combatLog.isEmpty {
                combatLogSection
                    .opacity(showButtons ? 1 : 0)
            }
        }
    }

    // MARK: Duel rival

    static let rivalPortraitSize: CGFloat = 34

    /// Who the fight was against (painted big above): name and level, their
    /// portrait opens the profile, the inbox writes to them. No tiles — two
    /// boxed icons beside the name were more clutter (Art, 2026-12-17).
    func duelRivalRow(_ duel: DuelResultInfo) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            VStack(alignment: .leading, spacing: 0) {
                Text(duel.rivalName)
                    .font(DarkFantasyTheme.cardTitle)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                Text(tr("Lv \(duel.rivalLevel) · \(duel.rivalClass.displayName)", "Ур \(duel.rivalLevel) · \(duel.rivalClass.displayName)"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            if let onView = duel.onViewRival {
                Button {
                    HapticManager.light()
                    onView()
                } label: {
                    AvatarImageView(
                        skinKey: duel.rivalSkinKey,
                        characterClass: duel.rivalClass,
                        size: Self.rivalPortraitSize,
                        deterministicSeed: duel.rivalSeed,
                        showsFallbackPlate: false
                    )
                    .scaleEffect(x: -1, y: 1)
                    .background(Circle().fill(DarkFantasyTheme.medallionIron))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DarkFantasyTheme.gold.opacity(0.55), lineWidth: 1.5))
                    .frame(width: Self.duelActionSize, height: Self.duelActionSize)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.scalePress)
                .accessibilityLabel("View \(duel.rivalName)'s profile")
            }
            if let onMessage = duel.onMessageRival {
                Button {
                    HapticManager.light()
                    onMessage()
                } label: {
                    Image("hud-inbox")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                        .frame(width: Self.duelActionSize, height: Self.duelActionSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.scalePress)
                .accessibilityLabel("Message \(duel.rivalName)")
            }
        }
    }

    // MARK: Duel level row

    @ViewBuilder
    func compactXpRow(_ xpConfig: XPBarConfig) -> some View {
        // At the cap there is no next level: full bar, MAX (QA 2026-12-20,
        // the arena card still read "148 / 6,360" at level 50; B47's sibling).
        let isMax = xpConfig.displayLevel >= Character.maxLevel
        let fraction = isMax ? 1 : min(max(xpConfig.progress, 0), 1)

        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(tr("LV \(xpConfig.displayLevel)", "УР \(xpConfig.displayLevel)"))
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.xpRing)
                    .padding(.horizontal, LayoutConstants.spaceSM)
                    .padding(.vertical, LayoutConstants.space2XS)
                    .overlay(
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                            .stroke(DarkFantasyTheme.xpRing, lineWidth: 1)
                    )

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(DarkFantasyTheme.bgAbyss)
                        Capsule()
                            .fill(DarkFantasyTheme.xpGradient)
                            .frame(width: geo.size.width * fraction)
                    }
                }
                .frame(height: Self.duelBarHeight)

                if isMax {
                    Text(tr("Max", "Макс"))
                        .font(DarkFantasyTheme.body.bold())
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .fixedSize()
                } else if let xpNeeded = config.xpNeeded {
                    Text("\(xpHeroDisplay) / \(xpNeeded)")
                        .font(DarkFantasyTheme.body.bold())
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .fixedSize()
                }
            }

            // Laid out from the start when this fight levels up, shown when the
            // bar fills (`XPBarConfig.willLevelUp`) — the card never grows mid-ceremony.
            if xpConfig.leveledUp || xpConfig.willLevelUp {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image("reward-level-up")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                    Text(tr("Level Up!", "Новый уровень!"))
                        .font(DarkFantasyTheme.body.bold())
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
                .opacity(xpConfig.leveledUp ? 1 : 0)
                .accessibilityHidden(!xpConfig.leveledUp)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Animation Sequence (Motion Audit §2.12)
    // Victory: flash gold → title → particles → reward burst → counters → loot → CTAs
    // Defeat:  flash red → title fade → shake + haptic → counters → CTAs (red glow)
    // (BattleResultAnimations.swift)
}
