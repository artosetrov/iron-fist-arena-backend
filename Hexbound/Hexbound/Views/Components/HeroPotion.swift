import SwiftUI

/// Where the hero's screen was opened from: the medallion on it leads back there.
enum HeroPlace: Equatable, Sendable {
    case city
    /// The open world.
    case map
    /// The card of a fight just ended, with its reward still on it.
    case fight

    /// On the plate under the medallion.
    var name: String {
        switch self {
        case .city: tr("City", "Город")
        case .map: tr("Map", "Карта")
        case .fight: tr("Fight", "В бой")
        }
    }

    var spokenName: String {
        switch self {
        case .city: "city"
        case .map: "map"
        case .fight: "fight"
        }
    }

    var art: String {
        switch self {
        case .city: "icon-city"
        case .map: "hud-circle-map"
        case .fight: "building-arena"
        }
    }
}

extension AppState {
    /// Opens the hero's screen and remembers where from. Anywhere but the open world
    /// the way back is the city (Art, 2026-12-27).
    /// `tab`: the one he opens on, once; nil is his things.
    func openHero(from place: HeroPlace = .city, tab: HeroTab? = nil) {
        heroPlace = place
        heroTabToOpen = tab
        mainPath.append(AppRoute.hero)
    }

    /// The medallion on the hero's screen.
    func leaveHero() {
        guard !mainPath.isEmpty else { return }
        switch heroPlace {
        case .map, .fight: mainPath.removeLast(1)
        case .city: mainPath = NavigationPath()
        }
    }
}

/// Health potions out of the bag, from any screen with the hero's widget.
@MainActor
enum HeroPotion {
    private static func isHealth(_ item: Item) -> Bool {
        item.consumableType?.contains("health_potion") == true && (item.quantity ?? 1) > 0
    }

    static func count(in bag: [Item]?) -> Int {
        (bag ?? []).filter(isHealth).reduce(0) { $0 + ($1.quantity ?? 1) }
    }

    /// The smallest one that heals him whole, else the strongest he has.
    static func best(in bag: [Item], missing: Int, maxHp: Int) -> Item? {
        let sorted = bag.filter(isHealth).sorted {
            InventoryService.estimatedHpRestore(consumableType: $0.consumableType, maxHp: maxHp)
                < InventoryService.estimatedHpRestore(consumableType: $1.consumableType, maxHp: maxHp)
        }
        return sorted.first {
            InventoryService.estimatedHpRestore(consumableType: $0.consumableType, maxHp: maxHp) >= missing
        } ?? sorted.last
    }

    /// The bar grows at once; the server corrects it, and gives both back if it says no.
    static func drink(_ appState: AppState) {
        guard let bag = appState.cachedInventory, let hero = appState.currentCharacter,
              hero.currentHp < hero.maxHp,
              let potion = best(in: bag, missing: hero.maxHp - hero.currentHp, maxHp: hero.maxHp) else { return }

        appState.cachedInventory = bag.compactMap { item in
            guard item.id == potion.id else { return item }
            let left = (item.quantity ?? 1) - 1
            guard left > 0 else { return nil }
            var updated = item
            updated.quantity = left
            return updated
        }
        let restored = InventoryService.estimatedHpRestore(consumableType: potion.consumableType, maxHp: hero.maxHp)
        appState.currentCharacter?.currentHp = min(hero.maxHp, hero.currentHp + restored)
        HapticManager.success()
        SFXManager.shared.play(.potionUse)

        Task {
            let isDrunk = await InventoryService(appState: appState)
                .useItem(inventoryId: potion.id, consumableType: potion.consumableType)
            guard !isDrunk, appState.currentCharacter?.id == hero.id else { return }
            // Only the potion goes back: he may have changed his gear meanwhile.
            var bag = appState.cachedInventory ?? []
            if let index = bag.firstIndex(where: { $0.id == potion.id }) {
                bag[index].quantity = (bag[index].quantity ?? 0) + 1
            } else {
                var last = potion
                last.quantity = 1
                bag.append(last)
            }
            appState.cachedInventory = bag
            appState.currentCharacter?.currentHp = hero.currentHp
        }
    }
}

/// The flask at the end of the HP bar, with how many are left.
struct HeroPotionButton: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(decorative: "health_potion_medium")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 42, height: 42)
        }
        .buttonStyle(.forgedIcon(.round, size: LayoutConstants.touchMin))
        .overlay(alignment: .bottomTrailing) {
            Text("\(count)")
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(DarkFantasyTheme.hpBarText)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, x: 1, y: 1)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                .offset(x: 2, y: 4)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityLabel("Drink a health potion")
        .accessibilityValue("\(count) left")
    }
}
