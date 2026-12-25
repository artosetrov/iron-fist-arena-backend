import SwiftUI

/// Victory over a dungeon boss, on a painted reward card over the dungeon.
///
/// The drop is the hero of the card (Art, 2026-12-24: "it isn't clear what
/// matters; it should be the thing you got"): the item big on rays of its
/// rarity, its name, what it changes against the worn piece, and EQUIP. A tap
/// on it opens the item's own card (`ItemDetailSheet`). Gold and XP are one slim
/// line under it. No drop: the title and the gold take the item's place.
///
/// The dungeon's progress and the sealed next boss are not here: CONTINUE closes
/// the card and that boss awakens (`BossAwakeningOverlay`), over the dungeon's
/// own path. Everything fits without scrolling; on a short phone the item shrinks
/// with the stage's illustration ratio.
///
/// The card is the dungeon family; its tier is the boss's level, lifted by
/// the best drop (`RewardCardTier`). The level-up modal waits until the XP line
/// has played out.
struct DungeonVictoryView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    let vm: DungeonRoomViewModel
    /// Over a living world: his room shows behind the card, and the button goes
    /// on there instead of closing the screen.
    var onward: Onward? = nil

    struct Onward {
        /// "Move on"
        let title: String
        let action: () -> Void
    }

    /// The hero's bag: the drop is already in it, and what is worn is compared
    /// and swapped there. The same view model as the Hero screen.
    @State private var bag: InventoryViewModel?
    /// Drops the bag has shown: missing from it later, they were sold or stored.
    @State private var seenInBag: Set<String> = []
    /// EQUIP is on its way to the server.
    @State private var equipSent = false
    @State private var hasPlayedSting = false
    @State private var contentShown = false
    @State private var levelUpDelivered = false
    /// The pre-fight snapshot → the hero as `applyVictory` left them. Read once
    /// on appear, so the background reload cannot move it.
    @State private var xpLevel: RewardCellLevel?

    // MARK: Derived

    private var bosses: [BossInfo] { vm.dungeon?.bosses ?? [] }

    /// The boss that just fell — fights only ever go against the current
    /// boss, so it is the last one counted as defeated.
    private var defeatedBoss: BossInfo? {
        bosses[safe: vm.defeatedCount - 1] ?? vm.selectedBoss
    }

    private var isTraining: Bool {
        vm.dungeon?.id.contains("training") ?? false
    }

    private var stars: [StarCondition] {
        let hp = vm.hpFractionAfterBattle ?? 1.0
        return [
            StarCondition(label: "Win", earned: true, spoken: "Win the fight: earned"),
            StarCondition(label: "50%+ HP", earned: hp >= 0.5,
                          spoken: "Keep half your HP: \(hp >= 0.5 ? "earned" : "missed")"),
            StarCondition(label: "75%+ HP", earned: hp >= 0.75,
                          spoken: "Keep three quarters of your HP: \(hp >= 0.75 ? "earned" : "missed")")
        ]
    }

    // MARK: The drop

    /// The best drop first; the rest go in a row of small tiles.
    private var drops: [CombatLootItem] {
        vm.victoryItems.sorted { rarity(of: $0).tier > rarity(of: $1).tier }
    }

    private func rarity(of drop: CombatLootItem) -> ItemRarity {
        drop.rarity.flatMap(ItemRarity.init(rawValue:)) ?? .common
    }

    /// The drop as it lies in the bag (its real stats, durability, whether it is
    /// worn); before the bag loads, as the fight reported it. nil for a shard.
    private func item(of drop: CombatLootItem) -> Item? {
        bagItem(of: drop) ?? drop.asItem
    }

    private func bagItem(of drop: CombatLootItem) -> Item? {
        guard let id = drop.id else { return nil }
        return bag?.items.first { $0.id == id }
    }

    /// Sold or stored from the item's card: still shown as won, but not to act on.
    private func isGone(_ drop: CombatLootItem) -> Bool {
        guard let id = drop.id else { return false }
        return seenInBag.contains(id) && bagItem(of: drop) == nil
    }

    /// What the hero wears in the drop's slot; nil for an empty slot.
    private func worn(against item: Item) -> Item? {
        bag?.equippedItemInSlot(for: item)
    }

    /// EQUIP is offered for a piece the hero can wear that beats the worn one.
    private var equipOffer: Item? {
        guard let drop = drops.first, !isGone(drop), let item = self.item(of: drop),
              let bag, item.itemType != .consumable, item.isEquipped != true, !equipSent else { return nil }
        return bag.canEquip(item) && isBetter(item) ? item : nil
    }

    private func isBetter(_ item: Item) -> Bool {
        guard bag != nil, item.itemType != .consumable, item.isEquipped != true else { return false }
        return item.totalPower > (worn(against: item)?.totalPower ?? 0)
    }

    private func equip(_ item: Item) {
        guard let bag else { return }
        HapticManager.medium()
        SFXManager.shared.play(.armorClink)
        equipSent = true
        Task {
            await bag.equip(item)
            // Refused: the service said why, the button comes back.
            equipSent = false
        }
    }

    private func open(_ drop: CombatLootItem) {
        guard !isGone(drop), let item = self.item(of: drop) else { return }
        HapticManager.light()
        bag?.selectItem(item)
    }

    // MARK: Card

    /// The frame's metal: the fallen boss's level (the gold and XP when the boss
    /// is unknown), lifted by the best drop.
    private var cardTier: RewardCardTier {
        var readings: [RewardCardTier?] = [
            defeatedBoss.map { RewardCardTier(level: $0.level) }
                ?? RewardCardTier(gold: vm.victoryGold, xp: vm.victoryXP)
        ]
        for drop in drops {
            readings.append(RewardCardTier(rarity: rarity(of: drop)))
        }
        return RewardCardTier.best(readings)
    }

    /// The boss's pit, empty: the drop stands in it (`header`).
    private var cardArt: RewardCardArt {
        var art = RewardCardArt(subject: .none)
        if let pit = BossPit.asset(for: vm.dungeon?.id) {
            art.backdrop = pit
        } else if let trail = DungeonTrailConfig.config(for: vm.dungeon?.id)?.background, UIImage(named: trail) != nil {
            art.backdrop = trail
        }
        return art
    }

    // MARK: Body

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary
                .opacity(onward == nil ? 1 : 0.5)
                .ignoresSafeArea()

            RewardCardStage { width, artRatio in
                RewardCard(
                    family: .dungeon,
                    tier: cardTier,
                    art: cardArt,
                    width: width,
                    artRatio: artRatio,
                    header: {
                        header(artRatio: artRatio)
                            .padding(.top, -lift(width: width, artRatio: artRatio))
                    },
                    content: { cardContent },
                    actions: { buttons }
                )
            }
            .opacity(contentShown ? 1 : 0)
            .accessibilityHidden(bag?.showItemDetail == true)

            if let bag, bag.showItemDetail, let item = bag.selectedItem {
                itemSheet(item, bag: bag)
            }
        }
        .onAppear {
            captureXpLevel()
            if !hasPlayedSting {
                hasPlayedSting = true
                AudioManager.shared.playSting("victory-fanfare.mp3")
            }
            withAnimation(.easeOut(duration: MotionConstants.fast)) { contentShown = true }
            deferLevelUp()
        }
        .task {
            guard bag == nil, !vm.victoryItems.isEmpty else { return }
            let loading = InventoryViewModel(appState: appState)
            loading.items = appState.cachedInventory ?? []
            bag = loading
            await loading.loadInventory()
            let won = Set(vm.victoryItems.compactMap(\.id))
            seenInBag = won.intersection(loading.items.map(\.id))
        }
    }

    /// How far the header climbs over the illustration: up to just under the crest.
    private func lift(width: CGFloat, artRatio: CGFloat) -> CGFloat {
        let m = RewardCardFrameMetrics.of(.dungeon, cardTier)
        let art = width * (1 - m.insetL - m.insetR) * artRatio
        let crest = max(0, m.crestBottom - m.windowTop) * width
        return max(0, art - RewardCardLayout.titleOverlap - crest - LayoutConstants.spaceSM)
    }

    // MARK: Header: who fell, and what he dropped

    private func header(artRatio: CGFloat) -> some View {
        VStack(spacing: 0) {
            slainLine
            if let drop = drops.first {
                DropStage(
                    drop: drop,
                    item: item(of: drop),
                    better: !isGone(drop) && (item(of: drop).map(isBetter) ?? false),
                    neededLevel: neededLevel(for: item(of: drop)),
                    side: Self.itemSide(artRatio: artRatio),
                    onTap: { open(drop) }
                )
                .padding(.top, LayoutConstants.spaceMD)
                dropWords(drop)
                    .padding(.top, LayoutConstants.spaceSM)
            } else {
                noDrop
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The item's size follows the illustration steps of `RewardCardStage`.
    private static func itemSide(artRatio: CGFloat) -> CGFloat {
        if artRatio >= RewardCardLayout.artRatio { return 184 }
        return artRatio >= RewardCardLayout.compactArtRatio ? 148 : 112
    }

    private func neededLevel(for item: Item?) -> Int? {
        guard let item, let level = appState.currentCharacter?.gearLevel, item.itemLevel > level else { return nil }
        return item.itemLevel
    }

    private var slainLine: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(verdict)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(Array(stars.enumerated()), id: \.offset) { _, star in
                    Image(systemName: star.earned ? "star.fill" : "star")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(star.earned ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textTertiaryAA)
                }
            }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(verdict). \(stars.map { $0.spoken ?? $0.label }.joined(separator: ". "))"))
        .accessibilityAddTraits(.isHeader)
    }

    private var verdict: String {
        if vm.isDungeonComplete { return isTraining ? "Training complete!" : "Dungeon cleared!" }
        return defeatedBoss.map { "\($0.name) slain" } ?? "Victory!"
    }

    /// Name, kind, and what the piece changes.
    private func dropWords(_ drop: CombatLootItem) -> some View {
        let rarity = self.rarity(of: drop)
        let item = self.item(of: drop)
        let worn: Item? = item.flatMap { self.worn(against: $0) }
        return VStack(spacing: LayoutConstants.space2XS) {
            Text(item?.displayName ?? drop.displayName)
                .font(DarkFantasyTheme.title)
                .foregroundStyle(rarity == .common ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.rarityColor(for: rarity))
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 2)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(isGone(drop) ? "No longer in your bag" : kindLine(rarity: rarity, item: item, worn: worn))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if let item {
                DropStats(changes: DropStats.changes(of: item, over: worn))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func kindLine(rarity: ItemRarity, item: Item?, worn: Item?) -> String {
        guard let item else { return "Added to your shards" }
        let kind = "\(rarity.rawValue.capitalized) \(item.itemType.displayName.lowercased())"
        if item.isEquipped == true { return "\(kind) · equipped" }
        return worn.map { "\(kind) · vs \($0.displayName)" } ?? kind
    }

    /// Nothing fell: the win itself and the gold.
    private var noDrop: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            Text("Victory!")
                .font(DarkFantasyTheme.cinematicTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 2)
            if vm.victoryGold > 0 {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image("reward-gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                    Text("+\(vm.victoryGold)")
                        .font(DarkFantasyTheme.numeralHuge)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .monospacedDigit()
                }
                .background { DropRays(color: DarkFantasyTheme.goldBright).frame(width: 300, height: 300) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(vm.victoryGold) gold"))
            }
        }
        .padding(.top, LayoutConstants.spaceSM)
        .padding(.bottom, LayoutConstants.spaceMD)
    }

    // MARK: Content: the other drops, gold and XP

    private var cardContent: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if drops.count > 1 {
                otherDrops
            }
            // At the level cap XP goes nowhere; with the gold shown large the line is empty then.
            let gold = drops.isEmpty ? 0 : vm.victoryGold
            let xp = vm.preFightLevel >= Character.maxLevel ? 0 : vm.victoryXP
            if gold > 0 || xp > 0 {
                ForgedDivider(showsBoss: false, railHeight: 5)
                    .frame(height: 8)
                SpoilsLine(gold: gold, xp: xp, level: xpLevel)
            }
        }
    }

    private var otherDrops: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForEach(Array(drops.dropFirst().prefix(RewardCardLayout.lootPerRow).enumerated()), id: \.offset) { _, drop in
                DropTile(drop: drop, item: item(of: drop), side: 60) { open(drop) }
            }
        }
    }

    // MARK: Buttons

    /// One gold button, the next thing to do: EQUIP while the drop beats what is
    /// worn, then CONTINUE.
    private var buttons: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if let better = equipOffer {
                Button { equip(better) } label: { Text("Equip") }
                    .buttonStyle(.primary)
                    .accessibilityLabel(Text("Equip \(better.displayName)"))
                Button(action: leave) { Text(leaveLabel) }
                    .buttonStyle(.ghost)
            } else {
                Button(action: leave) { Text(leaveLabel) }
                    .buttonStyle(.primary)
            }
        }
    }

    private var leaveLabel: String { onward?.title ?? (vm.isDungeonComplete ? "Claim & Exit" : "Continue") }

    private func leave() {
        deliverLevelUpIfPending()
        if let onward {
            onward.action()
        } else if vm.isDungeonComplete {
            vm.dismissVictory()
        } else {
            // The next boss awakens when the card closes; its FIGHT NOW
            // goes straight into the intro.
            vm.proceedToNextBoss()
        }
    }

    // MARK: The item's own card

    /// The Hero screen's item card with all its actions; view only until the bag
    /// has the drop (there is nothing to act on yet).
    private func itemSheet(_ item: Item, bag: InventoryViewModel) -> some View {
        let char = appState.currentCharacter
        let inBag = bag.items.contains { $0.id == item.id }
        return ItemDetailSheet(
            item: item,
            comparedItem: bag.equippedItemInSlot(for: item),
            playerGems: char?.gems ?? 0,
            upgradeChances: cache.gameConfig?.upgradeChances ?? [100, 100, 100, 100, 100, 80, 60, 40, 25, 15],
            onEquip: { let _ = Task { await bag.equip(item) } },
            onUnequip: { let _ = Task { await bag.unequip(item) } },
            onSell: { let _ = Task { await bag.sell(item) } },
            onUse: {},
            onUpgrade: { protected in let _ = Task { await bag.upgrade(item, useProtection: protected) } },
            onRepair: { bag.repair(item) },
            onClose: {
                bag.showItemDetail = false
                bag.upgradeOutcome = nil
            },
            playerLevel: char?.gearLevel ?? 1,
            playerClass: char?.characterClass,
            viewMode: !inBag,
            onDeposit: item.isEquipped != true ? { let _ = Task { await bag.depositToStash(item) } } : nil,
            currentMaxHp: char?.maxHp,
            upgradeOutcome: bag.upgradeOutcome,
            isUpgrading: bag.isUpgrading,
            onUpgradeOutcomeSeen: { bag.upgradeOutcome = nil }
        )
    }

    // MARK: - XP and level up

    /// `applyVictory` credited the XP (one level wrapped) before this card opened.
    private func captureXpLevel() {
        guard xpLevel == nil, let char = appState.currentCharacter,
              vm.victoryXP > 0, vm.preFightLevel >= 1, char.level < Character.maxLevel else { return }
        xpLevel = RewardCellLevel(
            before: .init(level: vm.preFightLevel, xp: max(0, vm.preFightXP),
                          needed: Character.xpToNextLevel(vm.preFightLevel)),
            after: .init(level: char.level, xp: max(0, char.experience ?? 0),
                         needed: Character.xpToNextLevel(char.level))
        )
    }

    /// Show the level-up modal once.
    private func deliverLevelUpIfPending() {
        guard vm.victoryLeveledUp, !levelUpDelivered, let newLevel = vm.victoryNewLevel else { return }
        levelUpDelivered = true
        appState.triggerLevelUpModal(
            newLevel: newLevel,
            statPoints: vm.victoryStatPointsAwarded > 0 ? vm.victoryStatPointsAwarded : 3,
            passivePoints: vm.victoryPassivePointsAwarded
        )
    }

    /// After the XP line has played out, so the modal does not cover it (the same
    /// timing as the arena). A button tap before then delivers it early.
    private func deferLevelUp() {
        guard vm.victoryLeveledUp else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { deliverLevelUpIfPending() }
    }
}

// MARK: - The drop

/// The item large in its painted slot, on rays of its rarity.
private struct DropStage: View {
    let drop: CombatLootItem
    let item: Item?
    let better: Bool
    let neededLevel: Int?
    let side: CGFloat
    let onTap: () -> Void

    private var color: Color {
        let rarity = item?.rarity ?? drop.rarity.flatMap(ItemRarity.init(rawValue:)) ?? .common
        return rarity == .common ? DarkFantasyTheme.goldBright : DarkFantasyTheme.rarityColor(for: rarity)
    }

    var body: some View {
        DropTile(drop: drop, item: item, better: better, neededLevel: neededLevel, side: side, onTap: onTap)
            .background {
                DropRays(color: color)
                    .frame(width: side * 1.75, height: side * 1.75)
            }
    }
}

/// A drop in an item slot; a tap opens the item. A shard has nothing to open.
private struct DropTile: View {
    let drop: CombatLootItem
    let item: Item?
    var better = false
    var neededLevel: Int? = nil
    let side: CGFloat
    let onTap: () -> Void

    var body: some View {
        tile
            .frame(width: side, height: side)
            .allowsHitTesting(item != nil)
            .accessibilityLabel(Text(item?.displayName ?? drop.displayName))
            .accessibilityHint(Text(item == nil ? "" : "Opens the item"))
    }

    @ViewBuilder
    private var tile: some View {
        if let item {
            ItemCardView(item: item, context: .loot, onTap: onTap)
                .betterMark(better)
                .needsLevel(neededLevel)
        } else {
            let type = drop.itemType ?? "shard"
            ItemCardView(
                rarity: drop.rarity.flatMap(ItemRarity.init(rawValue:)) ?? .common,
                imageKey: drop.imageKey,
                imageUrl: drop.imageUrl,
                fallbackIcon: "shippingbox",
                systemIcon: LootDetailView.consumableSFIcon(for: nil, type: type),
                systemIconColor: LootDetailView.consumableSFColor(for: nil, type: type),
                context: .loot,
                onTap: onTap
            )
        }
    }
}

/// Still light behind a drop: twelve rays and a soft glow, fading outward.
private struct DropRays: View {
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2
            var rays = Path()
            for i in 0..<12 {
                let angle = Double(i) / 12 * 2 * Double.pi
                let half = 0.1
                rays.move(to: centre)
                for a in [angle - half, angle + half] {
                    rays.addLine(to: CGPoint(x: centre.x + CGFloat(cos(a)) * radius,
                                             y: centre.y + CGFloat(sin(a)) * radius))
                }
                rays.closeSubpath()
            }
            let light = GraphicsContext.Shading.radialGradient(
                Gradient(colors: [color.opacity(0.6), color.opacity(0)]),
                center: centre, startRadius: 0, endRadius: radius
            )
            ctx.fill(rays, with: light)
            ctx.fill(Path(ellipseIn: CGRect(origin: .zero, size: size)), with: light)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What the drop changes: "+13 VIT  +8 END  −1 WIS", the biggest three.
private struct DropStats: View {
    struct Change: Identifiable {
        let id: String
        let amount: Int
    }

    let changes: [Change]

    /// Against the worn piece; on its own over an empty slot or once it is worn.
    static func changes(of item: Item, over worn: Item?) -> [Change] {
        let new = item.effectiveStats
        let old = worn?.effectiveStats ?? [:]
        let all = Set(new.keys).union(old.keys).map { Change(id: $0, amount: (new[$0] ?? 0) - (old[$0] ?? 0)) }
        let changed = all.filter { $0.amount != 0 }
            .sorted { abs($0.amount) != abs($1.amount) ? abs($0.amount) > abs($1.amount) : $0.id < $1.id }
        return Array(changed.prefix(3))
    }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMD) {
            ForEach(changes) { change in
                Text("\(change.amount > 0 ? "+" : "−")\(abs(change.amount)) \(label(change.id))")
                    .font(DarkFantasyTheme.numeral)
                    .foregroundStyle(change.amount > 0 ? DarkFantasyTheme.success : DarkFantasyTheme.danger)
                    .monospacedDigit()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func label(_ key: String) -> String {
        key.count <= 3 ? key.uppercased() : (Item.statLabels[key] ?? key.capitalized)
    }
}

// MARK: - Gold and XP

/// Gold and XP on one quiet line, the level bar filling as the XP counts up.
private struct SpoilsLine: View {
    /// 0 hides it (it is already shown large).
    let gold: Int
    let xp: Int
    let level: RewardCellLevel?

    /// How much has counted up, 0…1.
    @State private var progress: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if gold > 0 {
                amount(gold, icon: "reward-gold", color: DarkFantasyTheme.goldBright)
                    .fixedSize()
                if xp > 0 { Spacer(minLength: 0) }
            }
            if xp > 0 {
                amount(xp, icon: "reward-xp", color: DarkFantasyTheme.xpRing)
                    .fixedSize()
                if let bar = level?.bar(at: progress) {
                    levelBar(bar)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: LayoutConstants.iconXL)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
        .task { await count() }
    }

    private func amount(_ value: Int, icon: String, color: Color) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
            Text("+\(Int((Double(value) * progress).rounded()))")
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }

    private func levelBar(_ bar: RewardCellLevel.Bar) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text("\(bar.level)")
                .foregroundStyle(DarkFantasyTheme.textPrimary)
            GeometryReader { geo in
                let had = geo.size.width * bar.fraction(of: bar.from)
                let now = geo.size.width * bar.fraction(of: bar.xp)
                ZStack(alignment: .leading) {
                    Capsule().fill(DarkFantasyTheme.xpRingTrack)
                    Rectangle()
                        .fill(DarkFantasyTheme.xpRing.opacity(0.45))
                        .frame(width: had)
                    Rectangle()
                        .fill(DarkFantasyTheme.xpGradient)
                        .overlay(BarFillHighlight(cornerRadius: LayoutConstants.radiusXS))
                        .frame(width: max(0, now - had))
                        .offset(x: had)
                }
                .clipShape(Capsule())
                .frame(height: 6)
                .frame(maxHeight: .infinity)
            }
            .frame(minWidth: 32)
            Text(bar.spilled ? "LEVEL UP" : "\(bar.level + 1)")
                .foregroundStyle(bar.spilled ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                .fixedSize()
        }
        .font(DarkFantasyTheme.body)
        .monospacedDigit()
    }

    private var spoken: String {
        var parts: [String] = []
        if gold > 0 { parts.append("\(gold) gold") }
        if xp > 0 { parts.append("\(xp) XP") }
        if let level {
            parts.append(level.levelsUp ? "level up to \(level.after.level)"
                                        : "level \(level.after.level), \(level.after.xp) of \(level.after.needed)")
        }
        return parts.joined(separator: ", ")
    }

    /// Counted in steps: the dungeon screen runs without implicit animations.
    private func count() async {
        guard progress == 0 else { return }
        if reduceMotion { progress = 1; return }
        try? await Task.sleep(for: .seconds(0.5))
        let steps = 30
        for step in 1...steps {
            guard !Task.isCancelled else { return }
            progress = 1 - pow(1 - Double(step) / Double(steps), 3)
            try? await Task.sleep(for: .seconds(MotionConstants.tickUpDuration / Double(steps)))
        }
    }
}

// MARK: - Safe Array Access

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
