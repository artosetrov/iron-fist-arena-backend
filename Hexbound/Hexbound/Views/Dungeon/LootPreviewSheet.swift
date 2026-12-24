import SwiftUI

/// Modal sheet showing loot item details when tapped from boss card
struct LootPreviewSheet: View {
    let loot: LootPreview
    let onClose: () -> Void

    private var rarityColor: Color {
        DarkFantasyTheme.rarityColor(for: loot.rarity)
    }

    var body: some View {
        ZStack {
            // Backdrop
            DarkFantasyTheme.bgModal
                .ignoresSafeArea()
                .onTapGesture { onClose() }

            VStack(spacing: 0) {
                // Header
                HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                    // Item image — unified ItemCardView
                    ItemCardView(loot: loot, context: .preview) { }
                        .frame(width: LayoutConstants.itemCardSize, height: LayoutConstants.itemCardSize)

                    // Info
                    VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                        Text(loot.name)
                            .font(DarkFantasyTheme.cardTitle)
                            .foregroundStyle(rarityColor)
                            .lineLimit(2)

                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text(loot.rarity.rawValue.capitalized)
                                .font(DarkFantasyTheme.body.weight(.semibold))
                                .foregroundStyle(rarityColor)
                                .padding(.horizontal, LayoutConstants.spaceXS)
                                .padding(.vertical, LayoutConstants.space2XS)
                                .background(
                                    Capsule().fill(rarityColor.opacity(0.15))
                                )
                                .overlay(
                                    Capsule().stroke(rarityColor.opacity(0.4), lineWidth: 1)
                                )
                        }

                        if let kind = kindLine {
                            Text(kind)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textSecondary)
                        }
                    }

                    Spacer(minLength: 0)

                    // Close button
                    Button { onClose() } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.closeButton)
                    .accessibilityLabel("Close loot preview")
                }
                .padding(LayoutConstants.cardPadding)

                // Divider
                Rectangle()
                    .fill(DarkFantasyTheme.borderSubtle)
                    .frame(height: 1)

                // Drop info section
                VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image("ui-dice")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 14, height: 14)
                        Text("Drop Info")
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                            .tracking(1.2)
                    }

                    HStack {
                        Text(loot.chance == nil ? "Amount" : "Drop chance")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                        Spacer()
                        Text(loot.chanceText ?? loot.detail)
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }

                    ForEach(statLines, id: \.name) { stat in
                        HStack {
                            Text(stat.name)
                                .foregroundStyle(DarkFantasyTheme.textSecondary)
                            Spacer()
                            Text("+\(stat.value)")
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                        }
                        .font(DarkFantasyTheme.body)
                    }
                }
                .padding(LayoutConstants.cardPadding)

                // Description
                if let blurb {
                    Rectangle()
                        .fill(DarkFantasyTheme.borderSubtle)
                        .frame(height: 1)

                    Text(blurb)
                        .font(DarkFantasyTheme.body.italic())
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(LayoutConstants.cardPadding)
                }
            }
            .background(
                RadialGlowBackground(
                    baseColor: DarkFantasyTheme.bgSecondary,
                    glowColor: DarkFantasyTheme.bgTertiary,
                    glowIntensity: 0.4,
                    cornerRadius: LayoutConstants.modalRadius
                )
            )
            .surfaceLighting(cornerRadius: LayoutConstants.modalRadius, topHighlight: 0.08, bottomShadow: 0.14)
            .innerBorder(cornerRadius: LayoutConstants.modalRadius - 3, inset: 3, color: rarityColor.opacity(0.12))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.modalRadius)
                    .stroke(rarityColor.opacity(0.5), lineWidth: 2)
            )
            .cornerBrackets(color: rarityColor.opacity(0.5), length: 18, thickness: 2.0)
            .cornerDiamonds(color: rarityColor.opacity(0.4), size: 6)
            .shadow(color: rarityColor.opacity(0.18), radius: 10, y: 0)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 32, y: 8)
            .padding(.horizontal, LayoutConstants.screenPadding)
            .frame(maxHeight: UIScreen.main.bounds.height * 0.75)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "Weapon · Level 6 · Rogue only"
    private var kindLine: String? {
        guard loot.isTrophy else { return nil }
        var parts = [loot.itemTypeRaw.capitalized]
        if let level = loot.level { parts.append("Level \(level)") }
        if let owner = loot.classRestriction { parts.append("\(owner.capitalized) only") }
        return parts.joined(separator: " · ")
    }

    private var statLines: [(name: String, value: Int)] {
        loot.stats
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .map { (Item.statLabels[$0.key] ?? $0.key.capitalized, $0.value) }
    }

    private var blurb: String? {
        loot.isRandomGear
            ? "Gear for your level and class. Luck raises the chance. When nothing suits you, a shard drops instead."
            : loot.blurb
    }
}
