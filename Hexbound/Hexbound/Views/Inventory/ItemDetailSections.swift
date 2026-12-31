import SwiftUI

/// One stat on the card: its value on this item and the change against the
/// piece worn now (or against the level before an upgrade).
struct ItemStatEntry: Identifiable {
    let key: String
    let value: Int?
    let delta: Int
    var id: String { key }
}

extension ItemDetailSheet {
    // MARK: - Stage (drawn over the art)

    /// One mark on the left (what the thing is to the hero), the tale's book on the
    /// right: the same size at the same height (Art, 2026-12-27).
    @ViewBuilder
    var cardStage: some View {
        ZStack(alignment: .top) {
            stageCenterpiece

            HStack(alignment: .top, spacing: 0) {
                if let mark = stageMark { mark }
                Spacer(minLength: 0)
                if canReadTale {
                    Button {
                        showTale = true
                    } label: {
                        ItemCardMark(sign: .picture("lore-book"), word: tr("Its Tale", "Её история"))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.scalePress)
                    .accessibilityLabel("Read the tale of \(item.itemName)")
                }
            }
            .padding(.horizontal, LayoutConstants.itemCardMarkInset)
            .padding(.top, LayoutConstants.itemCardMarkTop)
        }
    }

    /// The anvil shows the level on the art itself.
    private var isAtAnvil: Bool { isUpgrading || upgradeOutcome != nil || showUpgradeConfirm }

    var stageMark: ItemCardMark? {
        func picture(_ name: String, _ word: String) -> ItemCardMark { ItemCardMark(sign: .picture(name), word: word) }
        func level(_ word: String) -> ItemCardMark? {
            guard currentUpgradeLevel > 0 else { return nil }
            return ItemCardMark(sign: .tab("+\(currentUpgradeLevel)", hot: currentUpgradeLevel >= 6), word: word)
        }
        if isAtAnvil { return nil }
        if dropMode?.headline != nil { return nil }
        if let fit = dropMode?.fit {
            switch fit {
            case .foreign: return picture("slot-mark-locked", tr("Not yours", "Не твоё"))
            case .later: return picture("slot-mark-locked", tr("Too early", "Рано"))
            case .upgrade: return picture("slot-mark-better", tr("Better", "Лучше"))
            case .weaker: return picture("slot-mark-worse", tr("Worse", "Хуже"))
            }
        }
        if item.itemType == .consumable {
            if let shop = shopMode, shop.isConsumable, purchaseQuantity > 1 {
                return ItemCardMark(sign: .tab("×\(purchaseQuantity)", hot: false), word: tr("You take", "Берёшь"))
            }
            // In the bag the stock stands on its own plate.
            guard !showsStock, let quantity = item.quantity, quantity > 1 else { return nil }
            return ItemCardMark(sign: .tab("×\(quantity)", hot: false), word: tr("In the bag", "В сумке"))
        }
        if isBroken { return picture("slot-mark-broken", tr("Broken", "Сломано")) }
        if onWithdraw != nil { return picture(ChestStore.shared.picture, tr("In chest", "В сундуке")) }
        if viewMode { return level(tr("Worn", "Надето")) }
        if isEquipped { return level(tr("Equipped", "Надето")) ?? ItemCardMark(sign: .worn, word: tr("Equipped", "Надето")) }
        if isTooEarly { return picture("slot-mark-locked", tr("Too early", "Рано")) }
        if shouldCheckEquipEligibility && !classMet { return picture("slot-mark-locked", tr("Not yours", "Не твоё")) }
        if brokenSet != nil { return picture("slot-mark-worse", tr("Breaks set", "Ломает сет")) }
        guard showsCompare, let verdict = compareVerdict else { return nil }
        switch verdict {
        case .better: return picture("slot-mark-better", tr("Better", "Лучше"))
        case .worse: return picture("slot-mark-worse", tr("Worse", "Хуже"))
        case .sidegrade: return picture("slot-mark-even", tr("Even", "Вровень"))
        }
    }

    @ViewBuilder
    var stageCenterpiece: some View {
        if isUpgrading {
            levelPillLayer(from: currentUpgradeLevel, to: currentUpgradeLevel + 1)
        } else if let outcome = upgradeOutcome {
            // The item's own +N tab drops under the art (Art, 2026-12-23:
            // the UPGRADED stamp covered the item and read as a template).
            // A level lost still cracks the art.
            ZStack {
                if case .dropped = outcome {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: LayoutConstants.itemCardArtTop)
                        ItemModalCrack()
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ItemForgeMark(outcome: outcome)
                }
            }
        } else if showUpgradeConfirm {
            levelPillLayer(from: currentUpgradeLevel, to: currentUpgradeLevel + 1)
        } else if isBroken {
            // The mark on the left says the word; the art shows the crack.
            VStack(spacing: 0) {
                Color.clear.frame(height: LayoutConstants.itemCardArtTop)
                ItemModalCrack()
                    .aspectRatio(1, contentMode: .fit)
            }
        }
    }

    private func levelPillLayer(from: Int, to: Int) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ItemForgeLevelTabs(from: from, to: to)
        }
    }

    // MARK: - Content under the art

    @ViewBuilder
    var cardContent: some View {
        cardHeader
        if isUpgrading {
            statsPlate(upgradePreviewEntries, caption: tr("If it becomes +\(currentUpgradeLevel + 1)", "Если станет +\(currentUpgradeLevel + 1)"))
            ItemCardLine(text: tr("The smith is striking…", "Кузнец бьёт…"), icon: "fx-forge-hammer")
        } else if let outcome = upgradeOutcome {
            outcomePlates(outcome)
        } else if showUpgradeConfirm {
            upgradePlates
        } else {
            statsPlate(statEntries, caption: compareCaption, struck: isBroken)
            if showSellConfirm {
                sellPlates
            } else {
                attackPlate
                healthPlate
                setPlate
                statusPlates
                effectPlates
                setSourceFact
                if let dropMode { dropPlates(dropMode) }
                if let shopMode { shopPlates(shopMode) }
            }
        }
    }

    // MARK: Header: what it is, its name

    var cardHeader: some View {
        let tint = DarkFantasyTheme.itemCardTint(for: item.rarity)
        // On the hero the tab beside the art says +7; in the bag the name does.
        let shown = currentUpgradeLevel > 0 && !isEquipped && !viewMode && !isAtAnvil ? item.displayName : item.itemName
        let name = dropMode?.headline?.name ?? shown
        return VStack(spacing: 0) {
            HStack(spacing: LayoutConstants.spaceXS) {
                if let setRank {
                    Image(decorative: setRank.sign)
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                        .clipShape(Circle())
                }
                Text(kindLine)
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(setRank?.ink ?? tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Text.plate(name, number: name.count > 18 ? DarkFantasyTheme.itemCardStatTight : DarkFantasyTheme.itemCardStat)
                .font(name.count > 18 ? DarkFantasyTheme.itemCardTitleLong : DarkFantasyTheme.itemCardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .shadow(color: rarityColor.opacity(DarkFantasyTheme.opacityStrong), radius: 10)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 4, y: 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityHeaderLabel)
    }

    /// "Rare helmet", "Epic two-handed weapon", "Epic gloves · Rot set".
    private var kindLine: String {
        if let headline = dropMode?.headline { return headline.kind }
        let hands = item.itemType == .weapon && item.isTwoHanded == true ? "two-handed " : ""
        let kind = item.itemType == .consumable
            ? (item.consumableType?.contains("potion") == true ? "potion" : "supply")
            : item.itemType.displayName.lowercased()
        let line = "\(item.rarity.displayName.capitalized) \(hands)\(kind)"
        return setRank.map { "\(line) · \($0.setWord)" } ?? line
    }

    /// The class the item is for, as the game names it ("Assassin" for rogue).
    var classRestrictionName: String {
        let restriction = (item.classRestriction ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !restriction.isEmpty, restriction != "none" else { return "" }
        return CharacterClass(rawValue: restriction)?.displayName ?? restriction.capitalized
    }

    private var accessibilityHeaderLabel: String {
        if let headline = dropMode?.headline { return "\(headline.name), \(headline.kind), \(headline.line)" }
        var parts = [item.displayName, kindLine]
        if !classRestrictionName.isEmpty { parts.append(tr("\(classRestrictionName) only", "только \(classRestrictionName)")) }
        if let quantity = item.quantity, quantity > 1 { parts.append(tr("quantity \(quantity)", "количество \(quantity)")) }
        return parts.joined(separator: ", ")
    }

    // MARK: Effects

    @ViewBuilder
    private var effectPlates: some View {
        ForEach(effectLines, id: \.self) { line in
            ItemCardLine(text: line, ink: isBroken ? DarkFantasyTheme.textTertiaryAA : DarkFantasyTheme.itemCardEffect)
        }
    }

    private var effectLines: [String] {
        // Bug #12: consumable specialEffect is stale in DB — description is canonical.
        // The bar says what a potion does, with this hero's numbers.
        if (isHealthPotion && heroHealth != nil) || (isStaminaPotion && heroStamina != nil) { return [] }
        if item.itemType == .consumable { return [trimmed(item.description)].filter { !$0.isEmpty } }
        // A set's long line is what its plate says; without the book it stays in words.
        let special = ownSet == nil ? trimmed(item.specialEffect) : ""
        return [special, trimmed(item.uniquePassive)].filter { !$0.isEmpty }
    }

    func trimmed(_ text: String?) -> String {
        (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Stats

    private static let statOrder = ["str", "agi", "vit", "end", "int", "wis", "luk", "cha"]

    /// Primary stats first in the hero sheet's order, the rest after.
    func orderedStatKeys(_ keys: [String]) -> [String] {
        let primary = Self.statOrder.filter { keys.contains($0) }
        let rest = keys.filter { !Self.statOrder.contains($0) }.sorted()
        return primary + rest
    }

    /// What the card shows when nothing else is going on: every stat, with the
    /// change against the piece worn now when there is one to compare.
    var statEntries: [ItemStatEntry] {
        let stats = item.effectiveStats
        if showsCompare {
            let deltas = Dictionary(uniqueKeysWithValues: compareDeltas.map { ($0.key, $0.delta) })
            let keys = orderedStatKeys(Array(Set(stats.keys).union(deltas.keys)))
            // Against an empty slot the change is the number itself.
            return keys.map { ItemStatEntry(key: $0, value: stats[$0], delta: comparedItem == nil ? 0 : deltas[$0] ?? 0) }
        }
        return orderedStatKeys(Array(stats.keys)).map { ItemStatEntry(key: $0, value: stats[$0], delta: 0) }
    }

    /// Every stat one level up.
    var upgradePreviewEntries: [ItemStatEntry] {
        let stats = item.effectiveStats
        let step = item.upgradeIncrementPerStat
        return orderedStatKeys(Array(stats.keys)).map {
            ItemStatEntry(key: $0, value: (stats[$0] ?? 0) + step, delta: step)
        }
    }

    /// The stats after the roll (the bag already holds the new level).
    func outcomeEntries(_ outcome: ItemUpgradeOutcome) -> [ItemStatEntry] {
        let stats = item.effectiveStats
        let step = item.upgradeIncrementPerStat
        let delta: Int
        switch outcome {
        case .success: delta = step
        case .dropped: delta = -step
        case .protected, .failed: delta = 0
        }
        return orderedStatKeys(Array(stats.keys)).map { ItemStatEntry(key: $0, value: stats[$0], delta: delta) }
    }

    /// "Against your Dragon Visage +7".
    private var compareCaption: String? {
        guard showsCompare else { return nil }
        if let worn = comparedItem { return tr("Against your \(worn.displayName)", "Против твоего: \(worn.displayName.tr)") }
        switch item.itemType {
        case .gloves, .boots, .legs: return tr("You wear no \(item.itemType.displayName.lowercased()) yet", "На этом месте пока ничего: \(item.itemType.displayName.lowercased())")
        default: return tr("Nothing worn in its place yet", "На этом месте пока ничего не надето")
        }
    }

    /// The numbers large under their signs: up to three, four a little closer, more in two rows.
    @ViewBuilder
    func statsPlate(_ entries: [ItemStatEntry], caption: String? = nil, struck: Bool = false) -> some View {
        if !entries.isEmpty {
            VStack(spacing: LayoutConstants.spaceXS) {
                if let caption {
                    Text(caption)
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                if entries.count == 4 || (entries.count < 4 && !isShort) {
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(entries) { statColumn($0, tight: entries.count == 4, struck: struck) }
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: LayoutConstants.spaceSM) {
                        ForEach(entries) { statCell($0, struck: struck) }
                    }
                }
            }
            .itemCardPlate()
        }
    }

    private func statColumn(_ entry: ItemStatEntry, tight: Bool, struck: Bool) -> some View {
        VStack(spacing: 0) {
            statIcon(entry.key, side: isShort ? LayoutConstants.iconMD : LayoutConstants.iconXL)
            HStack(spacing: LayoutConstants.space2XS) {
                statValue(entry, font: tight ? DarkFantasyTheme.itemCardStatTight : DarkFantasyTheme.itemCardStat, struck: struck)
                ItemDelta(delta: entry.delta, font: tight ? DarkFantasyTheme.itemCardLabel : DarkFantasyTheme.itemCardDelta,
                          arrow: tight ? 12 : 16)
            }
            .fixedSize()
            statName(entry.key)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(statA11y(entry, struck: struck))
    }

    private func statCell(_ entry: ItemStatEntry, struck: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: LayoutConstants.space2XS) {
                statIcon(entry.key, side: LayoutConstants.iconMD)
                statValue(entry, font: DarkFantasyTheme.itemCardValue, struck: struck)
                ItemDelta(delta: entry.delta, font: DarkFantasyTheme.itemCardLabel, arrow: 12)
            }
            .fixedSize()
            statName(entry.key)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(statA11y(entry, struck: struck))
    }

    private func statValue(_ entry: ItemStatEntry, font: Font, struck: Bool) -> some View {
        Text("\(entry.value ?? 0)")
            .strikethrough(struck)
            .font(font)
            .monospacedDigit()
            .foregroundStyle(struck || entry.value == nil ? DarkFantasyTheme.textTertiaryAA : statInk(entry))
    }

    /// Against an empty slot every number is a gain: it reads green, like a rise.
    private func statInk(_ entry: ItemStatEntry) -> Color {
        showsCompare && comparedItem == nil && entry.delta == 0 && (entry.value ?? 0) > 0
            ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.textPrimary
    }

    private func statName(_ key: String) -> some View {
        Text(statTitle(key))
            .font(DarkFantasyTheme.itemCardLabel)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
    }

    /// "Intellect" and "Endurance" stand whole in a quarter of the card.
    private func statTitle(_ key: String) -> String {
        key == "int" ? tr("Intellect", "Интеллект") : Item.statLabels[key] ?? key.capitalized
    }

    @ViewBuilder
    private func statIcon(_ key: String, side: CGFloat) -> some View {
        if let statType = StatType.allCases.first(where: { $0.apiKey == key }) {
            Image(decorative: statType.iconAsset)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
        } else {
            GameGlyph(derivedStatSymbol(for: key))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.gold)
                .frame(width: side, height: side)
        }
    }

    private func derivedStatSymbol(for key: String) -> String {
        switch key {
        case "damageMin", "damageMax": return "bolt.fill"
        case "critChance": return "scope"
        case "attackSpeed": return "speedometer"
        case "defense": return "shield.fill"
        case "hpBonus": return "heart.fill"
        case "manaBonus": return "drop.fill"
        default: return "circle.fill"
        }
    }

    private func statA11y(_ entry: ItemStatEntry, struck: Bool) -> String {
        let name = Item.statLabels[entry.key] ?? entry.key.capitalized
        var text = entry.value.map { "\(name) \($0)" } ?? tr("\(name) none", "\(name): нет")
        if entry.delta > 0 { text += tr(", up \(entry.delta)", ", больше на \(entry.delta)") }
        if entry.delta < 0 { text += tr(", down \(-entry.delta)", ", меньше на \(-entry.delta)") }
        if struck { text += tr(", not counted while broken", ", пока сломано, не считается") }
        return text
    }

    // MARK: - Compare vs worn piece

    /// Shop and bag only: an equipped item, a consumable, a chest item or an
    /// opponent's item has nothing to compare against.
    var showsCompare: Bool {
        !viewMode && onWithdraw == nil && !isEquipped && !isBroken && item.itemType != .consumable && !item.effectiveStats.isEmpty
    }

    private static let compareKeys = statOrder

    /// (key, delta) for every primary stat either piece touches.
    var compareDeltas: [(key: String, delta: Int)] {
        let new = item.effectiveStats
        let old = comparedItem?.effectiveStats ?? [:]
        return Self.compareKeys.compactMap { key -> (key: String, delta: Int)? in
            guard new[key] != nil || old[key] != nil else { return nil }
            return (key: key, delta: (new[key] ?? 0) - (old[key] ?? 0))
        }
    }

    private var wearer: CharacterClass? { playerClass ?? appState.currentCharacter?.characterClass }

    /// What the change is worth to this class (`GearWorth`), not the bare sum of the stats.
    var compareGain: Double {
        item.power(for: wearer) - (comparedItem?.power(for: wearer) ?? 0)
    }

    enum CompareVerdict { case better, worse, sidegrade }

    /// The word on the art: worth more to the hero, worth less, or the same
    /// while the stats moved around. `nil` when nothing changes at all.
    var compareVerdict: CompareVerdict? {
        if compareGain > 0.01 { return .better }
        if compareGain < -0.01 { return .worse }
        return compareDeltas.contains { $0.delta != 0 } ? .sidegrade : nil
    }

    /// Mirrors backend calculateMaxHp: 80 + 5 × VIT + 3 × END.
    var maxHpDelta: Int {
        let d = Dictionary(uniqueKeysWithValues: compareDeltas.map { ($0.key, $0.delta) })
        return (d["vit"] ?? 0) * 5 + (d["end"] ?? 0) * 3
    }

    /// What the change means for the hero's life: the bar with the part he loses or gains.
    @ViewBuilder
    private var healthPlate: some View {
        // A set's plate says more: beside it Vitality speaks for the health.
        if showsCompare, maxHpDelta != 0, ownSet == nil, brokenSet == nil {
            // Beside a long list of stats, or the attack's line, there is room for a line only.
            let tight = isShort || statEntries.count > 4 || attackDelta != 0
            if let now = currentMaxHp, now > 0, !tight {
                let after = max(1, now + maxHpDelta)
                ItemCardBar(
                    label: tr("Your max HP", "Твоё макс. здоровье"),
                    fraction: Double(min(now, after)) / Double(max(now, after)),
                    tint: DarkFantasyTheme.hpBlood,
                    rest: maxHpDelta > 0 ? DarkFantasyTheme.success : DarkFantasyTheme.itemCardLoss
                ) { healthChange(now) }
            } else {
                HStack {
                    Text(tr("Your max HP", "Твоё макс. здоровье"))
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                    Spacer(minLength: LayoutConstants.spaceXS)
                    healthChange(currentMaxHp)
                }
                .itemCardPlate(inset: LayoutConstants.spaceMD)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Worn gear counts in the blow (#414), so the card says what the change does to it.
    /// Same shares as the server's `baseDamage`; the total can land a point off.
    var attackDelta: Int {
        guard let wearer else { return 0 }
        let d = Dictionary(uniqueKeysWithValues: compareDeltas.map { ($0.key, $0.delta) })
        return Int(HeroMath.damage(of: wearer) { d[$0.apiKey] ?? 0 }.rounded())
    }

    @ViewBuilder
    private var attackPlate: some View {
        if showsCompare, attackDelta != 0, ownSet == nil, brokenSet == nil {
            HStack {
                Text(tr("Your attack", "Твоя атака"))
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer(minLength: LayoutConstants.spaceXS)
                ItemDelta(delta: attackDelta)
            }
            .itemCardPlate(inset: LayoutConstants.spaceMD)
            .accessibilityElement(children: .combine)
        }
    }

    /// The server adds prestige and passives on top, so the total can land a point off.
    private func healthChange(_ now: Int?) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            if let now {
                Text("\(now + maxHpDelta)")
                    .font(DarkFantasyTheme.itemCardValue)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .monospacedDigit()
            }
            ItemDelta(delta: maxHpDelta)
        }
    }

    // MARK: - A drop, the shop, a sale

    /// Who drops it and how often, or what it sells for.
    @ViewBuilder
    private func dropPlates(_ drop: DropContext) -> some View {
        if case .foreign(let why) = drop.fit { ItemCardLine(text: why, icon: "slot-mark-locked", ink: DarkFantasyTheme.textDanger) }
        if case .later(let level, _) = drop.fit { levelLine(level) }
        ForEach(drop.facts) { fact in
            ItemCardFact(label: fact.label, value: fact.value,
                         ink: fact.isGold ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary)
        }
        if let line = drop.headline?.line, !line.isEmpty { ItemCardLine(text: line, ink: DarkFantasyTheme.textSecondary) }
        if let note = drop.note { ItemCardLine(text: note, ink: DarkFantasyTheme.textSecondary) }
    }

    /// What is left in the purse, or how much is missing.
    @ViewBuilder
    private func shopPlates(_ shop: ShopContext) -> some View {
        let price = shop.total(purchaseQuantity)
        let purse = shop.isGemPurchase ? playerGems : shop.playerGold
        let coin = shop.isGemPurchase ? "icon-gems" : "icon-gold"
        if shop.meetsLevel {
            if shop.canAfford {
                ItemCardFact(label: shop.isGemPurchase ? tr("Gems left after", "Камней останется") : tr("Gold left after", "Золота останется"),
                             value: max(0, purse - price).formatted(), icon: coin, ink: DarkFantasyTheme.textPrimary)
            } else {
                ItemCardFact(label: tr("You are short", "Не хватает"), value: max(0, price - purse).formatted(), icon: coin,
                             ink: DarkFantasyTheme.itemCardLoss)
            }
            if let note = shop.dayPriceNote { ItemCardLine(text: note, ink: DarkFantasyTheme.textSecondary) }
        }
    }

    @ViewBuilder
    private var sellPlates: some View {
        ItemCardLine(text: tr("Sell it? You cannot get it back", "Продать? Назад не вернёшь"), ink: DarkFantasyTheme.itemCardLoss)
        ItemCardFact(label: tr("You get", "Получишь"), value: (item.sellPrice ?? 0).formatted(), icon: "icon-gold")
    }

    // MARK: - Status: what keeps the hero from it, its wear

    private func levelLine(_ need: Int) -> some View {
        ItemCardLine(text: tr("You are level \(playerLevel), \(max(0, need - playerLevel)) more to go", "У тебя уровень \(playerLevel), осталось ещё \(max(0, need - playerLevel))"),
                     icon: "slot-mark-locked", ink: DarkFantasyTheme.textDanger)
    }

    @ViewBuilder
    private var statusPlates: some View {
        if item.itemType == .consumable {
            if let restore = staminaRestore {
                if let stamina = heroStamina { staminaBar(restore: restore, current: stamina.current, cap: stamina.max) }
                if let drunk = staminaPotionsToday, drunk >= AppConstants.staminaPotionsPerDay {
                    // Said before the gold is spent: the shop sold a third one in silence.
                    ItemCardLine(text: shopMode == nil ? tr("You drank all of today's stamina potions", "Зелья выносливости на сегодня выпиты") : tr("Enough drunk today. This one is for tomorrow", "На сегодня хватит. Это на завтра"),
                                 ink: DarkFantasyTheme.itemCardWarning)
                } else {
                    ItemCardLine(text: AppConstants.staminaPotionsPerDay == 1 ? tr("One stamina potion a day, any size", "Одно зелье выносливости в день, любого размера") : tr("\(AppConstants.staminaPotionsPerDay) stamina potions a day, any size", "Зелий выносливости в день: \(AppConstants.staminaPotionsPerDay), любого размера"), ink: DarkFantasyTheme.textSecondary)
                }
            } else if isHealthPotion, let health = heroHealth {
                healthBar(current: health.current, cap: health.max)
            }
            if showsStock { ItemCardStock(item: item, count: item.quantity ?? 0) }
        } else {
            if let shop = shopMode, !shop.meetsLevel {
                levelLine(shop.requiredLevel)
            } else if shouldCheckEquipEligibility && !levelMet {
                levelLine(item.itemLevel)
            } else if shouldCheckEquipEligibility && !classMet {
                ItemCardLine(text: tr("Only a \(classRestrictionName) can wear it", "Носить может только \(classRestrictionName)"), icon: "slot-mark-locked", ink: DarkFantasyTheme.textDanger)
            }
            if shopMode == nil, dropMode == nil {
                if isBroken || isWorn { wearBar }
                if currentUpgradeLevel >= 10 { ItemCardLine(text: tr("Fully upgraded", "Улучшено до предела"), icon: "fx-forge-hammer") }
            }
            if onWithdraw != nil {
                ItemCardLine(text: tr("All your heroes share this chest", "Этот сундук общий для всех твоих героев"), icon: ChestStore.shared.picture, ink: DarkFantasyTheme.textSecondary)
            }
        }
    }

    /// Only when it is time to mend: 100 / 100 says nothing.
    private var wearBar: some View {
        let ink = isBroken ? DarkFantasyTheme.itemCardLoss : DarkFantasyTheme.itemCardWarning
        return ItemCardBar(
            label: isBroken ? tr("Gives nothing until repaired", "Пока не починишь, ничего не даёт") : tr("Nearly broken, repair it soon", "Почти сломано, почини скорее"),
            ink: ink, fraction: durabilityFraction, tint: ink
        ) {
            Text("\(item.durability ?? 0) / \(item.maxDurability ?? 0)")
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(ink)
                .monospacedDigit()
                .fixedSize()
        }
    }

    // MARK: Stamina potions

    /// Stamina a potion gives back (consumable-effects.ts defaults; the large
    /// one fills the bar).
    var staminaRestore: Int? {
        switch item.resolvedImageKey ?? "" {
        case "stamina_potion_small": return 30
        case "stamina_potion_medium": return 60
        case "stamina_potion_large": return Int.max / 2
        default: return nil
        }
    }

    var isStaminaPotion: Bool { staminaRestore != nil }

    private func staminaBar(restore: Int, current: Int, cap: Int) -> some View {
        let after = max(current, min(cap, current + restore))
        return ItemCardBar(label: tr("Stamina", "Выносливость"), fraction: Double(after) / Double(max(cap, 1)), tint: DarkFantasyTheme.stamina,
                           base: Double(current) / Double(max(cap, 1))) {
            restored(after, cap: cap, gain: after - current)
        }
    }

    private func restored(_ after: Int, cap: Int, gain: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text("\(after) / \(cap)")
                .font(DarkFantasyTheme.itemCardValue)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .monospacedDigit()
            ItemDelta(delta: gain)
        }
    }

    // MARK: Health potions

    private var isHealthPotion: Bool { (item.resolvedImageKey ?? "").hasPrefix("health_potion") }

    private func healthBar(current: Int, cap: Int) -> some View {
        let now = min(max(0, current), cap)
        let after = min(cap, now + InventoryService.estimatedHpRestore(consumableType: item.resolvedImageKey, maxHp: cap))
        return ItemCardBar(label: now >= cap ? tr("Health is full", "Здоровье полное") : tr("Health", "Здоровье"), fraction: Double(after) / Double(max(cap, 1)),
                           tint: DarkFantasyTheme.danger, base: Double(now) / Double(max(cap, 1))) {
            restored(after, cap: cap, gain: after - now)
        }
    }

    /// The hero's own potion, not one on a shelf or in a foe's spoils.
    private var showsStock: Bool {
        item.itemType == .consumable && !viewMode && shopMode == nil && dropMode == nil
            && onWithdraw == nil && (item.quantity ?? 0) > 0
    }

    // MARK: - Blacksmith

    /// A miss can take a level only from the drop level up, and only there does the
    /// server charge for protection.
    private var canDrop: Bool { upgradeChance < 100 && currentUpgradeLevel >= Item.upgradeDowngradeFrom }

    @ViewBuilder
    private var upgradePlates: some View {
        let ink = upgradeChance >= 100 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardWarning
        statsPlate(upgradePreviewEntries, caption: tr("If it becomes +\(currentUpgradeLevel + 1)", "Если станет +\(currentUpgradeLevel + 1)"))
        ItemCardBar(label: tr("Chance to land", "Шанс удачи"), fraction: Double(upgradeChance) / 100, tint: ink) {
            Text("\(upgradeChance)%")
                .font(DarkFantasyTheme.itemCardValue)
                .foregroundStyle(ink)
                .monospacedDigit()
        }
        if canDrop {
            ItemCardLine(text: useProtection ? tr("A miss leaves it at +\(currentUpgradeLevel)", "При неудаче останется +\(currentUpgradeLevel)") : tr("A miss drops it to +\(currentUpgradeLevel - 1)", "При неудаче упадёт до +\(currentUpgradeLevel - 1)"),
                         ink: useProtection ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardLoss)
            scrollPlate
        } else if upgradeChance < 100 {
            ItemCardLine(text: tr("On a miss only the gold is gone", "При неудаче пропадёт только золото"), ink: DarkFantasyTheme.textSecondary)
        }
    }

    private var scrollPlate: some View {
        Toggle(isOn: $useProtection) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(decorative: "icon-protection-scroll")
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                VStack(alignment: .leading, spacing: 0) {
                    Text(tr("Protection Scroll", "Свиток защиты"))
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Text(tr("Only on a miss", "Только при неудаче"))
                            .font(DarkFantasyTheme.itemCardLabel)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                        CurrencyDisplay(gold: 0, gems: Item.upgradeProtectionGems, size: .mini, currencyType: .gems, animated: false)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
        }
        .toggleStyle(.forged)
        .disabled(playerGems < Item.upgradeProtectionGems)
        .itemCardPlate()
    }

    @ViewBuilder
    private func outcomePlates(_ outcome: ItemUpgradeOutcome) -> some View {
        switch outcome {
        case .success(let level):
            ItemCardLine(text: level >= 10 ? tr("It worked. +10, there is no higher", "Получилось. +10, выше некуда") : tr("It worked. Now it is +\(level)", "Получилось. Теперь +\(level)"),
                         icon: "slot-mark-better", ink: DarkFantasyTheme.textSuccess)
        case .protected(let level):
            ItemCardLine(text: tr("Missed, but the scroll held. Still +\(level)", "Мимо, но свиток удержал. Всё ещё +\(level)"), icon: "icon-protection-scroll", ink: DarkFantasyTheme.itemCardSaved)
        case .dropped(let level):
            ItemCardLine(text: tr("Missed. It dropped to +\(level)", "Мимо. Упало до +\(level)"), icon: "slot-mark-worse", ink: DarkFantasyTheme.itemCardLoss)
        case .failed(let level):
            ItemCardLine(text: tr("Missed. Still +\(level), only the gold is gone", "Мимо. Всё ещё +\(level), пропало только золото"), icon: "slot-mark-worse", ink: DarkFantasyTheme.itemCardLoss)
        }
        statsPlate(outcomeEntries(outcome))
        if case .dropped = outcome {
            ItemCardLine(text: tr("A Protection Scroll would have held it", "Свиток защиты удержал бы"), icon: "icon-protection-scroll", ink: DarkFantasyTheme.textSecondary)
        }
    }

    // MARK: - The tale

    /// The tale opens from the card of any catalog thing; what of it the account
    /// may read is the server's to say. Not while the anvil works.
    var canReadTale: Bool {
        item.catalogId?.isEmpty == false && !isUpgrading && upgradeOutcome == nil && !showUpgradeConfirm
    }
}
