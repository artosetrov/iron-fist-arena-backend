import SwiftUI

/// Session summary — "Victory Ledger" (design 2026-10-15).
///
/// Order is by importance: the verdict (score + W/L run), where the player
/// stands on the ladder now, what they earned, what's left today, and a way
/// straight back into a fight. On-demand (Hero → Session Stats) and shown by
/// itself only after a series of fights (`AppState.leaveCombatToHub`).
struct SessionSummaryView: View {
    let characterId: String
    let onDismiss: () -> Void

    @Environment(AppState.self) private var appState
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
            let newVM = SessionSummaryViewModel(characterId: characterId)
            vm = newVM
            await newVM.load()
        }
    }

    @ViewBuilder
    private func content(vm: SessionSummaryViewModel) -> some View {
        if vm.isLoading && vm.summary == nil {
            HexPulseLoader(.compact)
                .tint(DarkFantasyTheme.gold)
        } else if let summary = vm.summary {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: LayoutConstants.sectionGap) {
                        verdictHeader(summary)
                            .staggeredAppear(index: 0)
                        if let rating = summary.rating {
                            rankPanel(rating: rating, change: summary.ratingChange)
                                .staggeredAppear(index: 1)
                        }
                        rewardsRow(summary)
                            .staggeredAppear(index: 2)
                        if let quests = summary.quests, !quests.isEmpty {
                            questsPanel(quests)
                                .staggeredAppear(index: 3)
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.top, LayoutConstants.spaceLG)
                    .padding(.bottom, LayoutConstants.spaceMD)
                }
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

    // MARK: - Verdict

    /// Score on a forged medal row, the verdict in Pirata between dividers,
    /// and the run as round studs with a skull for each loss (Art, 2026-12-21:
    /// "очень шаблонно").
    private func verdictHeader(_ summary: SessionSummaryData) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text("Session Complete")
                .font(DarkFantasyTheme.cardTitle)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.textSecondary)

            HStack(spacing: LayoutConstants.spaceMD) {
                scoreSide(value: summary.wins, label: "Wins", ink: DarkFantasyTheme.goldBright)
                Image("rush-ui-combat-skull")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34)
                    .frame(width: 54, height: 54)
                    .background(ForgedIconPlate(kind: .iron))
                    .accessibilityHidden(true)
                scoreSide(value: summary.losses, label: "Losses", ink: DarkFantasyTheme.textDanger)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(summary.wins) wins, \(summary.losses) losses")

            HStack(spacing: LayoutConstants.spaceSM) {
                ForgedDivider(showsBoss: false)
                Text(Self.titleCase(summary.verdict))
                    .font(DarkFantasyTheme.title)
                    .tracking(0.5)
                    .foregroundStyle(summary.wins >= summary.losses ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .fixedSize()
                ForgedDivider(showsBoss: false)
            }

            if let results = summary.results, !results.isEmpty {
                HStack(spacing: LayoutConstants.spaceXS) {
                    ForEach(Array(results.suffix(8).enumerated()), id: \.offset) { _, r in
                        resultPip(isWin: r == "W")
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Results: " + results.map { $0 == "W" ? "win" : "loss" }.joined(separator: ", "))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func scoreSide(value: Int, label: String, ink: Color) -> some View {
        VStack(spacing: 0) {
            Text("\(value)")
                .font(DarkFantasyTheme.numeralHuge)
                .foregroundStyle(ink)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4, y: 2)
                .monospacedDigit()
            Text(label)
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .frame(minWidth: 72)
    }

    /// One fight of the run: a gold stud with a tick, or an iron one with a skull.
    private func resultPip(isWin: Bool) -> some View {
        ZStack {
            if isWin {
                Image(systemName: "checkmark")
                    .font(DarkFantasyTheme.iconMini.bold())
                    .foregroundStyle(DarkFantasyTheme.textOnGold)
            } else {
                Image("rush-ui-combat-skull")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
            }
        }
        .frame(width: 32, height: 32)
        .background(ForgedIconPlate(kind: isWin ? .gold : .iron))
    }

    /// "BLOODIED" → "Bloodied", "EVEN BLADES" → "Even Blades".
    static func titleCase(_ text: String) -> String {
        text.lowercased().split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
            .replacingOccurrences(of: "-f", with: "-F")
    }

    // MARK: - Rank

    @ViewBuilder
    private func rankEmblem(_ key: String) -> some View {
        let asset = "achievement-rank-\(key)"
        if UIImage(named: asset) != nil {
            Image(asset).resizable().scaledToFit()
        } else {
            Image(systemName: "shield.lefthalf.filled")
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.gold)
        }
    }

    private func rankPanel(rating: SessionRating, change: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            rankEmblem(rating.tierKey)
                .frame(width: 64, height: 64)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6, y: 3)

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                HStack(alignment: .center) {
                    Text(rating.label)
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: LayoutConstants.spaceXS)
                    if change != 0 {
                        ForgedTag(
                            text: "\(change > 0 ? "+" : "−")\(abs(change))",
                            ink: change > 0 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.textDanger,
                            height: 26
                        )
                    }
                }

                ForgedProgressBar(fraction: max(0.02, min(1, rating.progress)), height: 20)
                    .overlay {
                        Text("\(rating.current)")
                            .font(DarkFantasyTheme.numeral)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
                            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                            .monospacedDigit()
                    }

                if let next = rating.nextLabel, let pts = rating.pointsToNext {
                    (Text("\(pts)").font(DarkFantasyTheme.numeral).foregroundStyle(DarkFantasyTheme.goldBright)
                     + Text(" to \(next)").font(DarkFantasyTheme.uiLabel).foregroundStyle(DarkFantasyTheme.textSecondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
        }
        .padding(LayoutConstants.spaceMD)
        .forgedPanel(glow: DarkFantasyTheme.gold.opacity(0.25))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Rewards

    private func rewardsRow(_ summary: SessionSummaryData) -> some View {
        let loot = summary.loot ?? []
        return HStack(spacing: LayoutConstants.spaceSM) {
            rewardTile(icon: "icon-gold", value: summary.goldEarned, label: "Gold", color: DarkFantasyTheme.goldBright)
            rewardTile(icon: "icon-xp", value: summary.xpEarned, label: "XP", color: DarkFantasyTheme.textPrimary)

            Button {
                HapticManager.light()
                showLoot = true
            } label: {
                VStack(spacing: LayoutConstants.spaceXS) {
                    Image(loot.isEmpty ? "rush2-chest-wood-closed" : "rush2-chest-gold-open")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .opacity(loot.isEmpty ? 0.55 : 1)
                    Text("\(summary.itemsGained)")
                        .font(DarkFantasyTheme.numeralLarge)
                        .foregroundStyle(loot.isEmpty ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.textPrimary)
                    Text(loot.isEmpty ? "No Loot" : "View Loot")
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(loot.isEmpty ? DarkFantasyTheme.textTertiaryAA : DarkFantasyTheme.gold)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 112)
                .forgedWell(tint: loot.isEmpty ? DarkFantasyTheme.bgTertiary : DarkFantasyTheme.gold)
            }
            .buttonStyle(.plain)
            .disabled(loot.isEmpty)
            .accessibilityLabel("\(summary.itemsGained) items looted")
            .accessibilityHint(loot.isEmpty ? "" : "Shows the items")
        }
    }

    private func rewardTile(icon: String, value: Int, label: String, color: Color) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 26)
                .frame(width: 44, height: 44)
                .background(ForgedIconPlate(kind: .round))
            HStack(spacing: 0) {
                Text("+").font(DarkFantasyTheme.numeralLarge).foregroundStyle(color)
                NumberTickUpText(value: value, color: color, font: DarkFantasyTheme.numeralLarge)
            }
            Text(label)
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, LayoutConstants.spaceXS)
        .frame(maxWidth: .infinity, minHeight: 112)
        .forgedWell(tint: color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Plus \(value) \(label)")
    }

    // MARK: - Quests

    private func questsPanel(_ quests: [SessionQuest]) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            HStack(alignment: .center) {
                Text("Daily Quests")
                    .font(DarkFantasyTheme.section)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Spacer()
                ForgedTag(text: "\(quests.filter(\.done).count) / \(quests.count)", ink: DarkFantasyTheme.textPrimary, height: 26)
            }
            ForgedDivider()

            ForEach(quests) { quest in
                questRow(quest)
            }
        }
        .padding(LayoutConstants.spaceMD)
        .forgedPanel()
    }

    private func questRow(_ quest: SessionQuest) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            ZStack {
                if quest.done {
                    Image(systemName: "checkmark")
                        .font(DarkFantasyTheme.iconMini.bold())
                        .foregroundStyle(DarkFantasyTheme.textOnGold)
                }
            }
            .frame(width: 30, height: 30)
            .background(ForgedIconPlate(kind: quest.done ? .gold : .iron))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(quest.title)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(quest.claimed ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if !quest.done {
                    ForgedProgressBar(
                        fraction: quest.target > 0 ? max(0.02, min(1, Double(quest.progress) / Double(quest.target))) : 0,
                        height: 14
                    )
                }
            }

            Spacer(minLength: LayoutConstants.spaceSM)

            if quest.done && !quest.claimed {
                Button("Claim") {
                    appState.mainPath.append(AppRoute.dailyQuests)
                }
                .buttonStyle(.primary)
                .frame(width: 96)
                .accessibilityLabel("Claim reward for \(quest.title)")
            } else if quest.claimed {
                ForgedTag(text: "Claimed", ink: DarkFantasyTheme.success, height: 24)
            } else {
                Text("\(quest.progress)/\(quest.target)")
                    .font(DarkFantasyTheme.numeral)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .monospacedDigit()
            }
        }
        .frame(minHeight: 40)
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                // Summary is pushed from the hub root — go straight to the arena.
                appState.mainPath = NavigationPath()
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
                    appState.mainPath.append(AppRoute.arena)
                }
            } label: {
                Text("Fight Again")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)

            Button {
                onDismiss()
            } label: {
                Text("Return to City")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
        .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Loot sheet

    private func lootSheet(_ loot: [SessionLoot]) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            Text("Loot This Session")
                .font(DarkFantasyTheme.cardTitle)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.gold)
                .padding(.top, LayoutConstants.spaceLG)

            ScrollView {
                VStack(spacing: LayoutConstants.spaceSM) {
                    ForEach(Array(loot.enumerated()), id: \.offset) { _, item in
                        HStack(spacing: LayoutConstants.spaceMS) {
                            ItemImageView(imageKey: item.imageKey, imageUrl: nil)
                                .frame(width: 44, height: 44)
                                .background(
                                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                                        .fill(DarkFantasyTheme.bgTertiary)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                                        .stroke(item.rarityColor.opacity(0.7), lineWidth: 1.5)
                                )
                            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                                Text(item.name)
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                                Text(item.rarity.capitalized)
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(item.rarityColor)
                            }
                            Spacer()
                        }
                    }
                }
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DarkFantasyTheme.bgSecondary.ignoresSafeArea())
    }
}
