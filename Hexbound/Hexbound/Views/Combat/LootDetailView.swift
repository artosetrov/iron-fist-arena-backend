import SwiftUI

/// Standalone loot screen — shown when navigating to AppRoute.loot directly.
/// Now uses the unified BattleResultCardView for consistent styling.
struct LootDetailView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedLootIndex: Int? = nil

    private var lootItems: [PendingLootItem] {
        appState.pendingLoot
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            BattleResultCardView(config: buildConfig())

            // Item Detail Modal
            if let index = selectedLootIndex, index < lootItems.count {
                lootDetailModal(lootItems[index])
            }
        }
        .navigationBarHidden(true)
    }

    // MARK: - Build Config

    private func buildConfig() -> BattleResultConfig {
        let items = lootItems.map { item -> LootItemDisplay in
            let rarity = ItemRarity(rawValue: item.rarityKey) ?? .common
            let rawType = item.resolvedTypeKey
            let type = ItemType(rawValue: rawType)

            return LootItemDisplay(
                name: item.displayTitle,
                rarityName: rarity.displayName,
                rarityColor: DarkFantasyTheme.rarityColor(for: rarity),
                imageKey: item.imageKey,
                imageUrl: item.imageUrl,
                sfIcon: Self.consumableSFIcon(for: item.consumableType, type: rawType),
                sfColor: Self.consumableSFColor(for: item.consumableType, type: rawType),
                fallbackIcon: type?.icon ?? (item.isShard ? GameIcon.shard : "shippingbox"),
                rarityTier: rarity.tier
            )
        }

        return BattleResultConfig(
            isVictory: true,
            title: lootItems.isEmpty ? tr("NO LOOT", "ДОБЫЧИ НЕТ") : tr("LOOT FOUND!", "ЕСТЬ ДОБЫЧА!"),
            subtitle: nil,
            illustrationImage: lootItems.isEmpty ? nil : "result-loot-found",
            goldReward: nil,
            xpReward: nil,
            ratingChange: nil,
            firstWinBonus: false,
            xpBarConfig: nil,
            dungeonProgress: nil,
            lootItems: items,
            onLootTap: { index in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedLootIndex = index
                }
            },
            buttons: [
                ResultButton(title: tr("Take All", "Забрать всё"), icon: nil, style: .primary) {
                    goBack()
                }
            ],
            // Dungeon Rush treasure ("VIEW LOOT"): the dungeon frame, its metal
            // set by the best drop, the best drop as the illustration.
            cardFamily: .dungeon
        )
    }

    // MARK: - Loot Detail Modal

    private func lootDetailModal(_ item: PendingLootItem) -> some View {
        SpoilsCard(loot: item) {
            withAnimation(MotionConstants.snappy) { selectedLootIndex = nil }
        }
    }

    // MARK: - Navigation

    private func goBack() {
        let currentSource = appState.combatResult?.source ?? "training"
        appState.combatData = nil
        appState.combatResult = nil
        if currentSource == "arena" || currentSource == "pvp" {
            let keepCount = min(1, appState.mainPath.count)
            let removals = appState.mainPath.count - keepCount
            if removals > 0 {
                appState.mainPath.removeLast(removals)
            }
        } else {
            appState.mainPath = NavigationPath()
        }
    }

    // MARK: - Consumable Icon Helpers

    static func consumableSFIcon(for consumableType: String?, type: String) -> String? {
        if type == "shard" { return GameIcon.shard }
        guard type == "consumable" else { return nil }
        let ct = consumableType ?? ""
        if ct.contains("gem_pack") { return "diamond.fill" }
        if ct.contains("health") { return "heart.fill" }
        if ct.contains("stamina") { return GameIcon.stamina }
        return "flask.fill"
    }

    static func consumableSFColor(for consumableType: String?, type: String) -> Color? {
        if type == "shard" { return DarkFantasyTheme.cyan }
        guard type == "consumable" else { return nil }
        let ct = consumableType ?? ""
        if ct.contains("gem_pack") { return DarkFantasyTheme.cyan }
        if ct.contains("health") { return DarkFantasyTheme.hpBlood }
        if ct.contains("stamina") { return DarkFantasyTheme.stamina }
        return DarkFantasyTheme.goldBright
    }
}
