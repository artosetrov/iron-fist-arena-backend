import SwiftUI

/// Forge Stage, step 2 — class. The stage aura takes the class colour; the
/// bonus chips are the server's class bonuses (real since 2026-10-16).
struct ForgeClassPanel: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        let cls = vm.selectedClass ?? .warrior
        let accent = DarkFantasyTheme.classColor(for: cls)

        VStack(spacing: LayoutConstants.spaceMS) {
            Text(cls.mainAttributeDescription)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(minHeight: 22)

            HStack(spacing: LayoutConstants.spaceSM) {
                ForEach(CharacterClass.allCases) { option in
                    ForgeChoiceTile(
                        asset: option.iconAsset,
                        title: option.displayName,
                        isSelected: vm.selectedClass == option,
                        accent: DarkFantasyTheme.classColor(for: option),
                        height: 84
                    ) {
                        SFXManager.shared.play(.uiTap)
                        withAnimation(MotionConstants.smooth) { vm.selectedClass = option }
                    }
                }
            }

            VStack(spacing: LayoutConstants.spaceSM) {
                infoRow("Playstyle") {
                    Text(Self.playstyle(cls))
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                }
                infoRow("Scales with") {
                    Text(ForgeStat.name(vm.mainStatKey).uppercased())
                        .tracking(1)
                        .foregroundStyle(accent)
                }
                infoRow("Difficulty") {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        // Label first — three bars alone never said "3 of 3".
                        Text(["EASY", "MEDIUM", "HARD"][Self.difficulty(cls) - 1])
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .tracking(1)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                        ForgedProgressBar(fraction: Double(Self.difficulty(cls)) / 3, height: 12)
                            .frame(width: 64)
                    }
                    .accessibilityElement()
                    .accessibilityLabel(["Easy", "Medium", "Hard"][Self.difficulty(cls) - 1])
                }
                HStack(spacing: LayoutConstants.spaceSM) {
                    ForEach(vm.classBonuses) { bonus in
                        ForgeBonusChip(bonus: bonus)
                    }
                }
                .animation(MotionConstants.snappy, value: vm.classBonuses)
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceMS)
            .forgedPanel(small: true, glow: accent.opacity(0.25))

            Button {
                SFXManager.shared.play(.uiTap)
                vm.nextStep()
            } label: {
                Text("CHOOSE \(cls.displayName.uppercased())")
            }
            .buttonStyle(.primary(enabled: vm.canProceed))
            .disabled(!vm.canProceed)
        }
    }

    private func infoRow<Value: View>(_ title: String, @ViewBuilder value: () -> Value) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
            Spacer()
            value()
        }
        .font(DarkFantasyTheme.uiLabel)
        .accessibilityElement(children: .combine)
    }

    static func playstyle(_ cls: CharacterClass) -> String {
        switch cls {
        case .warrior: "Up close · hits hardest"
        case .rogue: "Fast · dodges and crits"
        case .mage: "Spells · burst damage"
        case .tank: "Outlasts everyone"
        }
    }

    static func difficulty(_ cls: CharacterClass) -> Int {
        switch cls {
        case .warrior, .tank: 1
        case .rogue: 2
        case .mage: 3
        }
    }
}
