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

    @ViewBuilder
    var cardStage: some View {
        ZStack(alignment: .top) {
            stageCenterpiece

            HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
                VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                    ForEach(Array(stageTags.prefix(2).enumerated()), id: \.offset) { _, tag in
                        tag
                    }
                }
                Spacer(minLength: 0)
                if let badge = stageBadge {
                    badge
                }
            }
            .padding(.horizontal, LayoutConstants.itemCardTagInset)
            .padding(.top, LayoutConstants.itemCardTagTop)
        }
    }

    var stageTags: [ItemModalTag] {
        if let dropMode { return dropMode.fit.map { [$0.tag] } ?? [] }
        var tags: [ItemModalTag] = []
        if isEquipped { tags.append(.equipped()) }
        if shouldCheckEquipEligibility && !levelMet {
            tags.append(.blocked("LEVEL \(item.itemLevel)"))
        } else if shouldCheckEquipEligibility && !classMet {
            tags.append(.blocked("\(classRestrictionName.uppercased()) ONLY"))
        } else if showsCompare, let verdict = compareVerdict {
            switch verdict {
            case .better: tags.append(.better())
            case .worse: tags.append(.worse())
            case .sidegrade: tags.append(.sidegrade())
            }
        }
        if isWorn { tags.append(.worn()) }
        if currentUpgradeLevel >= 10 && upgradeOutcome == nil { tags.append(.maxed()) }
        return tags
    }

    var stageBadge: ItemModalBadge? {
        if item.itemType == .consumable {
            guard let qty = item.quantity, qty > 1 else { return nil }
            return ItemModalBadge(text: "×\(qty)", color: DarkFantasyTheme.itemCardTint(for: item.rarity))
        }
        // The blacksmith shows the level on the art itself.
        guard upgradeOutcome == nil, !showUpgradeConfirm, !isUpgrading, currentUpgradeLevel > 0 else { return nil }
        return ItemModalBadge(text: "+\(currentUpgradeLevel)")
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
                        Color.clear.frame(height: LayoutConstants.itemCardCrestClear)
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
            stampLayer(ItemModalStamp(title: "Broken", kind: .broken), crack: true)
        }
    }

    private func levelPillLayer(from: Int, to: Int) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ItemForgeLevelTabs(from: from, to: to)
        }
    }

    private func stampLayer(_ stamp: ItemModalStamp, crack: Bool) -> some View {
        ZStack {
            if crack {
                VStack(spacing: 0) {
                    Color.clear.frame(height: LayoutConstants.itemCardCrestClear)
                    ItemModalCrack()
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            VStack(spacing: 0) {
                Color.clear.frame(height: LayoutConstants.itemCardCrestClear)
                stamp
                    .frame(maxHeight: .infinity)
            }
        }
    }

    // MARK: - Content under the art

    @ViewBuilder
    var cardContent: some View {
        cardHeader
        cardEffects
        if isUpgrading {
            strikingPanel
            statsGrid(upgradePreviewEntries)
        } else if let outcome = upgradeOutcome {
            outcomePanel(outcome)
            statsGrid(outcomeEntries(outcome))
        } else if showUpgradeConfirm {
            upgradePanel
            statsGrid(upgradePreviewEntries)
        } else {
            statsGrid(statEntries, struck: isBroken)
            if showsCompare {
                compareBlock
            }
            if let dropMode { dropPanel(dropMode) }
            statusBlock
        }
    }

    // MARK: Header — rarity · kind, name, level and class

    var cardHeader: some View {
        let tint = DarkFantasyTheme.itemCardTint(for: item.rarity)
        let headline = dropMode?.headline
        let name = headline?.name ?? item.itemName
        return VStack(spacing: LayoutConstants.space2XS) {
            Text(headline?.kind.uppercased() ?? "\(item.rarity.displayName) · \(item.itemType.displayName.uppercased())")
                .font(DarkFantasyTheme.itemCardLabel)
                .tracking(2.5)
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(name.uppercased())
                .font(name.count > 18 ? DarkFantasyTheme.itemCardNameLong : DarkFantasyTheme.itemCardName)
                .tracking(0.6)
                .foregroundStyle(tint)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: rarityColor.opacity(DarkFantasyTheme.opacityMedium), radius: 10)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 6, y: 2)
            Text(headline?.line ?? metaLine)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(metaBlocked ? DarkFantasyTheme.textDanger : DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityHeaderLabel)
    }

    /// The class the item is for, as the game names it ("Assassin" for rogue).
    var classRestrictionName: String {
        let restriction = (item.classRestriction ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !restriction.isEmpty, restriction != "none" else { return "" }
        return CharacterClass(rawValue: restriction)?.displayName ?? restriction.capitalized
    }

    /// "Level 22 · Warrior · Two-handed"; for consumables, how many are in the bag.
    var metaLine: String {
        if item.itemType == .consumable {
            if let qty = item.quantity, qty > 1 { return "\(qty) in the bag" }
            return "Consumable"
        }
        var parts = ["Level \(item.itemLevel)"]
        parts.append(classRestrictionName.isEmpty ? "Any class" : classRestrictionName)
        if item.itemType == .weapon {
            parts.append(item.isTwoHanded == true ? "Two-handed" : "One-handed")
        }
        return parts.joined(separator: " · ")
    }

    /// BUG-63: the line turns red when level or class keeps the hero from wearing it.
    var metaBlocked: Bool {
        shouldCheckEquipEligibility && (!levelMet || !classMet)
    }

    var accessibilityHeaderLabel: String {
        if let headline = dropMode?.headline { return "\(headline.name), \(headline.kind), \(headline.line)" }
        let rarity = item.rarity.displayName.lowercased()
        let type = item.itemType.displayName.lowercased()
        let hand = item.itemType == .weapon ? (item.isTwoHanded == true ? "two-handed" : "one-handed") : ""
        let qtyFragment = (item.quantity.map { $0 > 1 ? "quantity \($0)" : nil } ?? nil) ?? ""
        let classFragment = classRestrictionName.isEmpty ? "" : "\(classRestrictionName) only"
        let upgrade = currentUpgradeLevel > 0 ? "plus \(currentUpgradeLevel)" : ""
        return [
            item.itemName,
            upgrade,
            rarity,
            type,
            hand,
            "level \(item.itemLevel)",
            classFragment,
            qtyFragment,
        ]
        .filter { !$0.isEmpty }
        .joined(separator: ", ")
    }

    // MARK: Effects — special effect, unique passive; a consumable's description

    @ViewBuilder
    var cardEffects: some View {
        let lines = effectLines
        if !lines.isEmpty {
            VStack(spacing: LayoutConstants.spaceXS) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    effectPill(line.text, color: line.color, struck: isBroken)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    var effectLines: [(text: String, color: Color)] {
        // Bug #12: consumable specialEffect is stale in DB — description is canonical.
        if item.itemType == .consumable {
            let desc = trimmed(item.description)
            return desc.isEmpty ? [] : [(text: desc, color: DarkFantasyTheme.itemCardEffect)]
        }
        var lines: [(text: String, color: Color)] = []
        let special = trimmed(item.specialEffect)
        if !special.isEmpty { lines.append((text: special, color: DarkFantasyTheme.itemCardEffect)) }
        let passive = trimmed(item.uniquePassive)
        if !passive.isEmpty { lines.append((text: passive, color: DarkFantasyTheme.cyan)) }
        return lines
    }

    func effectPill(_ text: String, color: Color, struck: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Rectangle()
                .fill(color)
                .frame(width: 7, height: 7)
                .rotationEffect(.degrees(45))
                .accessibilityHidden(true)
            Text(text.uppercased())
                .strikethrough(struck)
                .font(DarkFantasyTheme.itemCardLabel)
                .tracking(1.4)
                .foregroundStyle(color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceXS + 2)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXL)
                .fill(color.opacity(DarkFantasyTheme.opacityLight))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXL)
                .stroke(color.opacity(0.5), lineWidth: 1)
        )
        .opacity(struck ? 0.55 : 1)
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
            return keys.map { ItemStatEntry(key: $0, value: stats[$0], delta: deltas[$0] ?? 0) }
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

    @ViewBuilder
    func statsGrid(_ entries: [ItemStatEntry], struck: Bool = false) -> some View {
        if !entries.isEmpty {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: LayoutConstants.spaceSM),
                    GridItem(.flexible(), spacing: LayoutConstants.spaceSM),
                ],
                spacing: LayoutConstants.spaceSM
            ) {
                ForEach(entries) { entry in
                    statCell(entry, struck: struck)
                }
            }
        }
    }

    func statCell(_ entry: ItemStatEntry, struck: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceXS + 2) {
            statIcon(entry.key)
            Text(shortStatLabel(entry.key))
                .font(DarkFantasyTheme.itemCardLabel)
                .tracking(1)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: LayoutConstants.spaceXS)
            Text(entry.value.map { "\($0)" } ?? "—")
                .strikethrough(struck)
                .font(DarkFantasyTheme.itemCardValue)
                .foregroundStyle(struck ? DarkFantasyTheme.textTertiaryAA : DarkFantasyTheme.textPrimary)
                .monospacedDigit()
            if entry.delta != 0 {
                Text(entry.delta > 0 ? "▲\(entry.delta)" : "▼\(-entry.delta)")
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(entry.delta > 0 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardLoss)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .frame(height: LayoutConstants.itemCardStatHeight)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .fill(DarkFantasyTheme.itemCardPanel.opacity(0.75))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
        .opacity(struck ? 0.6 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(statA11y(entry, struck: struck))
    }

    @ViewBuilder
    func statIcon(_ key: String) -> some View {
        if let statType = StatType.allCases.first(where: { $0.apiKey == key }) {
            Image(statType.iconAsset)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
        } else {
            GameGlyph(derivedStatSymbol(for: key))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.gold)
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
        }
    }

    func shortStatLabel(_ key: String) -> String {
        if let statType = StatType.allCases.first(where: { $0.apiKey == key }) {
            return statType.rawValue
        }
        switch key {
        case "damageMin": return "DMG MIN"
        case "damageMax": return "DMG MAX"
        case "critChance": return "CRIT"
        case "attackSpeed": return "SPEED"
        case "defense": return "DEF"
        case "hpBonus": return "HP"
        case "manaBonus": return "MANA"
        default: return key.uppercased()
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
        var text = entry.value.map { "\(name) \($0)" } ?? "\(name) none"
        if entry.delta > 0 { text += ", up \(entry.delta)" }
        if entry.delta < 0 { text += ", down \(-entry.delta)" }
        if struck { text += ", not counted while broken" }
        return text
    }

    // MARK: - Compare vs worn piece

    /// Shop and bag only: an equipped item, a consumable, a chest item or an
    /// opponent's item has nothing to compare against.
    var showsCompare: Bool {
        !viewMode && onWithdraw == nil && !isEquipped && item.itemType != .consumable && !item.effectiveStats.isEmpty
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

    /// Sum of the stat changes.
    var compareGain: Int {
        compareDeltas.reduce(0) { $0 + $1.delta }
    }

    enum CompareVerdict { case better, worse, sidegrade }

    /// The word on the art: the stat total went up, went down, or stayed the
    /// same while the stats moved around. `nil` when nothing changes at all.
    var compareVerdict: CompareVerdict? {
        if compareGain > 0 { return .better }
        if compareGain < 0 { return .worse }
        return compareDeltas.contains { $0.delta != 0 } ? .sidegrade : nil
    }

    /// Mirrors backend calculateMaxHp: 80 + 5 × VIT + 3 × END.
    var maxHpDelta: Int {
        let d = Dictionary(uniqueKeysWithValues: compareDeltas.map { ($0.key, $0.delta) })
        return (d["vit"] ?? 0) * 5 + (d["end"] ?? 0) * 3
    }

    var compareBlock: some View {
        ItemModalPanel {
            HStack(spacing: LayoutConstants.spaceSM) {
                panelLabel("VS")
                if let other = comparedItem {
                    ItemImageView(
                        imageKey: other.resolvedImageKey,
                        imageUrl: other.imageUrl,
                        systemIcon: other.consumableIcon,
                        systemIconColor: other.consumableIconColor,
                        placeholderIcon: other.itemType.icon
                    )
                    .autoLoad()
                    .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                    .accessibilityHidden(true)
                    Text(other.displayName)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else {
                    Text("Empty slot")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }
            if maxHpDelta != 0 {
                panelDivider
                HStack(spacing: LayoutConstants.spaceSM) {
                    panelLabel("MAX HP")
                    Spacer(minLength: LayoutConstants.spaceXS)
                    if let hp = currentMaxHp {
                        // "≈": the server adds prestige and passive % HP on
                        // top and floors once more, so the real value can
                        // land a point off (185 → 214 shown, 215 real —
                        // QA 2026-12-20, B43).
                        Text("\(hp) → ≈\(hp + maxHpDelta)")
                            .font(DarkFantasyTheme.itemCardValue)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .monospacedDigit()
                    }
                    deltaText(maxHpDelta)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Who drops it and how often, or what it sells for.
    @ViewBuilder
    func dropPanel(_ drop: DropContext) -> some View {
        if !drop.facts.isEmpty || drop.note != nil {
            ItemModalPanel {
                ForEach(drop.facts) { fact in
                    HStack(spacing: LayoutConstants.spaceSM) {
                        panelLabel(fact.label.uppercased())
                        Spacer(minLength: LayoutConstants.spaceXS)
                        Text(fact.value)
                            .font(fact.isGold ? DarkFantasyTheme.itemCardValue : DarkFantasyTheme.body)
                            .foregroundStyle(fact.isGold ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary)
                            .multilineTextAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let note = drop.note {
                    Text(note)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    func deltaText(_ delta: Int) -> some View {
        Text(delta > 0 ? "▲\(delta)" : "▼\(-delta)")
            .font(DarkFantasyTheme.itemCardLabel)
            .foregroundStyle(delta > 0 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardLoss)
            .monospacedDigit()
    }

    func panelLabel(_ text: String, color: Color = DarkFantasyTheme.textTertiaryAA) -> some View {
        Text(text)
            .font(DarkFantasyTheme.itemCardLabel)
            .tracking(1.5)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    var panelDivider: some View {
        Rectangle()
            .fill(DarkFantasyTheme.borderSubtle)
            .frame(height: 1)
    }

    // MARK: - Status — wear, upgrade level, what keeps the hero from it

    @ViewBuilder
    var statusBlock: some View {
        if item.itemType == .consumable {
            if let restore = staminaRestore, let stamina = heroStamina {
                staminaPanel(restore: restore, current: stamina.current, cap: stamina.max)
            }
        } else {
            if shouldCheckEquipEligibility && !levelMet {
                levelLockPanel
            } else if shouldCheckEquipEligibility && !classMet {
                classLockPanel
            }
            if shopMode == nil, dropMode == nil {
                conditionPanel
            }
        }
    }

    var conditionPanel: some View {
        let accent: Color = isBroken
            ? DarkFantasyTheme.itemCardLoss.opacity(0.55)
            : isWorn ? DarkFantasyTheme.itemCardWarning.opacity(0.5) : DarkFantasyTheme.borderSubtle
        return ItemModalPanel(accent: accent) {
            if hasDurability {
                durabilityRows
                panelDivider
            }
            HStack(spacing: LayoutConstants.spaceSM) {
                panelLabel("UPGRADE")
                ItemModalPips(level: currentUpgradeLevel)
                Text("+\(currentUpgradeLevel) / +10")
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .monospacedDigit()
                    .fixedSize()
            }
        }
    }

    @ViewBuilder
    var durabilityRows: some View {
        let dur = item.durability ?? 0
        let maxDur = item.maxDurability ?? 0
        let labelColor: Color = isBroken ? DarkFantasyTheme.itemCardLoss
            : isWorn ? DarkFantasyTheme.itemCardWarning : DarkFantasyTheme.textTertiaryAA
        HStack {
            panelLabel(isBroken ? "BROKEN" : "DURABILITY", color: labelColor)
            Spacer(minLength: LayoutConstants.spaceXS)
            Text("\(dur) / \(maxDur)")
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(isBroken || isWorn ? labelColor : DarkFantasyTheme.textPrimary)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Durability \(dur) of \(maxDur)\(isBroken ? ", broken" : "")")
        meterBar(fraction: durabilityFraction, fill: durabilityColor)
        if isBroken {
            Text("It gives no stats until you repair it.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.itemCardLoss)
                .fixedSize(horizontal: false, vertical: true)
        } else if isWorn {
            Text("Repair it soon: at 0 it stops giving stats.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.itemCardWarning)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    func meterBar(fraction: Double, fill: Color) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                    .fill(DarkFantasyTheme.bgAbyss)
                RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                    .fill(LinearGradient(colors: [fill.opacity(0.75), fill], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * max(0, min(1, fraction)))
                    .overlay(BarFillHighlight(cornerRadius: LayoutConstants.radiusXS))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    var levelLockPanel: some View {
        let need = item.itemLevel
        return ItemModalPanel(accent: DarkFantasyTheme.itemCardLoss.opacity(0.45)) {
            HStack {
                panelLabel("REQUIRES LEVEL \(need)", color: DarkFantasyTheme.itemCardLoss)
                Spacer(minLength: LayoutConstants.spaceXS)
                Text("\(playerLevel) / \(need)")
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .monospacedDigit()
            }
            meterBar(fraction: need > 0 ? Double(playerLevel) / Double(need) : 0, fill: DarkFantasyTheme.purple)
            Text("You are level \(playerLevel): \(max(0, need - playerLevel)) more to go.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    var classLockPanel: some View {
        let hero = playerClass?.displayName ?? "hero"
        let chestHint = onDeposit != nil ? " The shared chest keeps it for your other heroes." : ""
        return ItemModalPanel(accent: DarkFantasyTheme.itemCardLoss.opacity(0.45)) {
            panelLabel("\(classRestrictionName.uppercased()) ONLY", color: DarkFantasyTheme.itemCardLoss)
            Text("Your \(hero) can't wear it.\(chestHint)")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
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

    func staminaPanel(restore: Int, current: Int, cap: Int) -> some View {
        let after = min(cap, current + restore)
        let safeCap = max(cap, 1)
        return ItemModalPanel(accent: DarkFantasyTheme.stamina.opacity(0.45)) {
            HStack {
                panelLabel("STAMINA")
                Spacer(minLength: LayoutConstants.spaceXS)
                Text(after > current ? "\(current) → \(after) / \(cap)" : "\(current) / \(cap)")
                    .font(DarkFantasyTheme.itemCardValue)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .monospacedDigit()
            }
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(DarkFantasyTheme.bgAbyss)
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(DarkFantasyTheme.stamina.opacity(DarkFantasyTheme.opacityStrong))
                        .frame(width: w * max(0, min(1, Double(after) / Double(safeCap))))
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(DarkFantasyTheme.staminaGradient)
                        .frame(width: w * max(0, min(1, Double(current) / Double(safeCap))))
                        .overlay(BarFillHighlight(cornerRadius: LayoutConstants.radiusXS))
                }
            }
            .frame(height: 10)
            .accessibilityHidden(true)
            Text("Two stamina potions a day, any size.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Blacksmith

    var upgradeChanceColor: Color {
        upgradeChance >= 100 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardWarning
    }

    var upgradeFailLine: String {
        if upgradeChance >= 100 { return "Every strike lands at this level." }
        if currentUpgradeLevel < Item.upgradeDowngradeFrom { return "On a miss only the gold is gone." }
        return useProtection
            ? "On a miss it stays +\(currentUpgradeLevel); the scroll is used."
            : "On a miss it drops to +\(currentUpgradeLevel - 1)."
    }

    var upgradePanel: some View {
        let color = upgradeChanceColor
        let dropRisk = upgradeChance < 100 && currentUpgradeLevel >= Item.upgradeDowngradeFrom
        return ItemModalPanel(accent: color.opacity(0.45)) {
            HStack(spacing: LayoutConstants.spaceMS) {
                ItemModalChanceRing(chance: upgradeChance, color: color)
                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(upgradeChance >= 100 ? "CAN'T FAIL" : "\(upgradeChance)% SUCCESS")
                        .font(DarkFantasyTheme.itemCardLabel)
                        .tracking(1.5)
                        .foregroundStyle(color)
                    Text(upgradeFailLine)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(dropRisk && !useProtection ? DarkFantasyTheme.itemCardLoss : DarkFantasyTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // Below the drop level a miss loses nothing, and the server does
            // not charge protection there.
            if currentUpgradeLevel >= Item.upgradeDowngradeFrom && upgradeChance < 100 {
                panelDivider
                Toggle(isOn: $useProtection) {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Image("icon-protection-scroll")
                            .resizable()
                            .scaledToFit()
                            .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Protection Scroll")
                                .font(DarkFantasyTheme.itemCardLabel)
                                .tracking(1.2)
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                            HStack(spacing: LayoutConstants.spaceXS) {
                                Text("Only if it fails ·")
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                                CurrencyDisplay(gold: 0, gems: Item.upgradeProtectionGems, size: .mini, currencyType: .gems, animated: false)
                            }
                        }
                    }
                }
                .toggleStyle(.forged)
                .tint(DarkFantasyTheme.success)
                .disabled(playerGems < Item.upgradeProtectionGems)
            }
        }
    }

    var strikingPanel: some View {
        ItemModalPanel(accent: DarkFantasyTheme.gold.opacity(0.5)) {
            HStack(spacing: LayoutConstants.spaceSM) {
                HexPulseLoader(.compact)
                    .tint(DarkFantasyTheme.goldBright)
                Text("Striking…")
                    .font(DarkFantasyTheme.itemCardValue)
                    .tracking(4)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            .frame(maxWidth: .infinity)
            .frame(height: LayoutConstants.itemCardRing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Upgrading")
    }

    func outcomePanel(_ outcome: ItemUpgradeOutcome) -> some View {
        let level = outcome.level
        let title: String
        let color: Color
        let note: String
        let lost: Int?
        switch outcome {
        case .success:
            title = "SUCCESS · NOW +\(level)"
            color = DarkFantasyTheme.textSuccess
            lost = nil
            if level < 10, level < upgradeChances.count {
                note = "Next: +\(level + 1) at \(upgradeChances[level])%."
            } else {
                note = level >= 10 ? "Maxed out at +10." : "Next: +\(level + 1)."
            }
        case .protected:
            title = "MISSED — THE SCROLL HELD"
            color = DarkFantasyTheme.itemCardSaved
            note = "Still +\(level). The protection is used."
            lost = nil
        case .dropped:
            title = "MISSED · DROPPED TO +\(level)"
            color = DarkFantasyTheme.itemCardLoss
            note = "A Protection Scroll keeps the level on a miss."
            lost = level + 1
        case .failed:
            title = "MISSED"
            color = DarkFantasyTheme.itemCardLoss
            note = "Still +\(level). Only the gold is gone."
            lost = nil
        }
        return ItemModalPanel(accent: color.opacity(0.5)) {
            Text(title)
                .font(DarkFantasyTheme.itemCardValue)
                .tracking(2)
                .foregroundStyle(color)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            HStack(spacing: LayoutConstants.spaceSM) {
                panelLabel("UPGRADE")
                ItemModalPips(level: level, lost: lost)
                Text("+\(level) / +10")
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .monospacedDigit()
                    .fixedSize()
            }
            Text(note)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Flavor (description + optional set)

    /// The tale opens from the card of any catalog thing; what of it the account
    /// may read is the server's to say. Not while the anvil works.
    var canReadTale: Bool {
        item.catalogId?.isEmpty == false && !isUpgrading && upgradeOutcome == nil && !showUpgradeConfirm
    }

    @ViewBuilder
    var flavorSection: some View {
        let desc = item.itemType == .consumable ? "" : trimmed(item.description)
        let setName = trimmed(item.setName)
        if !desc.isEmpty || !setName.isEmpty || canReadTale {
            VStack(spacing: LayoutConstants.spaceXS) {
                if !desc.isEmpty {
                    Text("“\(desc)”")
                        .font(DarkFantasyTheme.itemCardFlavor)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !setName.isEmpty {
                    Text("Set: \(setName)")
                        .font(DarkFantasyTheme.itemCardLabel)
                        .tracking(1)
                        .foregroundStyle(DarkFantasyTheme.textSuccess)
                        .accessibilityLabel("Part of \(setName) set")
                }
                if canReadTale {
                    Button {
                        showTale = true
                    } label: {
                        ForgedTag(text: "The Tale", ink: DarkFantasyTheme.goldBright, height: 28)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Read the tale of \(item.itemName)")
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}
