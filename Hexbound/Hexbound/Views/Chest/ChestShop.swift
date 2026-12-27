import SwiftUI

/// Four chests for gold. The old one counts toward a bigger one, and what lies in it
/// stays. Choosing and paying are two taps: the largest costs 45 000.
struct ChestShop: View {
    /// The thing that goes in as soon as the chest is his.
    let waiting: Item?
    var onBought: () -> Void = {}
    let onClose: () -> Void

    @Environment(AppState.self) private var appState
    @State private var chosen: Int?
    @State private var isBuying = false

    private var chest: ChestStore { ChestStore.shared }
    private var gold: Int { appState.currentCharacter?.gold ?? 0 }
    private var choice: ChestStore.Offer? {
        chest.offers.first { $0.tier == chosen && $0.cost != nil } ?? chest.offers.first { $0.cost != nil }
    }
    private var canPay: Bool { gold >= (choice?.cost ?? .max) }

    private var line: String {
        if let waiting {
            return chest.isOwned
                ? "No room for \(waiting.itemName). It goes into the bigger chest at once."
                : "Buy one, and \(waiting.itemName) goes straight in. All your heroes share it."
        }
        return chest.isOwned
            ? "Your old chest counts toward the price. Everything in it stays."
            : "One chest for all your heroes."
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgBackdrop
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)

            VStack(spacing: LayoutConstants.spaceMS) {
                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(chest.isOwned ? "A Bigger Chest" : "Your Own Chest")
                        .font(DarkFantasyTheme.title)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(line)
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, LayoutConstants.spaceLG)

                ForEach(chest.offers) { row($0) }

                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(canPay ? "In your purse" : "You are short")
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(canPay ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.textDanger)
                    CurrencyDisplay(gold: canPay ? gold : (choice?.cost ?? 0) - gold, size: .compact, currencyType: .gold,
                                    animated: false, textColorOverride: canPay ? nil : DarkFantasyTheme.textDanger)
                }

                Button(action: buy) {
                    if isBuying {
                        ForgedCogLoader().tint(DarkFantasyTheme.textOnGold)
                    } else {
                        HStack(spacing: LayoutConstants.spaceSM) {
                            Text("Buy")
                            CurrencyDisplay(gold: choice?.cost ?? 0, size: .compact, currencyType: .gold, animated: false,
                                            textColorOverride: canPay ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.forgedInkDisabled)
                        }
                    }
                }
                .buttonStyle(.primary)
                .disabled(!canPay || isBuying || choice == nil)
                .accessibilityLabel("Buy \(choice?.name ?? "") for \(choice?.cost ?? 0) gold")
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceLG)
            .frame(maxWidth: LayoutConstants.itemCardMaxWidth)
            .forgedPanel()
            .overlay(alignment: .topTrailing) {
                ItemCardClose(action: onClose)
                    .offset(x: LayoutConstants.spaceSM, y: -LayoutConstants.spaceSM)
                    .disabled(isBuying)
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
        }
        .accessibilityAddTraits(.isModal)
        .task { if chest.offers.isEmpty { _ = await StashService(appState: appState).loadStash() } }
    }

    private func row(_ offer: ChestStore.Offer) -> some View {
        let isMine = offer.tier == chest.tier
        let isChosen = offer.tier == choice?.tier
        return Button {
            HapticManager.selection()
            chosen = offer.tier
        } label: {
            HStack(spacing: LayoutConstants.spaceMS) {
                Image(decorative: offer.picture)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 68, height: 60)
                    .saturation(offer.cost == nil && !isMine ? 0.3 : 1)
                VStack(alignment: .leading, spacing: 0) {
                    Text(offer.name)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Text("\(offer.slots) places")
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                Spacer(minLength: LayoutConstants.spaceXS)
                if let cost = offer.cost {
                    CurrencyDisplay(gold: cost, size: .compact, currencyType: .gold, animated: false,
                                    textColorOverride: gold >= cost ? nil : DarkFantasyTheme.itemSlotPriceShort)
                } else if isMine {
                    Text("Yours")
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSuccess)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
            .padding(.vertical, LayoutConstants.spaceXS)
            .forgedWell(tint: isChosen ? DarkFantasyTheme.gold : nil)
            .overlay {
                if isChosen {
                    GeometryReader { geo in
                        ItemSlotCorners(side: geo.size.width, height: geo.size.height)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.scalePress)
        .disabled(offer.cost == nil || isBuying)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(offer.name), \(offer.slots) places, \(offer.cost.map { "\($0) gold" } ?? (isMine ? "yours" : "smaller than yours"))")
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }

    private func buy() {
        guard let choice, canPay, !isBuying else { return }
        isBuying = true
        Task {
            defer { isBuying = false }
            guard await StashService(appState: appState).buy(tier: choice.tier) else { return }
            SFXManager.shared.play(.chestOpen)
            HapticManager.success()
            appState.showToast("\(choice.name) is yours", type: .reward)
            onClose()
            onBought()
        }
    }
}
