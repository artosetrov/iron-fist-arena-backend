import SwiftUI

/// Which tunnel's details sheet is open.
struct MineTunnelTarget: Identifiable, Equatable {
    let id: Int
}

/// Everything about a tunnel: what its cart brings, the ride's terms and the
/// secret chests' odds, the double haul, the tunnel's history. Behind "Details"
/// on the living mine's panel; carts are sent and hauled up there, not here.
struct MineTunnelSheet: View {
    let index: Int
    @Bindable var vm: GoldMineViewModel
    /// The ride is a full-screen cover; the parent closes this sheet
    /// first and opens the ride once it is gone.
    let onRide: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var showsOdds = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let phase = vm.phase(index, now: now)
            let slot = vm.slot(index)
            ScrollView {
                VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
                    header(phase: phase)
                    artPanel(phase: phase, now: now)
                    haulRow(phase: phase, slot: slot)
                    if phase != .idle {
                        rideRows(slot: slot, now: now)
                        boostRow(slot: slot)
                    }
                    if let stats = slot.stats, stats.sessionsCompleted > 0 {
                        statsLine(stats)
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, LayoutConstants.spaceLG)
                .padding(.bottom, LayoutConstants.spaceLG)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .forgedDialog(
            tr("Secret Chest Odds", "Шансы тайного сундука"),
            isPresented: $showsOdds,
            medal: .key,
            message: vm.economy?.ride?.oddsText,
            actions: [.cancel(tr("Close", "Закрыть"))]
        )
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(DarkFantasyTheme.bgSecondary)
    }

    // MARK: Header

    private func header(phase: GoldMineViewModel.TunnelPhase) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(GoldMineViewModel.mineName(for: index))
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text(subtitle(phase))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                GameGlyph("xmark")
            }
            .buttonStyle(.closeButton)
            .accessibilityLabel("Close tunnel details")
        }
    }

    private func subtitle(_ phase: GoldMineViewModel.TunnelPhase) -> String {
        switch phase {
        case .idle: return tr("The rails are empty.", "Рельсы пусты.")
        case .mining: return tr("The cart is on its way up.", "Вагонетка поднимается.")
        case .ready: return tr("The cart is full. Haul it up!", "Вагонетка полна. Поднимай!")
        }
    }

    // MARK: Art + rails + timer

    private func artPanel(phase: GoldMineViewModel.TunnelPhase, now: Date) -> some View {
        ZStack(alignment: .topTrailing) {
            MineTunnelArt(index: index, dimmed: phase == .idle)
            LinearGradient(
                colors: [DarkFantasyTheme.bgPrimary.opacity(0.1), DarkFantasyTheme.bgPrimary.opacity(0.9)],
                startPoint: .top,
                endPoint: .bottom
            )
            .accessibilityHidden(true)

            if phase == .mining, let left = vm.timeLeft(index, now: now) {
                VStack(alignment: .trailing, spacing: 0) {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        MineIcon(name: "icon-hourglass", size: 24)
                        Text(GoldMineViewModel.clock(left))
                            .font(DarkFantasyTheme.numeralHuge)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .monospacedDigit()
                    }
                    if let run = vm.runLengthLabel {
                        Text(tr("of \(run)", "из \(run)"))
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.vertical, LayoutConstants.spaceXS)
                .background(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .fill(DarkFantasyTheme.bgPrimary.opacity(0.8))
                )
                .padding(LayoutConstants.spaceMS)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(GoldMineViewModel.clock(left)) left")
            }

            MineRails(
                progress: phase == .idle ? 0 : (phase == .ready ? 1 : vm.progress(index, now: now)),
                cart: phase == .idle ? MineRails.emptyCart : MineRails.fullCart,
                cartWidth: 84,
                cartInset: LayoutConstants.spaceMS
            )
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(phase == .ready ? DarkFantasyTheme.gold : DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
    }

    // MARK: What the cart brings

    @ViewBuilder
    private func haulRow(phase: GoldMineViewModel.TunnelPhase, slot: GoldMineSlotResponse) -> some View {
        if phase == .ready, let reward = slot.reward {
            infoRow(label: tr("In the cart", "В вагонетке")) {
                MineIcon(name: "icon-gold", size: 20)
                Text("\(reward)")
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                if let gems = slot.gemReward, gems > 0 {
                    Text("·").foregroundStyle(DarkFantasyTheme.textTertiary)
                    MineIcon(name: "icon-gems", size: 20)
                    Text("\(gems)")
                        .foregroundStyle(DarkFantasyTheme.cyan)
                }
            }
        } else if let economy = vm.economy {
            let times = slot.isBoosted && phase != .idle ? (vm.boostMultiplier ?? 1) : 1
            infoRow(label: tr("This cart brings", "Эта вагонетка привезёт")) {
                MineIcon(name: "icon-gold", size: 20)
                Text("\(economy.rewardMin * times)–\(economy.rewardMax * times)")
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Text("·").foregroundStyle(DarkFantasyTheme.textTertiary)
                MineIcon(name: "icon-gems", size: 20)
                Text("\(economy.gemMin * times)–\(economy.gemMax * times)")
                    .foregroundStyle(DarkFantasyTheme.cyan)
                Text("(\(Int((economy.gemChance * 100).rounded()))%)")
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
        }
    }

    private func infoRow<Value: View>(label: String, @ViewBuilder value: () -> Value) -> some View {
        // One line when it fits, label above the numbers when it doesn't —
        // never shrink the 16 pt text.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text(label)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer(minLength: LayoutConstants.spaceSM)
                value()
            }
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(label)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                HStack(spacing: LayoutConstants.spaceXS) {
                    value()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(DarkFantasyTheme.body)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceMS)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .fill(DarkFantasyTheme.bgPrimary.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: The ride (optional)

    @ViewBuilder
    private func rideRows(slot: GoldMineSlotResponse, now: Date) -> some View {
        let left = vm.economy?.ride?.ridesLeft(now: now)
        optionRow(
            icon: "icon-mine-bonus",
            title: tr("Runaway Cart", "Беглая вагонетка"),
            tag: left.map { tr("\($0) left today", "Осталось сегодня: \($0)") },
            text: rideText(now: now),
            accent: DarkFantasyTheme.gold
        ) {
            if slot.hasPlayedMinigame {
                doneLabel(tr("Done", "Готово"), color: DarkFantasyTheme.success)
            } else if left == 0 {
                doneLabel(tr("Tomorrow", "Завтра"), color: DarkFantasyTheme.textSecondary)
            } else {
                Button {
                    onRide()
                } label: {
                    Text(tr("Ride", "Прокатиться"))
                }
                .buttonStyle(.compactPrimary)
                .disabled(vm.isStartingRide)
                .accessibilityLabel("Ride the cart")
            }
        }
        if let terms = vm.economy?.ride {
            optionRow(
                icon: "mine-chest-closed",
                title: tr("Secret chests", "Тайные сундуки"),
                tag: terms.chestsFound > 0 ? tr("\(terms.chestsFound) found", "Найдено: \(terms.chestsFound)") : nil,
                text: terms.chestsToGear == 1
                    ? tr("The next one holds rare gear or better.", "В следующем редкая вещь или лучше.")
                    : tr("Rare gear or better within \(terms.chestsToGear) chests.", "Редкая вещь или лучше через сундуков: \(terms.chestsToGear)."),
                accent: DarkFantasyTheme.gold
            ) {
                Button(tr("Odds", "Шансы")) { showsOdds = true }
                    .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
                    .accessibilityLabel("Secret chest odds")
            }
        }
    }

    private func rideText(now: Date) -> String {
        guard let terms = vm.economy?.ride else { return tr("Load gold on both sides and keep the cart level.", "Грузи золото с обеих сторон и держи вагонетку ровно.") }
        if terms.ridesLeft(now: now) == 0, let reset = terms.resetDate {
            return tr("Today's rides are done. New ones in \(GoldMineViewModel.clock(reset.timeIntervalSince(now))).", "Заезды на сегодня кончились. Новые через \(GoldMineViewModel.clock(reset.timeIntervalSince(now))).")
        }
        let best = terms.bestGold > 0 ? tr(" Your best: \(terms.bestGold).", " Твой рекорд: \(terms.bestGold).") : ""
        return tr("Load gold on both sides and keep her level: up to \(terms.maxGold) gold on top.", "Грузи золото с обеих сторон и держи её ровно: до \(terms.maxGold) золота сверху.") + best
    }

    // MARK: Double haul

    private func boostRow(slot: GoldMineSlotResponse) -> some View {
        optionRow(
            icon: "icon-mine-boost",
            title: tr("Double haul", "Двойной груз"),
            tag: nil,
            text: boostText,
            accent: DarkFantasyTheme.cyan
        ) {
            if slot.isBoosted {
                doneLabel(tr("Active", "Работает"), color: DarkFantasyTheme.cyan)
            } else {
                Button {
                    Task { await vm.boost(slotIndex: index) }
                } label: {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Text(vm.boostCost.map { "\($0)" } ?? "—")
                        MineIcon(name: "icon-gems", size: 18)
                    }
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.cyan))
                .disabled(vm.boostCost == nil || vm.isBusy(index))
                .accessibilityLabel(vm.boostCost.map { "Double the haul for \($0) gems" } ?? "Double the haul")
            }
        }
    }

    private var boostText: String {
        switch vm.boostMultiplier {
        case 2?: return tr("This cart comes back with twice the gold and gems.", "Эта вагонетка вернётся с двойным золотом и камнями.")
        case let times?: return tr("This cart comes back with \(times)× the gold and gems.", "Эта вагонетка вернётся с золотом и камнями ×\(times).")
        case nil: return tr("This cart comes back with more gold and gems.", "Эта вагонетка вернётся с прибавкой золота и камней.")
        }
    }

    // MARK: History

    private func statsLine(_ stats: GoldMineSlotStatsResponse) -> some View {
        Text(tr("From this tunnel so far: \(compact(stats.totalGoldMined)) gold in \(stats.sessionsCompleted) \(stats.sessionsCompleted == 1 ? "cart" : "carts"), best cart \(stats.bestHaul).", "Из этого туннеля всего: \(compact(stats.totalGoldMined)) золота, вагонеток: \(stats.sessionsCompleted), лучшая привезла \(stats.bestHaul)."))
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func compact(_ value: Int) -> String {
        value >= 1000 ? String(format: "%.1fK", Double(value) / 1000) : "\(value)"
    }

    // MARK: Building blocks

    private func optionRow<Trailing: View>(
        icon: String,
        title: String,
        tag: String?,
        text: String,
        accent: Color,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
            MineIcon(name: icon, size: 40)
                .frame(width: 52, height: 52)
                .background(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .fill(accent.opacity(0.12))
                )
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(title)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    if let tag {
                        Text(tag)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                    }
                }
                Text(text)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            trailing()
        }
        .padding(LayoutConstants.spaceMS)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .fill(DarkFantasyTheme.bgPrimary.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(accent.opacity(0.4), lineWidth: 1)
        )
    }

    private func doneLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(DarkFantasyTheme.buttonLabelCompact)
            .tracking(0.5)
            .foregroundStyle(color)
            .padding(.horizontal, LayoutConstants.spaceMS)
            .padding(.vertical, LayoutConstants.spaceXS)
            .overlay(Capsule().stroke(color.opacity(0.6), lineWidth: 1))
    }
}
