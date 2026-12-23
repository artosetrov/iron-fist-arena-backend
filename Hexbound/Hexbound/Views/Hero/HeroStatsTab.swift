import SwiftUI

// MARK: - STATUS: the armory (2026-12-19)
//
// Canvas "кит v2 и экраны", boards Ст1 / Ст2 (Art: "a more unique, custom
// interface — get rid of templated plates"). Over the armory backdrop: section
// headers on the kit rail with a tag, each stat on a forged plate (the stat's
// sign in a round socket, the name, a class tag, the total, the kit bar with
// the base dim and the gear bright, base + gear and what it does), then the
// arena standing (crest, tier, rating, the bar to the next tier, three
// plaques), the derived numbers as one ledger, gear bonuses as tags.

extension HeroDetailView {
    func computeBonuses(from items: [Item]) -> [String: Int] {
        var stats: [String: Int] = [:]
        for item in items {
            for (key, val) in item.totalStats {
                stats[key, default: 0] += val
            }
        }
        return stats
    }

    // ========================================
    // MARK: - STATS TAB
    // ========================================

    @ViewBuilder
    func statsTabContent(_ char: Character, vm: CharacterViewModel) -> some View {
        // What the worn gear adds per stat — the list used to show base values
        // only, so a +3 STR sword changed nothing on this screen (QA 2026-12-16).
        let equipped = inventoryVM?.items.filter { $0.isEquipped == true } ?? []
        let gear = computeBonuses(from: equipped)
        // One scale for every bar, so the plates compare.
        let scale = Double(max(100, StatType.allCases.map { vm.currentValue(for: $0) + (gear[$0.apiKey] ?? 0) }.max() ?? 0))

        VStack(spacing: LayoutConstants.sectionGap) {
            VStack(spacing: LayoutConstants.spaceSM) {
                // Always render badge to prevent layout jump — hide via opacity
                StatPointsBadge(points: max(vm.availablePoints, 0), style: .banner)
                    .opacity(vm.availablePoints > 0 ? 1 : 0)
                    .animation(MotionConstants.snappy, value: vm.availablePoints > 0)

                ForEach(StatGroup.allCases, id: \.self) { group in
                    VStack(spacing: LayoutConstants.spaceSM) {
                        StatGroupHeader(group.rawValue)
                            .padding(.horizontal, LayoutConstants.spaceXS)

                        ForEach(group.stats, id: \.self) { stat in
                            statCell(stat, vm: vm, char: char, gear: gear[stat.apiKey] ?? 0, scale: scale)
                        }
                    }
                }
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
            // Extra bottom padding — always reserve when stat points exist to prevent scroll jump
            .padding(.bottom, (appState.currentCharacter?.statPoints ?? 0) > 0 ? 80 : 0)

            // Prestige — only at max level (endgame exit; AUDIT-2026-10-13 H12)
            prestigeCard(vm: vm)

            // Respec and more points — kit plates, side by side
            respecStatsCard(vm: vm)

            statusSection("Arena") {
                arenaPanel(char)
            }

            statusSection("Derived") {
                derivedLedger([
                    ("Attack power", "\(char.attackPower) \(char.damageTypeName)"),
                    ("Armor", "\(char.armor ?? 0)"),
                    ("Magic resist", "\(char.magicResist ?? 0)"),
                    ("Crit chance", String(format: "%.1f%%", char.critChance)),
                    ("Dodge", String(format: "%.1f%%", char.dodgeChance)),
                ])
            }

            statusSection("Gear bonuses") {
                gearBonusTags(gear)
            }

            // Session Stats — opens the session summary screen
            Button {
                HapticManager.light()
                appState.mainPath.append(AppRoute.sessionSummary(characterId: char.id))
            } label: {
                Text("Session Stats  ›")
            }
            .buttonStyle(.secondary)
            .padding(.horizontal, LayoutConstants.spaceMS)
        }
    }

    /// A status section: the kit rail with its word, then the content.
    @ViewBuilder
    func statusSection<Content: View>(_ word: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            StatGroupHeader(word)
                .padding(.horizontal, LayoutConstants.spaceMS + LayoutConstants.spaceXS)
            content()
                .padding(.horizontal, LayoutConstants.spaceMS)
        }
    }

    // MARK: - Stat plate

    /// One stat on a forged plate: its sign in the round socket, name (tap for
    /// what it does), class tag, the total with − / + while points are being
    /// spent, the kit bar (base dim, gear bright), base + gear and its effect.
    @ViewBuilder
    func statCell(_ stat: StatType, vm: CharacterViewModel, char: Character, gear: Int, scale: Double) -> some View {
        let value = vm.currentValue(for: stat)
        let total = value + gear
        let delta = vm.pendingChanges[stat] ?? 0
        let hasPoints = (appState.currentCharacter?.statPoints ?? 0) > 0
        let isClassPrimary = StatType.primaryStats(for: char.characterClass).contains(stat)

        HStack(alignment: .center, spacing: 14) {
            // The stat's sign in the round socket.
            Image(decorative: stat.iconAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 36, height: 36)
                .frame(width: 58, height: 58)
                .background {
                    ForgedIconPlate(kind: .round)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 1)
                }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Button {
                        withAnimation(MotionConstants.snappy) {
                            tooltipStat = tooltipStat == stat ? nil : stat
                        }
                    } label: {
                        Text(stat.fullName)
                            .font(DarkFantasyTheme.statPlateName)
                            .tracking(0.5)
                            .foregroundStyle(DarkFantasyTheme.statNameInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(stat.fullName)
                    .accessibilityHint("Shows what \(stat.fullName) does")

                    if isClassPrimary {
                        ForgedTag(text: "\(char.characterClass.displayName.uppercased()) MAIN", ink: DarkFantasyTheme.goldBright, height: 24)
                    }

                    Spacer(minLength: 2)

                    NumberTickUpText(
                        value: total,
                        color: delta > 0 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.ladderName,
                        font: DarkFantasyTheme.statPlateTotal
                    )
                    .frame(minWidth: 40, alignment: .trailing)
                    .accessibilityLabel("\(stat.fullName) \(total)")
                }

                ForgedProgressBar(
                    fraction: Double(total) / scale,
                    height: 22,
                    base: Double(value - delta) / scale
                )
                .animation(.easeOut(duration: MotionConstants.tickUpShort), value: total)

                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(Self.breakdown(base: value - delta, gear: gear, new: delta))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 4)
                    Text(vm.primaryDerivedLabel(for: stat))
                        .font(DarkFantasyTheme.statPlateEffect)
                        .foregroundStyle(DarkFantasyTheme.statEffectInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                // Spending points: − (once some went here), what a point gives, +.
                if hasPoints {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        if delta > 0 {
                            Button { HapticManager.light(); vm.decrement(stat) } label: {
                                Image(systemName: "minus")
                                    .font(DarkFantasyTheme.body.bold())
                                    .foregroundStyle(DarkFantasyTheme.danger)
                            }
                            .buttonStyle(.forgedIcon(.iron, size: 36))
                            .accessibilityLabel("Decrease \(stat.fullName)")
                        }

                        // The − plate takes room once points go here: drop the
                        // second hint before the row runs past the plate. It
                        // widened the whole page (QA 2026-12-21, B55).
                        let hints = vm.perPointBenefits(for: stat)
                        ViewThatFits(in: .horizontal) {
                            perPointHints(hints)
                            perPointHints(Array(hints.prefix(1)))
                            EmptyView()
                        }

                        Spacer(minLength: 0)

                        Button { HapticManager.selection(); vm.increment(stat) } label: {
                            Image(systemName: "plus")
                                .font(DarkFantasyTheme.body.bold())
                                .foregroundStyle(DarkFantasyTheme.textOnGold)
                        }
                        .buttonStyle(.forgedIcon(.gold, size: 36))
                        .disabled(vm.availablePoints <= 0)
                        .opacity(vm.availablePoints > 0 ? 1 : 0.5)
                        .accessibilityLabel("Increase \(stat.fullName)")
                    }
                }

                if tooltipStat == stat {
                    Text(stat.description)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                        .padding(.horizontal, LayoutConstants.spaceMD)
                        .padding(.vertical, LayoutConstants.spaceMS)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .forgedPanel(small: true)
                        .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .forgedPanel(small: true, glow: delta > 0 ? DarkFantasyTheme.statBoosted.opacity(0.35) : .clear)
    }

    private func perPointHints(_ hints: [String]) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            ForEach(hints, id: \.self) { hint in
                ForgedTag(text: hint, ink: DarkFantasyTheme.textSuccess, height: 24)
            }
        }
    }

    /// "13 base + 3 gear + 2 new" — only the parts that aren't zero.
    static func breakdown(base: Int, gear: Int, new: Int) -> String {
        var parts = ["\(base) base"]
        if gear != 0 { parts.append("\(gear > 0 ? "+" : "−") \(abs(gear)) gear") }
        if new > 0 { parts.append("+ \(new) new") }
        return parts.joined(separator: " ")
    }

    // MARK: - Arena

    /// Where the hero stands in the arena: the tier's crest, the tier and any
    /// streak, the rating, the bar to the next tier, wins / losses / win rate.
    @ViewBuilder
    func arenaPanel(_ char: Character) -> some View {
        let rank = char.pvpRank
        let progress = char.pvpRankProgress
        let streak = char.pvpCurrentStreak
        let tier = rank.division.map { "\(rank.displayName) \($0)" } ?? rank.displayName

        VStack(spacing: 14) {
            HStack(spacing: LayoutConstants.spaceMD) {
                if let crest = ArenaRankMedallion.crestAsset(forTierKey: rank.key) {
                    Image(decorative: crest)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 84, height: 90)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Text(tier)
                            .font(DarkFantasyTheme.statArenaTier)
                            .tracking(0.5)
                            .foregroundStyle(DarkFantasyTheme.statTierInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if streak != 0 {
                            ForgedTag(
                                text: streak > 0 ? "↑\(streak) STREAK" : "↓\(-streak) STREAK",
                                ink: streak > 0 ? DarkFantasyTheme.statWinInk : DarkFantasyTheme.statLossInk,
                                height: 24
                            )
                        }
                    }
                    Text(char.pvpRating.formatted())
                        .font(DarkFantasyTheme.statArenaRating)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                        .monospacedDigit()
                    Text("rating")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            if let progress {
                VStack(spacing: 4) {
                    ForgedProgressBar(fraction: progress.fraction, height: 26)
                    HStack(spacing: 6) {
                        Text(tier)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.statTierInk)
                        Spacer(minLength: 0)
                        if let next = ArenaRankMedallion.crestAsset(forTierKey: progress.next.key) {
                            Image(decorative: next)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: 22, height: 23)
                        }
                        Text(nextTierLine(progress))
                            .font(DarkFantasyTheme.statPlateEffect)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(progress.ratingToNext) rating to \(nextTierName(progress))"))
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                arenaPlaque(icon: "icon-wins", value: "\(char.pvpWins)", word: "wins", ink: DarkFantasyTheme.statWinInk)
                arenaPlaque(icon: "icon-losses", value: "\(char.pvpLosses)", word: "losses", ink: DarkFantasyTheme.statLossInk)
                arenaPlaque(icon: "icon-fights", value: "\(char.pvpWinRate)%", word: "win rate", ink: DarkFantasyTheme.goldBright)
            }
        }
        .padding(18)
        .forgedPanel()
    }

    func nextTierName(_ progress: PvPRankProgress) -> String {
        progress.next.division.map { "\(progress.next.displayName) \($0)" } ?? progress.next.displayName
    }

    func nextTierLine(_ progress: PvPRankProgress) -> String {
        "\(nextTierName(progress)) · \(progress.ratingToNext) to go"
    }

    func arenaPlaque(icon: String, value: String, word: String, ink: Color) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(DarkFantasyTheme.statPlaqueValue)
                    .foregroundStyle(ink)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(word)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.ladderSub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        // Clear of the panel's rim and rivets (the words sat on the bottom rim).
        // 10 / 24 / 4: at 14 / 30 / 8 a third of a 402 pt screen read
        // "los…" and "win…" (audit 2026-12-22).
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 72)
        .forgedPanel(small: true)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Derived

    /// The numbers the stats add up to, as one ledger on a forged panel.
    func derivedLedger(_ rows: [(String, String)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack {
                    Text(row.0)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderName.opacity(0.85))
                    Spacer()
                    Text(row.1)
                        .font(DarkFantasyTheme.statLedgerValue)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.easeOut(duration: MotionConstants.tickUpShort), value: row.1)
                }
                .frame(height: 40)
                .accessibilityElement(children: .combine)

                if index < rows.count - 1 {
                    ForgedDivider(showsBoss: false, railHeight: 5)
                        .opacity(0.5)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .forgedPanel()
    }

    // MARK: - Gear bonuses

    /// What the worn gear adds, one tag per stat with its sign.
    @ViewBuilder
    func gearBonusTags(_ bonuses: [String: Int]) -> some View {
        if bonuses.isEmpty {
            Text("No equipment bonuses")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.ladderSub)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            TalentFlowLayout(spacing: 10) {
                ForEach(bonuses.sorted(by: { $0.key < $1.key }), id: \.key) { key, value in
                    let stat = StatType(rawValue: key.uppercased())
                    ForgedTag(
                        text: "\(key.uppercased()) \(value >= 0 ? "+" : "−")\(abs(value))",
                        icon: stat?.iconAsset,
                        ink: DarkFantasyTheme.ladderName,
                        height: 32
                    )
                    .accessibilityLabel("\(stat?.fullName ?? key) \(value >= 0 ? "plus" : "minus") \(abs(value))")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Sticky Save Bar

    @ViewBuilder
    func statsStickyBar(vm: CharacterViewModel) -> some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 0) {
                // Top shadow edge
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color.clear, DarkFantasyTheme.bgPrimary.opacity(0.95)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .frame(height: LayoutConstants.iconMD)

                HStack(spacing: LayoutConstants.spaceSM) {
                    Button("Reset") { vm.resetChanges() }
                        .buttonStyle(.ghost)
                        .frame(maxWidth: .infinity)

                    Button {
                        vm.saveStats()
                    } label: {
                        Text("Save Stats")
                    }
                    .buttonStyle(.primary)
                    .disabled(vm.isSaving)
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.bottom, LayoutConstants.spaceMD)
                .background(DarkFantasyTheme.bgPrimary.opacity(0.95))
                .overlay(alignment: .top) {
                    ForgedDivider(showsBoss: false, railHeight: 6)
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.easeOut(duration: 0.25), value: vm.hasChanges)
    }

    // MARK: - Prestige Card

    /// Shown only when the character sits at the level cap. Everything else
    /// about prestige (eligibility, reset, bonus) is server-authoritative.
    @ViewBuilder
    func prestigeCard(vm: CharacterViewModel) -> some View {
        let maxLevel = cache.gameConfig?.maxLevel ?? 50
        let level = appState.currentCharacter?.level ?? 0
        let currentPrestige = appState.currentCharacter?.prestige ?? 0

        if level >= maxLevel {
            VStack(spacing: LayoutConstants.spaceSM) {
                if showPrestigeConfirm {
                    Text("Reach Prestige \(currentPrestige + 1)? Level resets to 1 and talents are cleared. You keep gear, gold and gems, and gain a permanent all-stats bonus.")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                        .multilineTextAlignment(.center)

                    HStack(spacing: LayoutConstants.spaceSM) {
                        Button("Cancel") {
                            showPrestigeConfirm = false
                        }
                        .buttonStyle(.ghost)

                        Button {
                            showPrestigeConfirm = false
                            Task { await vm.prestige() }
                        } label: {
                            Text("Ascend")
                        }
                        .buttonStyle(.primary)
                        .buttonLoading(vm.isPrestiging)
                        .disabled(vm.isPrestiging)
                    }
                } else {
                    Text("Max level reached — ascend for a permanent stat bonus")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                        .multilineTextAlignment(.center)
                    Button {
                        HapticManager.light()
                        showPrestigeConfirm = true
                    } label: {
                        Text(currentPrestige > 0 ? "PRESTIGE \(currentPrestige + 1)" : "PRESTIGE")
                    }
                    .buttonStyle(.premium)
                }
            }
            .padding(LayoutConstants.cardPadding + 4)
            .forgedPanel(glow: DarkFantasyTheme.gold.opacity(0.3))
            .padding(.horizontal, LayoutConstants.spaceMS)
        }
    }

    // MARK: - Respec Stats

    @ViewBuilder
    func respecStatsCard(vm: CharacterViewModel) -> some View {
        let gemCost = 50
        let canAfford = (appState.currentCharacter?.gems ?? 0) >= gemCost

        VStack(spacing: LayoutConstants.spaceSM) {
            if showRespecConfirm {
                Text("Reset all stat points to base values? You will get all spent points back.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.ladderName)
                    .multilineTextAlignment(.center)

                HStack(spacing: LayoutConstants.spaceSM) {
                    Button("Cancel") {
                        showRespecConfirm = false
                    }
                    .buttonStyle(.ghost)

                    Button {
                        vm.respecStats()
                        showRespecConfirm = false
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text("CONFIRM · \(gemCost)")
                            Image(decorative: "icon-gems")
                                .resizable()
                                .frame(width: 18, height: 18)
                        }
                    }
                    .buttonStyle(.primary)
                    .buttonLoading(vm.isRespeccing)
                    .disabled(!canAfford || vm.isRespeccing)
                }
                .padding(LayoutConstants.cardPadding)
                .forgedPanel(small: true)
            } else {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Button {
                        if canAfford {
                            showRespecConfirm = true
                        } else {
                            HapticManager.light()
                            appState.showToast("Not enough gems", subtitle: "Respec costs \(gemCost) gems. Buy gems in the shop!", type: .error, actionLabel: "Shop") {
                                appState.mainPath.append(AppRoute.currencyPurchase())
                            }
                        }
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text("Respec · \(gemCost)")
                            Image(decorative: "icon-gems")
                                .resizable()
                                .frame(width: 18, height: 18)
                        }
                    }
                    .buttonStyle(.secondary)
                    .accessibilityLabel("Respec stats for \(gemCost) gems")

                    Button {
                        HapticManager.light()
                        appState.mainPath.append(AppRoute.buyStatPoints)
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text("Buy Points")
                            Image(decorative: "icon-gems")
                                .resizable()
                                .frame(width: 18, height: 18)
                        }
                    }
                    .buttonStyle(.premium)
                    .accessibilityLabel("Buy stat points")
                }
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
    }
}
