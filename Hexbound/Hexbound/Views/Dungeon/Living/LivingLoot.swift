import SwiftUI

// MARK: - What a slain boss left

/// He is dead. His own grave stands where he stood, a chest and a sack of gold
/// lie behind it, sometimes a crystal (2026-12-25, Art: "they open by a tap on
/// the thing itself, not on a button; and what if there are two items in the
/// chest"). The things are drawn and touched in the world's script; here is what
/// comes out of them. Everything is in the bag already, so nothing can be lost.
struct LivingLoot: View {
    let stage: LivingStage
    let vm: DungeonRoomViewModel
    let room: DungeonRoomLoot
    let name: String
    /// "Move on"
    let onwardTitle: String
    let top: CGFloat
    let bottom: CGFloat
    let onOnward: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How many of the opened things have shown what they held.
    @State private var shown = 0
    /// Items lying before the player, to be taken one by one.
    @State private var items: [CombatLootItem] = []
    @State private var gain: Gain?
    @State private var bag: InventoryViewModel?
    @State private var isLevelUpDelivered = false
    @State private var hasPlayedSting = false
    /// The things whose money is already on its way to the wallet.
    @State private var paid: Set<LivingStage.Thing> = []
    @State private var touchToken = UUID()

    /// Where the coins leave from: the finger on the thing, or the middle of the
    /// screen when it was opened without one (VoiceOver).
    private static let touchAnchor = "living-loot-touch"
    private static let middleAnchor = "living-loot-middle"

    private struct Gain: Equatable {
        let id = UUID()
        var gold = 0
        var gems = 0
    }

    // MARK: What lies where

    static func things(in room: DungeonRoomLoot?) -> [LivingStage.Thing] {
        guard let room else { return [] }
        return LivingStage.Thing.allCases.filter { thing in
            switch thing {
            case .grave: true
            case .chest: room.chest.gold > 0 || !(room.chest.items ?? []).isEmpty
            case .sack: room.sack != nil
            case .gem: room.gems > 0
            }
        }
    }

    private func pile(_ thing: LivingStage.Thing) -> DungeonRoomLoot.Pile? {
        switch thing {
        case .grave: room.grave
        case .chest: room.chest
        case .sack: room.sack
        case .gem: nil
        }
    }

    private var things: [LivingStage.Thing] { Self.things(in: room) }
    private var waiting: [LivingStage.Thing] { things.filter { !stage.opened.contains($0) } }
    // MARK: The wallet

    /// Gold and gems are credited the moment he falls; the wallet holds back what
    /// still lies here, so that it is seen coming in.
    private var waitingGold: Int {
        things.filter { !paid.contains($0) }.reduce(0) { $0 + (pile($1)?.gold ?? 0) }
    }

    private var waitingGems: Int { paid.contains(.gem) ? 0 : max(0, room.gems) }

    /// What is still hidden about this dungeon, to be found by torchlight.
    private var hidden: Int { vm.finds.compactMap { $0 }.count }

    private var wallet: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            if let hero = appState.currentCharacter {
                HeroPurse(
                    gold: max(0, hero.gold - waitingGold),
                    gems: max(0, (hero.gems ?? 0) - waitingGems),
                    isWallet: true
                )
            }
            if hidden > 0 {
                Text(tr("Hidden here: \(hidden)", "Здесь спрятано: \(hidden)"))
                    .font(DarkFantasyTheme.body.italic())
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .monospacedDigit()
                    .subtleShadow()
                    .accessibilityLabel("\(hidden) hidden \(hidden == 1 ? "thing" : "things") left in this dungeon")
            }
        }
        // Room above for the "+75" the wallet raises.
        .padding(.top, max(top, LayoutConstants.spaceMD) + LayoutConstants.spaceLG)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var isDone: Bool { waiting.isEmpty && shown >= things.count && items.isEmpty }

    // MARK: Body

    var body: some View {
        ZStack {
            Color.clear
                .frame(width: 1, height: 1)
                .flightAnchor(Self.middleAnchor)
            foot
            // Above the dimmed table of finds: the coins are still landing.
            wallet.zIndex(2)
            if let gain { gainView(gain) }
            if !items.isEmpty { table }
            if waiting.count > 0, items.isEmpty { voiceOver }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: stage.opened.count) { _, _ in reveal() }
        .onChange(of: isDone) { _, isDone in if isDone { deliverLevelUp(after: 0.9) } }
        .onDisappear { FlightAnchors.shared.forget(Self.touchAnchor, token: touchToken) }
        .onAppear {
            // Opened before this view came back: that money is already in.
            paid.formUnion(stage.opened)
            stage.lastTouch = nil
            guard !hasPlayedSting else { return }
            hasPlayedSting = true
            AudioManager.shared.playVictorySting()
            #if DEBUG
            LivingPreviewView.clearTable = { items = [] }
            #endif
        }
        .task {
            guard bag == nil, !vm.victoryItems.isEmpty else { return }
            let loading = InventoryViewModel(appState: appState)
            loading.items = appState.cachedInventory ?? []
            bag = loading
            await loading.loadInventory()
        }
    }

    private var foot: some View {
        VStack {
            Spacer(minLength: 0)
            VStack(spacing: LayoutConstants.spaceSM) {
                LivingName(text: name)
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(tr("Slain", "Убит")).foregroundStyle(DarkFantasyTheme.worldLine)
                    if vm.victoryXP > 0, vm.preFightLevel < Character.maxLevel {
                        Text(tr("+\(vm.victoryXP) XP", "+\(vm.victoryXP) опыта")).foregroundStyle(DarkFantasyTheme.xpRing).monospacedDigit()
                    }
                }
                .font(DarkFantasyTheme.numeral)
                .subtleShadow()
                if let note = vm.victoryXPNote, vm.victoryXP > 0, vm.preFightLevel < Character.maxLevel {
                    Text(note)
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                        .livingWords()
                }
                ZStack {
                    Text(hint)
                        .font(DarkFantasyTheme.body.italic())
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .livingWords()
                        .opacity(isDone ? 0 : 1)
                    if isDone {
                        Button(onwardTitle, action: leave)
                            .buttonStyle(.primary)
                            .transition(.opacity)
                    }
                }
                .frame(minHeight: LayoutConstants.buttonHeightLG)
            }
            .livingFoot(bottom: bottom, shade: 130)
        }
        .animation(.easeOut(duration: reduceMotion ? 0 : MotionConstants.normal), value: isDone)
    }

    /// "Tap the grave, the chest or the gold"
    private var hint: String {
        let names = waiting.map { thing in
            switch thing {
            case .grave: tr("the grave", "могилу")
            case .chest: tr("the chest", "сундук")
            case .sack: tr("the gold", "золото")
            case .gem: tr("the crystal", "кристалл")
            }
        }
        guard let last = names.last else { return "" }
        return tr("Tap ", "Нажми на ") + (names.count > 1 ? names.dropLast().joined(separator: ", ") + " or " : "") + last
    }

    /// The picture is hidden from VoiceOver: the same things as words.
    private var voiceOver: some View {
        VStack(spacing: 0) {
            ForEach(waiting, id: \.rawValue) { thing in
                Color.clear
                    .frame(width: 200, height: LayoutConstants.touchMin)
                    .accessibilityElement()
                    .accessibilityLabel(thing == .gem ? "Take the crystal" : thing == .sack ? "Take the gold" : "Open the \(thing.rawValue)")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { stage.take(thing) }
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: Opening

    private func reveal() {
        guard let thing = stage.opened.last else { return }
        if thing == .grave { HapticManager.heavy() } else { HapticManager.medium() }
        let pile = pile(thing)
        let finger = stage.lastTouch
        stage.lastTouch = nil
        if let finger {
            FlightAnchors.shared.report(Self.touchAnchor, token: touchToken,
                                        rect: CGRect(x: finger.x, y: finger.y, width: 1, height: 1))
        }
        let source = finger == nil ? Self.middleAnchor : Self.touchAnchor
        let found = Gain(gold: pile?.gold ?? 0, gems: thing == .gem ? room.gems : 0)
        Task { @MainActor in
            // The lid first, then what lay under it.
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 420))
            paid.insert(thing)
            if found.gold > 0 || found.gems > 0 { show(found, from: source) }
            withAnimation(.easeOut(duration: MotionConstants.normal)) {
                items += pile?.items ?? []
                shown += 1
            }
            if pile?.items?.isEmpty == false { SFXManager.shared.play(.itemDrop) }
        }
    }

    private func show(_ found: Gain, from source: String) {
        withAnimation(.easeOut(duration: MotionConstants.fast)) { gain = found }
        // The coins clink by themselves as they land in the wallet.
        appState.currencyFlights.gain(.gold, amount: found.gold, from: source)
        appState.currencyFlights.gain(.gems, amount: found.gems, from: source)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1500))
            if gain?.id == found.id { withAnimation(.easeIn(duration: MotionConstants.normal)) { gain = nil } }
        }
    }

    private func gainView(_ gain: Gain) -> some View {
        HStack(spacing: LayoutConstants.spaceMD) {
            if gain.gold > 0 { amount(gain.gold, icon: "reward-gold", ink: DarkFantasyTheme.goldBright) }
            if gain.gems > 0 { amount(gain.gems, icon: "icon-gems", ink: DarkFantasyTheme.worldInk) }
        }
        .padding(.top, 200)
        .frame(maxHeight: .infinity, alignment: .top)
        .id(gain.id)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
        .allowsHitTesting(false)
        .zIndex(2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(gain.gems > 0 ? "\(gain.gems) gem" : "\(gain.gold) gold")
    }

    private func amount(_ value: Int, icon: String, ink: Color) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(icon).resizable().scaledToFit().frame(width: LayoutConstants.icon2XL, height: LayoutConstants.icon2XL)
            Text("+\(value)").font(DarkFantasyTheme.numeralHuge).foregroundStyle(ink).monospacedDigit()
        }
        .shadow(color: DarkFantasyTheme.livingDark, radius: 1, y: 1)
        .shadow(color: DarkFantasyTheme.livingDark, radius: 8)
    }

    // MARK: Items, one or two

    private var table: some View {
        ZStack {
            DarkFantasyTheme.livingDark.opacity(DarkFantasyTheme.opacityDense)
                .contentShape(Rectangle())
                .accessibilityHidden(true)
            VStack(spacing: LayoutConstants.spaceLG) {
                HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                    ForEach(items, id: \.identifier) { drop in
                        LivingFind(drop: drop, bag: bag, isAlone: items.count == 1) { take(drop) }
                            .transition(.opacity)
                    }
                }
                Text(items.count > 1 ? tr("Tap each one to take it", "Нажми на каждое и забери") : tr("Tap it to take it", "Нажми и забери"))
                    .font(DarkFantasyTheme.body.italic())
                    .foregroundStyle(DarkFantasyTheme.worldInk)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
        .transition(.opacity)
        .zIndex(1)
    }

    private func take(_ drop: CombatLootItem) {
        HapticManager.light()
        SFXManager.shared.play(.uiRewardClaim)
        withAnimation(.easeOut(duration: MotionConstants.normal)) { items.removeAll { $0.identifier == drop.identifier } }
    }

    // MARK: Leaving

    private func leave() {
        deliverLevelUp(after: 0)
        onOnward()
    }

    private func deliverLevelUp(after seconds: Double) {
        guard vm.victoryLeveledUp, !isLevelUpDelivered, let level = vm.victoryNewLevel else { return }
        isLevelUpDelivered = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            appState.triggerLevelUpModal(
                newLevel: level,
                statPoints: vm.victoryStatPointsAwarded > 0 ? vm.victoryStatPointsAwarded : 3,
                passivePoints: vm.victoryPassivePointsAwarded
            )
        }
    }
}

// MARK: - One find

/// An item out of the grave or the chest: a tap takes it. Better than the worn
/// piece, it can be put on here and now.
private struct LivingFind: View {
    let drop: CombatLootItem
    let bag: InventoryViewModel?
    let isAlone: Bool
    let onTake: () -> Void

    @Environment(AppState.self) private var appState

    private var item: Item? { bag?.items.first { $0.id == drop.id } ?? drop.asItem }
    private var worn: Item? { item.flatMap { bag?.equippedItemInSlot(for: $0) } }
    private var rarity: ItemRarity { drop.rarity.flatMap(ItemRarity.init(rawValue:)) ?? .common }

    private var isBetter: Bool {
        guard let item, bag != nil, item.itemType != .consumable, item.isEquipped != true else { return false }
        let hero = appState.currentCharacter?.characterClass
        return item.power(for: hero) > (worn?.power(for: hero) ?? 0)
    }

    private var neededLevel: Int? {
        guard let item, let level = appState.currentCharacter?.gearLevel, item.itemLevel > level else { return nil }
        return item.itemLevel
    }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            DropStage(drop: drop, item: item, better: isBetter, neededLevel: neededLevel, side: isAlone ? 160 : 120, onTap: onTake)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            VStack(spacing: LayoutConstants.space2XS) {
                Text(item?.displayName ?? drop.displayName)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(rarity == .common ? DarkFantasyTheme.worldInk : DarkFantasyTheme.rarityColor(for: rarity))
                    .lineLimit(2, reservesSpace: !isAlone)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
                Text(item.map { "\(rarity.rawValue.capitalized) \($0.itemType.displayName.lowercased())" } ?? tr("Added to your shards", "Добавлено к осколкам"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let item { DropStats(changes: DropStats.changes(of: item, over: worn)) }
            }
            .shadow(color: DarkFantasyTheme.livingDark, radius: 4, y: 1)
            if let item, isBetter, let bag, bag.canEquip(item) {
                Button(tr("Equip", "Надеть")) {
                    SFXManager.shared.play(.armorClink)
                    Task { await bag.equip(item) }
                    onTake()
                }
                .buttonStyle(.compactPrimary)
                .accessibilityLabel("Equip \(item.displayName)")
            }
        }
        .frame(maxWidth: isAlone ? 300 : .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTake)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Take it", onTake)
    }
}

// MARK: - Its light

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
