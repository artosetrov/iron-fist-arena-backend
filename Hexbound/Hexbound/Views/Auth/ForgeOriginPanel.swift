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
                Text("Next: Class")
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
                Text("Origin Bonus")
                    .font(DarkFantasyTheme.heroRibbonName)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Spacer()
                Text("to starting stats")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }
            ForgedDivider()

            ForEach(vm.originBonuses) { bonus in
                ForgeBonusRow(bonus: bonus)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .forgedPanel(small: true)
        .animation(MotionConstants.snappy, value: vm.originBonuses)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Origin bonuses")
    }

    // MARK: - Gender

    /// The kit's switcher: a gold plate sliding in the outline trough.
    private var genderToggle: some View {
        TabSwitcher(tabs: ["MALE", "FEMALE"], selectedIndex: genderIndex)
    }

    private var genderIndex: Binding<Int> {
        Binding(
            get: { vm.selectedGender == .female ? 1 : 0 },
            set: { index in
                withAnimation(MotionConstants.smooth) { vm.selectGender(index == 1 ? .female : .male) }
            }
        )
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
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
