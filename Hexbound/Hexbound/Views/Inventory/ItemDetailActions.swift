import SwiftUI

extension ItemDetailSheet {
    // MARK: - Action Buttons — Orchestrator
    //
    // One gold button, the next thing to do; under it up to three small plates with a
    // picture (`ItemPlateButton`).
    //   • sell confirm       → Sell / Keep It (rare and up ask first)
    //   • viewMode           → Close only
    //   • shared chest       → Take to bag
    //   • shopMode           → Buy (+ qty stepper for stackable consumables)
    //   • blacksmith         → Upgrade / Back, then the verdict: Done / Try again
    //   • consumable         → Use (+ Sell)
    //   • isEquipped         → Repair when worn, else Upgrade (+ Unequip / Repair)
    //   • unequipped         → Equip (+ Upgrade / To Chest / Sell); when the hero
    //                          can't wear it: Repair, the shared chest, or a locked button

    @ViewBuilder
    var actionButtons: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if showSellConfirm {
                sellConfirmPanel
            } else if viewMode || dropMode != nil {
                Button(tr("Close", "Закрыть")) { onClose() }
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
        Button {
            HapticManager.medium()
            onWithdraw()
        } label: {
            Text(tr("Take to Bag", "В сумку"))
        }
        .buttonStyle(.primary)
    }

    // MARK: - Row: Consumable (Use + Sell)

    @ViewBuilder
    var consumableActionRow: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                HapticManager.medium()
                onUse()
            } label: {
                Text(isStaminaPotion ? tr("Drink", "Выпить") : tr("Use", "Использовать"))
            }
            .buttonStyle(.primary)

            if (item.sellPrice ?? 0) > 0 { sellButton }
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
                    Text.plate(tr("Upgrade to +\(currentUpgradeLevel + 1)", "Улучшить до +\(currentUpgradeLevel + 1)"))
                }
                .buttonStyle(.primary)
                .guideAnchor(isAnvilLesson ? GuideAnchorID.itemUpgrade : nil)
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
                    Text(tr("Take Off", "Снять"))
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
                    Text.plate(tr("Opens at Level \(item.itemLevel)", "Откроется на уровне \(item.itemLevel)"))
                }
                .buttonStyle(.primary)
                .disabled(true)
                .accessibilityLabel("Locked until level \(item.itemLevel)")
                secondaryRow(includeUpgrade: false)
            } else if !classMet {
                if let onDeposit {
                    Button {
                        HapticManager.light()
                        onDeposit()
                    } label: {
                        Text(tr("Send to Chest", "Убрать в сундук"))
                    }
                    .buttonStyle(.primary)
                    if (item.sellPrice ?? 0) > 0 {
                        sellButton
                    }
                } else {
                    Button {} label: {
                        Text(tr("\(classRestrictionName) Only", "Только \(classRestrictionName)"))
                    }
                    .buttonStyle(.primary)
                    .disabled(true)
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
                    Text(brokenSet == nil ? tr("Equip", "Надеть") : tr("Equip Anyway", "Всё равно надеть"))
                }
                .buttonStyle(.primary)
                .disabled(!canEquipNow)
                if let move = upgradeMove { moveUpgradeButton(move.level, cost: move.cost) }
                secondaryRow(includeUpgrade: canUpgrade)
            }
        }
    }

    /// Upgrade / To Chest / Sell, each only when it applies.
    @ViewBuilder
    func secondaryRow(includeUpgrade: Bool) -> some View {
        let hasStash = onDeposit != nil && item.isEquipped != true
        let hasSell = (item.sellPrice ?? 0) > 0
        if includeUpgrade || hasStash || hasSell {
            HStack(spacing: LayoutConstants.spaceSM) {
                if includeUpgrade { upgradeSecondaryButton }
                if hasStash, let onDeposit {
                    ItemPlateButton(title: tr("To Chest", "В сундук"), picture: ChestStore.shared.picture, short: isShort) {
                        HapticManager.light()
                        onDeposit()
                    }
                }
                if hasSell { sellButton }
            }
        }
    }

    // MARK: - Buttons used by several rows

    var unequipButton: some View {
        ItemPlateButton(title: tr("Take Off", "Снять"), picture: "icon-backpack", short: isShort) {
            HapticManager.light()
            SFXManager.shared.play(.uiUnequip)
            onUnequip()
        }
    }

    var upgradeSecondaryButton: some View {
        ItemPlateButton(title: tr("Upgrade", "Улучшить"), picture: "fx-forge-hammer", short: isShort) {
            HapticManager.medium()
            showUpgradeConfirm = true
        }
        .guideAnchor(isAnvilLesson ? GuideAnchorID.itemUpgrade : nil)
    }

    var repairPrimaryButton: some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            onRepair()
        } label: {
            PlatePrice(word: tr("Repair", "Починить"), amount: repairCost)
        }
        .buttonStyle(.primary)
        .accessibilityLabel("Repair for \(repairCost) gold")
    }

    var repairSecondaryButton: some View {
        ItemPlateButton(title: tr("Repair \(repairCost.formatted())", "Починить \(repairCost.formatted())"), picture: "icon-gold", short: isShort,
                        accessibility: "Repair for \(repairCost) gold") {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            onRepair()
        }
    }

    var sellButton: some View {
        let price = item.sellPrice ?? 0
        return ItemPlateButton(title: tr("Sell \(price.formatted())", "Продать \(price.formatted())"), picture: "icon-gold", short: isShort,
                               accessibility: "Sell for \(price) gold") {
            HapticManager.light()
            if item.rarity.tier >= 2 {
                showSellConfirm = true
            } else {
                SFXManager.shared.play(.uiSell)
                onSell()
            }
        }
    }

    // MARK: - Sell confirm (rare and up): the card asks, the buttons answer

    var sellConfirmPanel: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                SFXManager.shared.play(.uiSell)
                showSellConfirm = false
                onSell()
            } label: {
                Text(tr("Sell", "Продать"))
            }
            .buttonStyle(.danger)
            Button {
                showSellConfirm = false
            } label: {
                Text(tr("Keep It", "Оставить"))
            }
            .buttonStyle(.secondary)
        }
    }

    // MARK: - Blacksmith

    var upgradeConfirmRow: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                HapticManager.medium()
                onUpgrade(useProtection)
            } label: {
                PlatePrice(word: tr("Upgrade", "Улучшить"), amount: upgradeCost)
            }
            .buttonStyle(.primary)
            .accessibilityLabel("Upgrade for \(upgradeCost) gold")
            .guideAnchor(isAnvilLesson ? GuideAnchorID.itemUpgradePay : nil)

            Button {
                showUpgradeConfirm = false
                useProtection = false
            } label: {
                Text(tr("Back", "Назад"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
        }
    }

    /// The worn piece's +N, moved here for gold: an upgrade outlives the piece.
    func moveUpgradeButton(_ level: Int, cost: Int) -> some View {
        Button {
            HapticManager.medium()
            onMoveUpgrade?()
        } label: {
            PlatePrice(word: tr("Move +\(level) here", "Перенести +\(level) сюда"), amount: cost)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.secondary)
        .disabled((appState.currentCharacter?.gold ?? 0) < cost)
        .accessibilityLabel("Move the plus \(level) upgrade of the worn piece here for \(cost) gold")
    }

    var strikingButton: some View {
        Button {} label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                ForgedCogLoader()
                    .tint(DarkFantasyTheme.textOnGold)
                Text(tr("Striking…", "Куём…"))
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
                    Text(tr("Done", "Готово"))
                }
                .buttonStyle(.primary)
                if again {
                    Button {
                        finishUpgradeOutcome(again: true)
                    } label: {
                        Text.plate(tr("Upgrade to +\(outcome.level + 1) · \(nextChance)%", "Улучшить до +\(outcome.level + 1) · \(nextChance)%"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.secondary)
                }
            } else {
                if again {
                    Button {
                        finishUpgradeOutcome(again: true)
                    } label: {
                        Text.plate(tr("Try Again · \(nextChance)%", "Ещё раз · \(nextChance)%"))
                    }
                    .buttonStyle(.primary)
                }
                Button {
                    finishUpgradeOutcome(again: false)
                } label: {
                    Text(tr("Done", "Готово"))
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

    // MARK: - Shop
    //
    // The price stands on the button; what is left after it, on the card.

    /// Bug #20: hard cap per-purchase quantity.
    private static let maxPurchaseQuantity: Int = 99

    /// Bug #20: compute the maximum quantity the player can afford.
    func maxAffordableQuantity(_ shop: ShopContext) -> Int {
        guard shop.isConsumable, !shop.isGemPurchase, shop.price > 0 else { return 1 }
        let after = (shop.playerGold - shop.price) / max(1, shop.nextPrice ?? shop.price)
        return max(1, min(1 + after, Self.maxPurchaseQuantity))
    }

    @ViewBuilder
    func shopBuySection(_ shop: ShopContext) -> some View {
        let takesMany = shop.isConsumable && !shop.isGemPurchase && shop.meetsLevel
        let most = maxAffordableQuantity(shop)
        let quantity = takesMany ? min(purchaseQuantity, most) : 1
        let isOff = !shop.canAfford || !shop.meetsLevel || shop.isBuying

        VStack(spacing: LayoutConstants.spaceSM) {
            Button {
                if let buyAndEquip = shop.onBuyAndEquip {
                    // Gear: one tap buys and wears it — the purchase used to end
                    // in the bag, three screens away from the EQUIP button.
                    buyAndEquip()
                } else {
                    shop.onBuy(quantity)
                }
            } label: {
                if shop.isBuying {
                    ForgedCogLoader()
                        .tint(DarkFantasyTheme.textOnGold)
                } else if !shop.meetsLevel {
                    Text.plate(tr("Opens at Level \(shop.requiredLevel)", "Откроется на уровне \(shop.requiredLevel)"))
                } else {
                    PlatePrice(word: shop.onBuyAndEquip != nil ? tr("Buy & Equip", "Купить и надеть") : quantity > 1 ? tr("Buy \(quantity)", "Купить \(quantity)") : tr("Buy", "Купить"),
                               amount: shop.total(quantity), isGem: shop.isGemPurchase)
                }
            }
            .buttonStyle(.primary)
            .disabled(isOff)
            .guideAnchor(GuideAnchorID.shopBuy)

            if shop.onBuyAndEquip != nil, shop.meetsLevel {
                Button(tr("Buy Only", "Только купить")) { shop.onBuy(1) }
                    .buttonStyle(.secondary)
                    .disabled(isOff)
            } else if takesMany, shop.canAfford {
                HStack(spacing: LayoutConstants.spaceSM) {
                    ItemStepButton(sign: .minus, isOn: quantity > 1) { purchaseQuantity = quantity - 1 }
                    if most > 1 {
                        ItemPlateButton(title: tr("All \(most)", "Все \(most)"), picture: "icon-backpack", short: isShort,
                                        accessibility: "Take as many as you can pay for, \(most)") {
                            HapticManager.light()
                            purchaseQuantity = most
                        }
                    }
                    ItemStepButton(sign: .plus, isOn: quantity < most) { purchaseQuantity = quantity + 1 }
                }
            }
        }
        .onAppear { purchaseQuantity = 1 }
    }
}
