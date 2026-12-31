import SwiftUI

/// Banner shown on the Arena screen when the hero's HP is critically low (< 30%).
/// If the player has a health potion — offers to drink it immediately.
/// If no potions — directs to the shop (Potions tab).
struct LowHPPotionBanner: View {
    let character: Character
    let hasHealthPotion: Bool
    let onDrinkPotion: () -> Void
    let onGoToShop: () -> Void

    /// Show banner only when HP < 30%
    static func shouldShow(character: Character?) -> Bool {
        guard let char = character else { return false }
        return char.hpPercentage < 0.30 && char.currentHp > 0
    }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image("health_potion_small")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .frame(width: 44, height: 44)
                .background(ForgedIconPlate(kind: .iron))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Critical HP", "Здоровье на нуле"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.danger)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(hasHealthPotion
                     ? tr("Drink a potion before your next fight", "Выпей зелье перед следующим боем")
                     : tr("No potions left. The shop has more", "Зелий не осталось. В лавке есть ещё"))
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: LayoutConstants.spaceXS)

            Button {
                if hasHealthPotion {
                    onDrinkPotion()
                } else {
                    onGoToShop()
                }
            } label: {
                Text(hasHealthPotion ? tr("Heal", "Лечение") : "Shop")
                    .frame(minWidth: 60)
            }
            .buttonStyle(.compactPrimary)
        }
        .modifier(ForgedBannerStrip(tint: DarkFantasyTheme.danger))
    }
}
