import SwiftUI

/// Daily Tribute — the week's seven chests in the vault (canvas 2026-11-04,
/// restaged 2026-12-26: Art's "сундук в воздухе, фон обрезан, все сундуки
/// одинаковые, галочки не кастомные").
///
/// One painting from the arch to the bottom edge of the screen, and on it,
/// top to bottom:
///   DAILY TRIBUTE · DAY N OF 7 · streak pill (close ✕ top-right)
///     → today's chest on the tribute stone (`TributeChestStage`): its name
///       and what it holds over it; tap or the CTA opens it, the reward rises
///       out, then the tribute reward card follows
///     → the week on a stone ledge (`TributeWeekLedge`): seven different
///       chests, pauper's box → amethyst reliquary, a wax seal on the opened
///     → OPEN THE CHEST / TO THE CASTLE · "Tomorrow: … · bone casket"
///
/// Day numbers all come from `vm.displayDay` (BUG-23) — the title, the chest,
/// the week and the reward card always agree. Rewards are server-authored
/// (`GameConfig.dailyLoginRewards`); the chests are presentation only.
struct DailyLoginDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: DailyLoginPopupViewModel?

    // BUG-53: single dismissal path. Routes through AppState's modal queue so
    // any queued modal (e.g. pending .levelUp) gets its turn after close, and
    // so pop-back paths can never resurrect the popup — the state lives on
    // AppState.showDailyLoginPopup, not on a local sheet binding.
    private func close() {
        appState.dismissDailyLoginPopup()
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()
            vault

            if let vm {
                if vm.isLoading {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                        .transaction { $0.animation = nil }
                } else if let data = vm.loginData {
                    content(data: data, vm: vm)
                } else {
                    ErrorStateView.loadFailed {
                        Task { await vm.loadData() }
                    }
                    .transaction { $0.animation = nil }
                }
            }
        }
        .claimRewardModal(config: Binding(
            get: { vm?.claimRewardConfig },
            set: { vm?.claimRewardConfig = $0 }
        ))
        .task {
            if vm == nil {
                let viewModel = DailyLoginPopupViewModel(appState: appState, cache: cache)
                vm = viewModel
                await viewModel.loadData()
            }
        }
    }

    // MARK: - Backdrop

    /// The treasure vault under the Descent's night grade, painted for a tall
    /// screen (`bg-tribute-vault`, 9:16): the floor fills the lower half, so
    /// the stone and the ledge stand on it, and the room runs to the bottom
    /// edge behind the week instead of ending at a panel. A pool of warm light
    /// where the chest stands; the bottom sinks into the dark for the buttons.
    private var vault: some View {
        ZStack {
            DescentBackdrop(
                asset: "bg-tribute-vault",
                dim: 0.05,
                aspect: 1530.0 / 2720.0,
                focusY: 0.5,
                lights: [DescentLight(center: CGPoint(x: 0.5, y: 0.55), radius: 0.62, strength: 0.55)]
            )
            DescentVignette(strength: 0.55)
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), DarkFantasyTheme.bgAbyss.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 220)
                Spacer(minLength: 0)
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 0),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.5), location: 0.35),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.82), location: 0.7),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.96), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 360)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: - Content

    @ViewBuilder
    private func content(data: DailyLoginData, vm: DailyLoginPopupViewModel) -> some View {
        let rewards = DailyReward.rewards(from: cache)
        let today = rewards.first(where: { $0.day == vm.displayDay })

        VStack(spacing: 0) {
            header(data: data, vm: vm)
                .padding(.top, LayoutConstants.spaceSM)
                .transaction { $0.animation = nil }

            TributeChestStage(
                day: vm.displayDay,
                reward: today,
                isOpen: vm.hasClaimed,
                isBusy: vm.isClaiming,
                onOpen: { Task { await vm.claimReward() } }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // The week takes its own height first; the stage gets the rest.
            weekPanel(rewards: rewards, vm: vm)
                .layoutPriority(1)
                .transaction { $0.animation = nil }
        }
    }

    // MARK: - Header

    private func header(data: DailyLoginData, vm: DailyLoginPopupViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Text(tr("Daily Tribute", "Ежедневная дань"))
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.gold)

            Text(tr("Day \(vm.displayDay) of 7", "День \(vm.displayDay) из 7"))
                .font(DarkFantasyTheme.cinematicTitle)
                .tracking(0.5)
                .foregroundStyle(
                    LinearGradient(
                        colors: [DarkFantasyTheme.goldBright, DarkFantasyTheme.gold],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 2)
                .accessibilityAddTraits(.isHeader)

            TributeStreakPill(text: streakLine(data: data, vm: vm), isLost: vm.streakIsLost)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, LayoutConstants.spaceLG)
        .overlay(alignment: .topTrailing) {
            Button {
                close()
            } label: {
                GameGlyph("xmark")
            }
            .buttonStyle(.closeButton)
            .accessibilityLabel("Close daily tribute")
            .padding(.trailing, LayoutConstants.screenPadding)
        }
    }

    /// One line, one meaning: how long the streak is and what keeps it.
    private func streakLine(data: DailyLoginData, vm: DailyLoginPopupViewModel) -> String {
        if vm.hasClaimed {
            return data.streak <= 1
                ? tr("Streak started · come back tomorrow", "Серия начата · приходи завтра")
                : tr("\(data.streak)-day streak · come back tomorrow", "Серия: \(data.streak) дн · приходи завтра")
        }
        if vm.streakIsLost {
            return tr("Streak lost · a new one starts today", "Серия потеряна · сегодня начнётся новая")
        }
        if data.streak == 0 || DailyLoginPopupViewModel.streakResets(data) {
            return tr("Open today's chest to start a streak", "Открой сегодняшний сундук и начни серию")
        }
        return tr("\(data.streak)-day streak · keep it lit", "Серия: \(data.streak) дн · не дай ей погаснуть")
    }

    // MARK: - Week panel

    /// The ledge with the week's chests, the way on, and tomorrow's promise.
    /// No plate behind it: the vault goes on under all three.
    private func weekPanel(rewards: [DailyReward], vm: DailyLoginPopupViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            TributeWeekLedge(rewards: rewards, displayDay: vm.displayDay, hasClaimed: vm.hasClaimed)
                // The ledge runs a little past the buttons' column on both sides.
                .padding(.horizontal, -LayoutConstants.spaceSM)

            cta(vm: vm)
                .padding(.top, LayoutConstants.space2XS)

            tomorrowLine(vm: vm)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
    }

    @ViewBuilder
    private func cta(vm: DailyLoginPopupViewModel) -> some View {
        if vm.hasClaimed {
            Button {
                close()
            } label: {
                Text(tr("To the Castle", "В замок"))
            }
            .buttonStyle(.secondary)
        } else {
            Button {
                Task { await vm.claimReward() }
            } label: {
                if vm.isClaiming {
                    ForgedCogLoader()
                        .tint(DarkFantasyTheme.textOnGold)
                } else {
                    Text(tr("Open the Chest", "Открыть сундук"))
                }
            }
            .buttonStyle(.primary)
            .disabled(vm.isClaiming)
        }
    }

    @ViewBuilder
    private func tomorrowLine(vm: DailyLoginPopupViewModel) -> some View {
        if let ahead = vm.giftAhead {
            TributeGiftLine(gift: ahead.gift, isToday: ahead.isToday, chest: TributeChest(day: 2))
        } else if let next = vm.nextDayReward {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text(tr("Tomorrow:", "Завтра:"))
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                TributeRewardIcon(reward: next, size: LayoutConstants.iconSM + 2)
                Text(next.label)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text("· \(TributeChest(day: next.day).phrase)")
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            }
            .font(DarkFantasyTheme.body)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityElement(children: .combine)
        }
    }
}
