import SwiftUI

extension ItemDetailSheet {
    // MARK: - Action Buttons — Orchestrator
    //
    // One gold button, the next thing to do; up to three quieter ones under it.
    //   • sell confirm       → Keep it / Sell (rare and up ask first)
    //   • viewMode           → Close only
    //   • shared chest       → Take to bag
    //   • shopMode           → Buy (+ qty stepper for stackable consumables)
    //   • blacksmith         → Upgrade / Back, then the verdict: Done / Try again
    //   • consumable         → Use (+ Sell)
    //   • isEquipped         → Repair when worn, else Upgrade (+ Unequip / Repair)
    //   • unequipped         → Equip (+ Upgrade / Stash / Sell); when the hero
    //                          can't wear it: Repair, the shared chest, or a locked button

    @ViewBuilder
    var actionButtons: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if showSellConfirm {
                sellConfirmPanel
            } else if viewMode {
                Button("CLOSE") { onClose() }
                    .buttonStyle(.secondary)
            } else if let onWithdraw {
                stashActionRow(onWithdraw)
            } else if let shop = shopMode {
                shopBuySection(shop)
            } else if isUpgrading {
                strikingButton
            } else if let outcome = upgradeOutcome {
                outcomeActionRow(outcome)
            } else if showUpgradeConfirm {
                upgradeConfirmRow
            } else if item.itemType == .consumable {
                consumableActionRow
            } else if isEquipped {
                equippedActionRow
            } else {
                unequippedActionRow
            }
        }
    }

    // MARK: - Shared chest

    func stashActionRow(_ onWithdraw: @escaping () -> Void) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                HapticManager.medium()
                onWithdraw()
            } label: {
                Text("TAKE TO BAG")
            }
            .buttonStyle(.primary)

            Text("The chest is shared by all your heroes.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Row: Consumable (Use + Sell)

    @ViewBuilder
    var consumableActionRow: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                HapticManager.medium()
                onUse()
            } label: {
                Text(isStaminaPotion ? "DRINK" : "USE")
            }
            .buttonStyle(.primary)

            if (item.sellPrice ?? 0) > 0 {
                HStack(spacing: LayoutConstants.spaceSM) {
                    sellButton
                }
            }
        }
    }

    // MARK: - Row: Equipped (Repair when worn, else Upgrade; Unequip)

    @ViewBuilder
    var equippedActionRow: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if (isBroken || isWorn) && repairCost > 0 {
                repairPrimaryButton
                HStack(spacing: LayoutConstants.spaceSM) {
                    unequipButton
                    if canUpgrade { upgradeSecondaryButton }
                }
            } else if canUpgrade {
                Button {
                    HapticManager.medium()
                    showUpgradeConfirm = true
                } label: {
                    Text("UPGRADE TO +\(currentUpgradeLevel + 1)")
                }
                .buttonStyle(.primary)
                HStack(spacing: LayoutConstants.spaceSM) {
                    unequipButton
                    if isDamaged && repairCost > 0 { repairSecondaryButton }
                }
            } else {
                Button {
                    HapticManager.light()
                    SFXManager.shared.play(.uiUnequip)
                    onUnequip()
                } label: {
                    Text("UNEQUIP")
                }
                .buttonStyle(.primary)
                if isDamaged && repairCost > 0 {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        repairSecondaryButton
                    }
                }
            }
        }
    }

    // MARK: - Row: Unequipped Equippable

    @ViewBuilder
    var unequippedActionRow: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if !levelMet {
                // BUG-63: the reason is on the card; the button says when.
                Button {} label: {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Image("icon-padlock")
                            .resizable()
                            .scaledToFit()
                            .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                        Text("LOCKED · LEVEL \(item.itemLevel)")
                    }
                }
                .buttonStyle(.primary)
                .disabled(true)
                .opacity(0.5)
                .accessibilityLabel("Locked until level \(item.itemLevel)")
                secondaryRow(includeUpgrade: false)
            } else if !classMet {
                if let onDeposit {
                    Button {
                        HapticManager.light()
                        onDeposit()
                    } label: {
                        Text("SEND TO SHARED CHEST")
                    }
                    .buttonStyle(.primary)
                    if (item.sellPrice ?? 0) > 0 {
                        HStack(spacing: LayoutConstants.spaceSM) { sellButton }
                    }
                } else {
                    Button {} label: {
                        Text("\(classRestrictionName.uppercased()) ONLY")
                    }
                    .buttonStyle(.primary)
                    .disabled(true)
                    .opacity(0.5)
                    secondaryRow(includeUpgrade: false)
                }
            } else if isBroken && repairCost > 0 {
                repairPrimaryButton
                secondaryRow(includeUpgrade: false)
            } else {
                Button {
                    HapticManager.medium()
                    SFXManager.shared.play(equipSFX)
                    onEquip()
                } label: {
                    Text("EQUIP")
                }
                .buttonStyle(.primary)
                .disabled(!canEquipNow)
                .opacity(canEquipNow ? 1 : 0.5)
                secondaryRow(includeUpgrade: canUpgrade)
            }
        }
    }

    /// Upgrade / Stash / Sell, each only when it applies.
    @ViewBuilder
    func secondaryRow(includeUpgrade: Bool) -> some View {
        let hasStash = onDeposit != nil && item.isEquipped != true
        let hasSell = (item.sellPrice ?? 0) > 0
        if includeUpgrade || hasStash || hasSell {
            HStack(spacing: LayoutConstants.spaceSM) {
                if includeUpgrade { upgradeSecondaryButton }
                if hasStash, let onDeposit {
                    Button {
                        HapticManager.light()
                        onDeposit()
                    } label: {
                        Text("STASH")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.secondary)
                }
                if hasSell { sellButton }
            }
        }
    }

    // MARK: - Buttons used by several rows

    var unequipButton: some View {
        Button {
            HapticManager.light()
            SFXManager.shared.play(.uiUnequip)
            onUnequip()
        } label: {
            Text("UNEQUIP")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.secondary)
    }

    var upgradeSecondaryButton: some View {
        Button {
            HapticManager.medium()
            showUpgradeConfirm = true
        } label: {
            Text("UPGRADE")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.secondary)
    }

    var repairPrimaryButton: some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            onRepair()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("REPAIR ·")
                CurrencyDisplay(gold: repairCost, size: .compact, currencyType: .gold, animated: false,
                                textColorOverride: DarkFantasyTheme.textOnGold)
            }
        }
        .buttonStyle(.primary)
        .accessibilityLabel("Repair for \(repairCost) gold")
    }

    var repairSecondaryButton: some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            onRepair()
        } label: {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text("REPAIR")
                CurrencyDisplay(gold: repairCost, size: .mini, currencyType: .gold, animated: false)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.secondary)
        .accessibilityLabel("Repair for \(repairCost) gold")
    }

    var sellButton: some View {
        let price = item.sellPrice ?? 0
        return Button {
            HapticManager.light()
            if item.rarity.tier >= 2 {
                showSellConfirm = true
            } else {
                SFXManager.shared.play(.uiSell)
                onSell()
            }
        } label: {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text("SELL")
                CurrencyDisplay(gold: price, size: .mini, currencyType: .gold, animated: false)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.secondary)
        .accessibilityLabel("Sell for \(price) gold")
    }

    // MARK: - Sell confirm (rare and up)

    var sellConfirmPanel: some View {
        let price = item.sellPrice ?? 0
        return VStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("SELL \(item.displayName.uppercased())?")
                    .font(DarkFantasyTheme.itemCardLabel)
                    .tracking(1.2)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(2)
                Spacer(minLength: LayoutConstants.spaceXS)
                CurrencyDisplay(gold: price, size: .compact, currencyType: .gold, animated: false)
            }
            Text("This \(item.rarity.displayName.lowercased()) item will be lost permanently.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textDanger)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: LayoutConstants.spaceSM) {
                Button {
                    showSellConfirm = false
                } label: {
                    Text("KEEP IT")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.secondary)

                Button {
                    SFXManager.shared.play(.uiSell)
                    showSellConfirm = false
                    onSell()
                } label: {
                    Text("SELL")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.danger)
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Blacksmith

    var upgradeConfirmRow: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                HapticManager.medium()
                onUpgrade(useProtection)
            } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text("UPGRADE ·")
                    CurrencyDisplay(gold: upgradeCost, size: .compact, currencyType: .gold, animated: false,
                                    textColorOverride: DarkFantasyTheme.textOnGold)
                }
            }
            .buttonStyle(.primary)
            .accessibilityLabel("Upgrade for \(upgradeCost) gold")

            Button {
                showUpgradeConfirm = false
                useProtection = false
            } label: {
                Text("BACK")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
        }
    }

    var strikingButton: some View {
        Button {} label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                ForgedCogLoader()
                    .tint(DarkFantasyTheme.textOnGold)
                Text("STRIKING…")
            }
        }
        .buttonStyle(.primary)
        .disabled(true)
    }

    @ViewBuilder
    func outcomeActionRow(_ outcome: ItemUpgradeOutcome) -> some View {
        let again = outcome.level < 10 && !isBroken
        let nextChance = outcome.level < upgradeChances.count ? upgradeChances[outcome.level] : 0
        VStack(spacing: LayoutConstants.spaceSM) {
            if case .success = outcome {
                Button {
                    finishUpgradeOutcome(again: false)
                } label: {
                    Text("DONE")
                }
                .buttonStyle(.primary)
                if again {
                    Button {
                        finishUpgradeOutcome(again: true)
                    } label: {
                        Text("UPGRADE TO +\(outcome.level + 1) · \(nextChance)%")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.secondary)
                }
            } else {
                if again {
                    Button {
                        finishUpgradeOutcome(again: true)
                    } label: {
                        Text("TRY AGAIN · \(nextChance)%")
                    }
                    .buttonStyle(.primary)
                }
                Button {
                    finishUpgradeOutcome(again: false)
                } label: {
                    Text("DONE")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.secondary)
            }
        }
    }

    /// Clears the verdict; "again" reopens the blacksmith at the new level.
    func finishUpgradeOutcome(again: Bool) {
        useProtection = false
        showUpgradeConfirm = again
        onUpgradeOutcomeSeen?()
    }

    // MARK: - Shop Buy Section
    //
    // Mockup-compliant: single column stack:
    //   [Qty stepper]   (only for stackable consumables)
    //   [TOTAL row]
    //   [Balance after] (when stepper shown)
    //   [Warnings]
    //   [BUY button]

    /// Bug #20: hard cap per-purchase quantity.
    private static let maxPurchaseQuantity: Int = 99

    /// Bug #20: compute the maximum quantity the player can afford.
    func maxAffordableQuantity(_ shop: ShopContext) -> Int {
        guard shop.isConsumable, !shop.isGemPurchase, shop.price > 0 else { return 1 }
        let affordable = shop.playerGold / shop.price
        return max(1, min(affordable, Self.maxPurchaseQuantity))
    }

    @ViewBuilder
    func shopBuySection(_ shop: ShopContext) -> some View {
        let showStepper = shop.isConsumable && !shop.isGemPurchase && shop.meetsLevel
        let maxQty = maxAffordableQuantity(shop)
        let effectiveQty = showStepper ? min(purchaseQuantity, max(1, maxQty)) : 1
        let totalPrice = shop.price * effectiveQty
        let balanceAfter = max(0, shop.playerGold - totalPrice)

        VStack(spacing: LayoutConstants.spaceSM) {
            if showStepper {
                quantityBlock(shop: shop, maxQty: maxQty)
            }

            totalRow(totalPrice: totalPrice, isGemPurchase: shop.isGemPurchase)

            if showStepper {
                balanceAfterRow(balanceAfter: balanceAfter)
            }

            if !shop.meetsLevel {
                shopWarning("Requires Level \(shop.requiredLevel) (You: Level \(playerLevel))")
            }
            if !shop.canAfford {
                shopWarning(shop.isGemPurchase ? "Not enough gems" : "Not enough gold")
            }

            if let buyAndEquip = shop.onBuyAndEquip {
                // Gear: one tap buys and wears it — the purchase used to end
                // in the bag, three screens away from the EQUIP button.
                Button {
                    buyAndEquip()
                } label: {
                    if shop.isBuying {
                        ForgedCogLoader()
                            .tint(DarkFantasyTheme.textOnGold)
                    } else {
                        Text("BUY & EQUIP")
                    }
                }
                .buttonStyle(.primary)
                .disabled(!shop.canAfford || !shop.meetsLevel || shop.isBuying)
                .opacity(shop.canAfford && shop.meetsLevel ? 1.0 : 0.5)
                .guideAnchor(GuideAnchorID.shopBuy)

                Button("BUY ONLY") {
                    shop.onBuy(effectiveQty)
                }
                .buttonStyle(.secondary)
                .disabled(!shop.canAfford || !shop.meetsLevel || shop.isBuying)
                .opacity(shop.canAfford && shop.meetsLevel ? 1.0 : 0.5)
            } else {
                Button {
                    shop.onBuy(effectiveQty)
                } label: {
                    if shop.isBuying {
                        ForgedCogLoader()
                            .tint(DarkFantasyTheme.textOnGold)
                    } else {
                        Text("BUY")
                    }
                }
                .buttonStyle(.primary)
                .disabled(!shop.canAfford || !shop.meetsLevel || shop.isBuying)
                .opacity(shop.canAfford && shop.meetsLevel ? 1.0 : 0.5)
            }
        }
        .onAppear { purchaseQuantity = 1 }
    }

    @ViewBuilder
    func shopWarning(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.danger)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    @ViewBuilder
    func totalRow(totalPrice: Int, isGemPurchase: Bool) -> some View {
        HStack {
            Text("TOTAL")
                .font(DarkFantasyTheme.itemCardLabel)
                .tracking(1.2)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            Spacer()
            CurrencyDisplay(
                gold: isGemPurchase ? 0 : totalPrice,
                gems: isGemPurchase ? totalPrice : nil,
                size: .compact,
                currencyType: isGemPurchase ? .gems : .gold,
                animated: false
            )
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
    }

    @ViewBuilder
    func balanceAfterRow(balanceAfter: Int) -> some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Spacer()
            Text("Balance after:")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            CurrencyDisplay(
                gold: balanceAfter,
                size: .mini,
                currencyType: .gold,
                animated: false
            )
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
    }

    @ViewBuilder
    func quantityBlock(shop: ShopContext, maxQty: Int) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack {
                Text("QUANTITY")
                    .font(DarkFantasyTheme.itemCardLabel)
                    .tracking(1.2)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                Spacer()
                HStack(spacing: LayoutConstants.space2XS) {
                    Text("max")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                    Text("\(maxQty)")
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceXS)

            HStack(spacing: 0) {
                Button {
                    if purchaseQuantity > 1 {
                        HapticManager.light()
                        purchaseQuantity -= 1
                    }
                } label: {
                    Image(systemName: "minus")
                        .font(DarkFantasyTheme.buttonLabel)
                        .foregroundStyle(purchaseQuantity > 1
                            ? DarkFantasyTheme.textPrimary
                            : DarkFantasyTheme.textDisabled)
                        .frame(width: LayoutConstants.buttonHeightMD,
                               height: LayoutConstants.buttonHeightMD)
                }
                .buttonStyle(.scalePress)
                .disabled(purchaseQuantity <= 1)
                .accessibilityLabel("Decrease quantity")

                Text("×\(min(purchaseQuantity, max(1, maxQty)))")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Quantity: \(min(purchaseQuantity, maxQty)), maximum \(maxQty)")

                Button {
                    if purchaseQuantity < maxQty {
                        HapticManager.light()
                        purchaseQuantity += 1
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(DarkFantasyTheme.buttonLabel)
                        .foregroundStyle(purchaseQuantity < maxQty
                            ? DarkFantasyTheme.textPrimary
                            : DarkFantasyTheme.textDisabled)
                        .frame(width: LayoutConstants.buttonHeightMD,
                               height: LayoutConstants.buttonHeightMD)
                }
                .buttonStyle(.scalePress)
                .disabled(purchaseQuantity >= maxQty)
                .accessibilityLabel("Increase quantity")
            }
            .background(
                RadialGlowBackground(
                    baseColor: DarkFantasyTheme.bgSecondary,
                    glowColor: DarkFantasyTheme.bgTertiary,
                    glowIntensity: 0.3,
                    cornerRadius: LayoutConstants.panelRadius
                )
            )
            .surfaceLighting(
                cornerRadius: LayoutConstants.panelRadius,
                topHighlight: 0.06,
                bottomShadow: 0.10
            )
            .innerBorder(
                cornerRadius: LayoutConstants.panelRadius - 2,
                inset: 2,
                color: DarkFantasyTheme.borderMedium.opacity(0.15)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.panelRadius)
                    .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
            )
            .cornerBrackets(color: DarkFantasyTheme.gold.opacity(0.4), length: 10, thickness: 1)
            .compositingGroup()
            .shadow(color: DarkFantasyTheme.gold.opacity(DarkFantasyTheme.opacitySoft), radius: 6)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.3), radius: 4, y: 2)

            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(quantityPresets(maxQty: maxQty), id: \.self) { preset in
                    quantityPresetChip(preset, maxQty: maxQty)
                }
            }
        }
    }

    func quantityPresets(maxQty: Int) -> [Int] {
        let base = [1, 3, 5]
        var presets = base.filter { $0 <= maxQty }
        if maxQty > (base.last ?? 0) && !presets.contains(maxQty) {
            presets.append(maxQty)
        }
        return Array(Set(presets)).sorted()
    }

    @ViewBuilder
    func quantityPresetChip(_ value: Int, maxQty: Int) -> some View {
        let isSelected = purchaseQuantity == value
        let isMax = value == maxQty && value > 5
        let label = isMax ? "MAX" : "×\(value)"
        let chipColor: Color = isSelected ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary

        Button {
            HapticManager.light()
            purchaseQuantity = min(value, maxQty)
        } label: {
            Text(label)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.compactOutline(color: chipColor, fillOpacity: isSelected ? 0.18 : 0.04))
        .accessibilityLabel("Set quantity to \(value)")
    }
}
