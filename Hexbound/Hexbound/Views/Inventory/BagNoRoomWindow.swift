import SwiftUI

/// "No Room": a thing the hero won found no cells in his bag (the bag as a
/// grid, `BagGridView`). It is his and lies at his feet until he says what to
/// do with it. What would let it in is the server's word (`BagGrid.Loose`):
///
/// - the free cells only lie apart → Repack and Take, free;
/// - else Buy a Row for gold, and Sell Junk when that alone frees enough;
/// - always: To the Chest, or Leave It for the shard a full bag would have
///   made of it (asked twice: the thing is gone for good).
///
/// The cross puts the question off: the thing waits in the strip over the bag.
/// A true modal, like an item's card: nothing under it can be pressed.
struct BagNoRoomWindow: View {
    @Bindable var vm: InventoryViewModel
    let item: Item

    @Environment(AppState.self) private var appState
    /// "Leave It" was pressed once: the next press gives the thing up.
    @State private var asksToLeave = false

    private var ways: BagGrid.Loose? { vm.noRoomWays(for: item) }
    private var gold: Int { appState.currentCharacter?.gold ?? 0 }
    private var repacks: Bool { ways?.repack == true }

    private var line: String {
        if repacks {
            return "There is room for it. Your things only lie apart."
        }
        return "It lies at your feet until you make room. Nothing new is bought or claimed while it does."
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
                    Text("No Room")
                        .font(DarkFantasyTheme.title)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(line)
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, LayoutConstants.spaceLG)

                thing

                options
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceLG)
            .frame(maxWidth: LayoutConstants.itemCardMaxWidth)
            .forgedPanel()
            .overlay(alignment: .topTrailing) {
                ItemCardClose(action: { vm.closeNoRoom() })
                    .offset(x: LayoutConstants.spaceSM, y: -LayoutConstants.spaceSM)
                    .disabled(vm.isBagBusy)
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
        }
        .accessibilityAddTraits(.isModal)
        .onChange(of: item.id) { _, _ in asksToLeave = false }
    }

    /// The thing itself: its slot, its name in its rarity's colour, how many cells it wants.
    private var thing: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            ItemCardView(item: item, context: .preview, onTap: {})
                .frame(width: 72, height: 72)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(item.displayName)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.rarityColor(for: item.rarity))
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.leading)
                if let spot = item.bagSpot {
                    Text("Takes \(spot.w) by \(spot.h) cells")
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(LayoutConstants.spaceMS)
        .forgedWell(tint: DarkFantasyTheme.rarityColor(for: item.rarity))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var options: some View {
        if repacks {
            Button {
                Task { await vm.repackForNoRoom() }
            } label: {
                if vm.isBagBusy {
                    ForgedCogLoader().tint(DarkFantasyTheme.textOnGold)
                } else {
                    Text.plate("Repack and Take")
                }
            }
            .buttonStyle(.primary)
            .disabled(vm.isBagBusy)
        } else {
            if let price = vm.bag?.nextRowPrice {
                Button {
                    Task { await vm.buyBagRow() }
                } label: {
                    if vm.isBagBusy {
                        ForgedCogLoader().tint(DarkFantasyTheme.textOnGold)
                    } else {
                        PlatePrice(word: "Buy a Row", amount: price)
                    }
                }
                .buttonStyle(.primary)
                .disabled(vm.isBagBusy || gold < price)
                if gold < price {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Text("You are short")
                            .font(DarkFantasyTheme.itemCardLabel)
                            .foregroundStyle(DarkFantasyTheme.textDanger)
                        CurrencyDisplay(gold: price - gold, size: .compact, currencyType: .gold,
                                        animated: false, textColorOverride: DarkFantasyTheme.textDanger)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("You are \(price - gold) gold short of a new row")
                }
            }
            if let junk = ways?.junk {
                Button {
                    Task { await vm.sellBagJunk() }
                } label: {
                    PlatePrice(word: junk.count == 1 ? "Sell 1 Common" : "Sell \(junk.count) Commons", amount: junk.gold)
                }
                .buttonStyle(.secondary)
                .disabled(vm.isBagBusy)
                .accessibilityLabel("Sell \(junk.count) plain common things from the bag for \(junk.gold) gold")
            }
        }

        Button {
            let sent = item
            vm.closeNoRoom()
            Task { await vm.sendToChest(sent) }
        } label: {
            Text.plate("To the Chest")
        }
        .buttonStyle(.secondary)
        .disabled(vm.isBagBusy)

        Button {
            if asksToLeave {
                Task { await vm.leaveNoRoomItem(item) }
            } else {
                HapticManager.warning()
                asksToLeave = true
            }
        } label: {
            Text.plate(asksToLeave ? "Gone for Good. Leave It?" : "Leave It for a Shard")
        }
        .buttonStyle(.ghost)
        .disabled(vm.isBagBusy)
        .accessibilityHint("The thing is lost. You keep one shard.")
    }
}
