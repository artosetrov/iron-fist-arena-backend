import SwiftUI

// The living mine's words: tags hanging over the caves and the one panel under the
// picture. Few of them on purpose (Art, 2026-12-26: "very overloaded, nothing is clear").

// MARK: - Tags

/// What a tunnel says from afar: the haul, the time left, the price of the boards.
struct MineTagsLayer: View {
    let stage: MineStage
    let vm: GoldMineViewModel
    let tunnelCount: Int

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ZStack {
                ForEach(0..<tunnelCount, id: \.self) { index in
                    let words = tunnelWords(index, now: context.date)
                    tag(words.text, icon: words.icon, ink: words.ink, label: words.label, at: index) { stage.show(.tunnel(index)) }
                }
                if let shaft = vm.expedition {
                    tag("\(shaft.progress) / \(shaft.total)", icon: "mine-chest-closed", ink: DarkFantasyTheme.goldBright,
                        label: "Strongroom chest, \(shaft.progress) of \(shaft.total) carts", at: tunnelCount) { stage.show(.vault) }
                }
            }
        }
        .opacity(stage.showsTags ? 1 : 0)
        .animation(.easeOut(duration: MotionConstants.fast), value: stage.showsTags)
        .allowsHitTesting(stage.showsTags)
    }

    @ViewBuilder
    private func tag(_ text: String, icon: String, ink: Color, label: String, at index: Int, action: @escaping () -> Void) -> some View {
        if stage.tags.indices.contains(index) {
            Button {
                HapticManager.light()
                action()
            } label: {
                ForgedTag(text: text, icon: icon, ink: ink, height: 34)
                    .frame(minWidth: LayoutConstants.touchMin, minHeight: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .position(stage.tags[index])
        }
    }

    private func tunnelWords(_ index: Int, now: Date) -> (text: String, icon: String, ink: Color, label: String) {
        let name = GoldMineViewModel.mineName(for: index)
        guard index < vm.maxSlots else {
            let price = index == vm.maxSlots ? vm.slotCost : nil
            // Its price in gems, or the lock: the painted lock was a dark spot on the iron tag.
            return (price.map { "\($0)" } ?? "Shut", price == nil ? "mark-lock" : "icon-gems", DarkFantasyTheme.textSecondary,
                    price.map { "\(name), boarded up, \($0) gems" } ?? "\(name), boarded up")
        }
        switch vm.phase(index, now: now) {
        case .idle:
            return ("Send", "mark-arrow-down", DarkFantasyTheme.textPrimary, "\(name), empty")
        case .mining:
            let left = vm.timeLeft(index, now: now).map { GoldMineViewModel.clock($0) } ?? ""
            return (left, "mark-clock", DarkFantasyTheme.textPrimary, "\(name), \(left) left")
        case .ready:
            let gold = vm.slot(index).reward
            return (gold.map { "\($0)" } ?? "Full", "icon-gold", DarkFantasyTheme.goldBright,
                    gold.map { "\(name), full: \($0) gold" } ?? "\(name), full")
        }
    }
}

// MARK: - The panel

/// The forged panel at the foot of the picture, with its cross.
struct MinePanel<Content: View>: View {
    let title: String
    var titleFont: Font = DarkFantasyTheme.title
    let onClose: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            HStack(alignment: .top) {
                Text(title)
                    .font(titleFont)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: LayoutConstants.spaceSM)
                Button(action: onClose) { GameGlyph("xmark") }
                    .buttonStyle(.closeButton)
                    .accessibilityLabel("Close")
            }
            content
        }
        .padding(LayoutConstants.spaceLG)
        .frame(maxWidth: 480, alignment: .leading)
        .forgedPanel()
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.bottom, LayoutConstants.spaceSM)
        .accessibilityAction(.escape, onClose)
    }
}

// MARK: - A tunnel

struct MineTunnelPanel: View {
    let index: Int
    let vm: GoldMineViewModel
    let onSend: () -> Void
    let onHaul: () -> Void
    let onRide: () -> Void
    let onDetails: () -> Void
    let onClose: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            MinePanel(title: GoldMineViewModel.mineName(for: index), onClose: onClose) {
                if index >= vm.maxSlots {
                    sealed
                } else {
                    open(phase: vm.phase(index, now: now), now: now)
                }
            }
        }
    }

    // MARK: Boarded up

    @ViewBuilder
    private var sealed: some View {
        if index == vm.maxSlots {
            line(vm.runLengthLabel.map { "Boarded up. Behind the boards is one more cart every \($0)." }
                ?? "Boarded up. Behind the boards is one more cart.")
            Button {
                Task { await vm.buySlot() }
            } label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(vm.slotCost.map { "Break the Boards · \($0)" } ?? "Break the Boards")
                    MineIcon(name: "icon-gems", size: 22)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(vm.isBuyingSlot || vm.slotCost == nil)
            .accessibilityLabel(vm.slotCost.map { "Open this tunnel for \($0) gems" } ?? "Open this tunnel")
        } else {
            line("Boarded up. The \(GoldMineViewModel.mineName(for: vm.maxSlots)) has to be opened first.")
        }
    }

    // MARK: Open

    @ViewBuilder
    private func open(phase: GoldMineViewModel.TunnelPhase, now: Date) -> some View {
        let slot = vm.slot(index)
        switch phase {
        case .idle:
            line(vm.runLengthLabel.map { "The rails are empty. Send a cart: it is back with gold in \($0)." }
                ?? "The rails are empty. Send a cart down.")
            if let economy = vm.economy { amount("\(economy.rewardMin)–\(economy.rewardMax)", gems: nil) }
            Button(action: onSend) { Text("Send Cart").frame(maxWidth: .infinity) }
                .buttonStyle(.primary)
                .disabled(vm.isBusy(index))
        case .mining:
            line("The cart is down there. It comes up by itself.")
            HStack(spacing: LayoutConstants.spaceSM) {
                MineIcon(name: "icon-hourglass", size: 28)
                Text(vm.timeLeft(index, now: now).map { GoldMineViewModel.clock($0) } ?? "")
                    .font(DarkFantasyTheme.numeralHuge)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .monospacedDigit()
            }
            ForgedProgressBar(fraction: vm.progress(index, now: now), height: 18)
            extras(slot, now: now)
        case .ready:
            line("Full. Haul it up before somebody counts it.")
            amount(slot.reward.map { "\($0)" } ?? "?", gems: slot.gemReward)
            Button(action: onHaul) { Text("Haul Up").frame(maxWidth: .infinity) }
                .buttonStyle(.primary)
                .disabled(vm.isBusy(index) || vm.isCollectingAll)
            extras(slot, now: now)
        }
    }

    private func amount(_ gold: String, gems: Int?) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            MineIcon(name: "icon-gold", size: 28)
            Text(gold)
                .font(DarkFantasyTheme.numeralHuge)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            if let gems, gems > 0 {
                MineIcon(name: "icon-gems", size: 24)
                Text("\(gems)")
                    .font(DarkFantasyTheme.numeralHuge)
                    .foregroundStyle(DarkFantasyTheme.cyan)
            }
        }
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(gold) gold" + (gems.map { $0 > 0 ? " and \($0) gems" : "" } ?? ""))
    }

    /// The ride and the double haul, then the way to everything else.
    private func extras(_ slot: GoldMineSlotResponse, now: Date) -> some View {
        let rides = vm.economy?.ride?.ridesLeft(now: now)
        let canRide = !slot.hasPlayedMinigame && rides != 0
        return VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Button(action: onRide) {
                    option("icon-mine-bonus", slot.hasPlayedMinigame ? "Ride Done" : (rides.map { "Ride · \($0) left" } ?? "Ride"))
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
                .disabled(!canRide || vm.isStartingRide)
                .accessibilityLabel(canRide ? "Ride the cart" : "No ride for this cart")

                Button {
                    Task { await vm.boost(slotIndex: index) }
                } label: {
                    if slot.isBoosted {
                        option("icon-mine-boost", "Doubled")
                    } else {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            option("icon-mine-boost", vm.boostCost.map { "Double · \($0)" } ?? "Double")
                            MineIcon(name: "icon-gems", size: 18)
                        }
                    }
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.cyan))
                .disabled(slot.isBoosted || vm.boostCost == nil || vm.isBusy(index))
                .accessibilityLabel(slot.isBoosted ? "This cart is doubled" : vm.boostCost.map { "Double the haul for \($0) gems" } ?? "Double the haul")
            }
            Button("Details and chest odds", action: onDetails)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .underline()
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin)
                .contentShape(Rectangle())
        }
    }

    private func option(_ icon: String, _ text: String) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            MineIcon(name: icon, size: 20)
            Text(text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The strongroom

struct MineVaultPanel: View {
    let expedition: ActiveShaft?
    let economy: GoldMineEconomy?
    let onClose: () -> Void

    var body: some View {
        MinePanel(title: "Strongroom", onClose: onClose) {
            let total = expedition?.total ?? 5
            Text("Every \(total) carts you haul up open the chest. The rest of the gold goes to the king, for his water.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let economy {
                HStack(spacing: LayoutConstants.spaceSM) {
                    MineIcon(name: "icon-gold", size: 28)
                    Text("\(economy.chestGold)").foregroundStyle(DarkFantasyTheme.goldBright)
                    MineIcon(name: "icon-gems", size: 24)
                    Text("\(economy.chestGems)").foregroundStyle(DarkFantasyTheme.cyan)
                }
                .font(DarkFantasyTheme.numeralHuge)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("The chest holds \(economy.chestGold) gold and \(economy.chestGems) gems")
            }
            if let expedition {
                ForgedProgressBar(fraction: expedition.fraction, height: 18)
                Text("\(expedition.progress) of \(expedition.total) carts")
                    .font(DarkFantasyTheme.numeral)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - A find

struct MineFindPanel: View {
    let find: MineFind
    let onClose: () -> Void
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        MinePanel(title: language(find.title.en, find.title.ru), titleFont: language.sectionFont, onClose: onClose) {
            Text(language(find.story.en, find.story.ru))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
