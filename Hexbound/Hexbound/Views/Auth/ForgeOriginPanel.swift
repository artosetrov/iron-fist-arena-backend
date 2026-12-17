import SwiftUI

/// Forge Stage, step 1 — origin: race and gender. The look picker lives on the
/// portrait itself (see `OnboardingDetailView.heroStage`), so this panel only
/// answers "what does this origin give me?" and "male or female?".
///
/// QA 2026-12-16: the arrows used to flank the MALE/FEMALE toggle while they
/// actually cycled looks, and the origin bonus chips never said what a stat does.
struct ForgeOriginPanel: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            bonusCard

            HStack(spacing: LayoutConstants.spaceSM) {
                ForEach(CharacterOrigin.allCases) { origin in
                    ForgeChoiceTile(
                        asset: origin.iconAsset,
                        title: origin.displayName,
                        isSelected: vm.selectedOrigin == origin,
                        accent: DarkFantasyTheme.gold,
                        height: 76
                    ) {
                        SFXManager.shared.play(.uiTap)
                        withAnimation(MotionConstants.smooth) { vm.selectOrigin(origin) }
                    }
                }
            }

            genderToggle

            Button {
                SFXManager.shared.play(.uiTap)
                vm.nextStep()
            } label: {
                Text("NEXT: CLASS")
            }
            .buttonStyle(.primary(enabled: vm.canProceed))
            .disabled(!vm.canProceed)
        }
    }

    // MARK: - Bonus card

    /// "Endurance +2 · Armor" — every bonus says what it buys.
    private var bonusCard: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack {
                Text("ORIGIN BONUS")
                    .font(DarkFantasyTheme.caption.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.goldDim)
                Spacer()
                Text("added to your starting stats")
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }

            ForEach(vm.originBonuses) { bonus in
                ForgeBonusRow(bonus: bonus)
            }
        }
        .padding(LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.gold.opacity(0.06),
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.cardRadius
            )
        )
        .surfaceLighting(cornerRadius: LayoutConstants.cardRadius, topHighlight: 0.08, bottomShadow: 0.12)
        .innerBorder(cornerRadius: LayoutConstants.cardRadius - 2, inset: 2, color: DarkFantasyTheme.borderMedium.opacity(0.15))
        .cornerBrackets(color: DarkFantasyTheme.gold.opacity(0.35), length: 12, thickness: 1.5)
        .compositingGroup()
        .animation(MotionConstants.snappy, value: vm.originBonuses)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Origin bonuses")
    }

    // MARK: - Gender

    private var genderToggle: some View {
        HStack(spacing: 0) {
            genderSegment(.male, title: "Male")
            genderSegment(.female, title: "Female")
        }
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
    }

    private func genderSegment(_ gender: CharacterGender, title: String) -> some View {
        let selected = vm.selectedGender == gender
        return Button {
            SFXManager.shared.play(.uiToggle)
            withAnimation(MotionConstants.smooth) { vm.selectGender(gender) }
        } label: {
            Text(title.uppercased())
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(1)
                .foregroundStyle(selected ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: LayoutConstants.touchMin)
                .background(selected ? DarkFantasyTheme.gold : DarkFantasyTheme.bgSecondary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One origin/class bonus line: icon · name · +N · what it buys.
struct ForgeBonusRow: View {
    let bonus: StatBonus

    private var stat: StatType? { StatType.allCases.first { $0.apiKey == bonus.key } }

    var body: some View {
        let positive = bonus.value > 0
        HStack(spacing: LayoutConstants.spaceSM) {
            if let stat {
                Image(stat.iconAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
            }
            Text(bonus.label)
                .font(DarkFantasyTheme.uiLabel.weight(.semibold))
                .foregroundStyle(DarkFantasyTheme.textPrimary)
            Text(positive ? "+\(bonus.value)" : "−\(abs(bonus.value))")
                .font(DarkFantasyTheme.uiLabel.weight(.bold))
                .foregroundStyle(positive ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
            Spacer(minLength: LayoutConstants.spaceSM)
            if let stat {
                Text(stat.shortEffect)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
