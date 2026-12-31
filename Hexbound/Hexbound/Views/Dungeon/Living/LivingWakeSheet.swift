import SwiftUI

// MARK: - Waking a cleared dungeon

/// Everybody is slain. They stand up by themselves on the next day, or now for
/// gold or gems, once a day (2026-12-25; prices: `DUNGEON_LAPS` on the server).
/// The trophies with their chances say what it is for.
struct LivingWakeSheet: View {
    let vm: DungeonRoomViewModel
    let onWake: (DungeonWakePay) -> Void
    let onClose: () -> Void

    @Environment(AppState.self) private var appState
    @State private var offer: DungeonWakeOffer?
    @State private var isLost = false

    private var hero: Character? { appState.currentCharacter }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            Text(tr("Wake them now?", "Разбудить их сейчас?"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .accessibilityAddTraits(.isHeader)
            Text(tr("Everyone stands up again. The graves and chests fill anew; the gold sacks and crystals do not. This time you pick whom to fight.\(fightPrice)", "Все встанут снова. Могилы и сундуки наполнятся заново, мешки с золотом и кристаллы нет. На этот раз выбираешь, с кем драться.\(fightPrice)"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let offer {
                trophies(offer)
                buttons(offer)
            } else if isLost {
                Button(tr("Try again", "Ещё раз")) { Task { await load() } }
                    .buttonStyle(.secondary)
            } else {
                HexPulseLoader(.compact).frame(minHeight: 160)
            }
            Text(tomorrow)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: 340)
        .modalOverlay()
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) { GameGlyph("xmark") }
                .buttonStyle(.closeButton)
                .accessibilityLabel("Close")
                .padding(LayoutConstants.spaceXS)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .task { await load() }
        .accessibilityAddTraits(.isModal)
    }

    private func load() async {
        isLost = false
        offer = await vm.wakeOffer()
        isLost = offer == nil
    }

    /// Said before the gold is paid: the first lap cost its entry, and this one costs every fight (QA 2026-12-28).
    private var fightPrice: String {
        guard let stamina = offer?.fightStamina, stamina > 0 else { return "" }
        return tr(" Going in costs \(vm.dungeon?.energyCost ?? DungeonInfo.defaultRunCost) stamina, every fight \(stamina).", " Вход стоит \(vm.dungeon?.energyCost ?? DungeonInfo.defaultRunCost) выносливости, каждый бой \(stamina).")
    }

    private var tomorrow: String {
        guard let date = vm.lap?.wakeDate else { return tr("They wake by themselves tomorrow.", "Завтра они проснутся сами.") }
        let minutes = max(1, Int(date.timeIntervalSinceNow / 60))
        let time = minutes >= 60 ? tr("\(minutes / 60) h \(minutes % 60) min", "\(minutes / 60) ч \(minutes % 60) мин") : tr("\(minutes) min", "\(minutes) мин")
        return tr("They wake by themselves in \(time).", "Сами они проснутся через \(time).")
    }

    // MARK: Trophies

    private func trophies(_ offer: DungeonWakeOffer) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM), count: 4), spacing: LayoutConstants.inventoryRowGap) {
                ForEach(offer.trophies, id: \.name) { trophy in
                    VStack(spacing: LayoutConstants.space2XS) {
                        ItemCardView(
                            rarity: ItemRarity(rawValue: trophy.rarity) ?? .common,
                            imageKey: trophy.imageKey, imageUrl: trophy.imageUrl, fallbackIcon: "shippingbox",
                            context: .preview, onTap: {}
                        )
                        .allowsHitTesting(false)
                        .aspectRatio(1, contentMode: .fit)
                        Text(trophy.isFound ? tr("Found", "Найдено") : "\(Int(trophy.chance.rounded()))%")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(trophy.isFound ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.goldBright)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(trophy.name), \(trophy.isFound ? "found" : "\(Int(trophy.chance.rounded())) percent")")
                }
            }
            if offer.trophies.contains(where: { !$0.isFound }) {
                Text(tr("Every lap without one adds \(Int(offer.pityPoints))% to its chance.", "Каждый круг без него добавляет \(Int(offer.pityPoints))% к шансу."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    // On a short phone the grid took its second line and the sentence was cut.
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Price

    @ViewBuilder
    private func buttons(_ offer: DungeonWakeOffer) -> some View {
        if offer.lap.wakesFreely() {
            Button(tr("Wake them", "Разбудить их")) { onWake(.free) }
                .buttonStyle(.primary)
        } else if offer.lap.paidWakeUsed {
            Text(tr("You have woken them once today.", "Сегодня их уже будили."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
        } else {
            HStack(spacing: LayoutConstants.spaceSM) {
                Button { onWake(.gold) } label: {
                    price(offer.price.gold, icon: "reward-gold")
                }
                .buttonStyle(.primary)
                .opacity((hero?.gold ?? 0) >= offer.price.gold ? 1 : DarkFantasyTheme.opacityHeavy)
                .accessibilityLabel("Wake them for \(offer.price.gold) gold")
                Button { onWake(.gems) } label: {
                    price(offer.price.gems, icon: "icon-gems")
                }
                .buttonStyle(.premium)
                .opacity((hero?.gems ?? 0) >= offer.price.gems ? 1 : DarkFantasyTheme.opacityHeavy)
                .accessibilityLabel("Wake them for \(offer.price.gems) gems")
            }
            .disabled(vm.isWaking)
        }
    }

    private func price(_ value: Int, icon: String) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(icon).resizable().scaledToFit().frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
            Text(value.formatted(.number.locale(Locale(identifier: "en_US")))).font(DarkFantasyTheme.numeral).monospacedDigit()
        }
    }
}
