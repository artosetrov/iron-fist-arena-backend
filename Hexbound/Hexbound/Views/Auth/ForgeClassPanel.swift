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
                        height: 64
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
                    Text(ForgeStat.name(vm.mainStatKey))
                        .foregroundStyle(accent)
                }
                // How hard the class is to play well — said in words, with
                // skulls for weight ("Easy / Medium / Hard" alone read as a
                // game difficulty setting, Art 2026-12-21).
                infoRow("To play") {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Text(Self.difficultyWords(cls))
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                        HStack(spacing: 2) {
                            ForEach(1...3, id: \.self) { i in
                                Image("rush-ui-combat-skull")
                                    .resizable().scaledToFit()
                                    .frame(width: 16, height: 16)
                                    .opacity(i <= Self.difficulty(cls) ? 1 : 0.25)
                                    .saturation(i <= Self.difficulty(cls) ? 1 : 0)
                            }
                        }
                    }
                    .accessibilityElement()
                    .accessibilityLabel(Self.difficultyWords(cls))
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
                Text("Choose \(cls.displayName)")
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

    static func difficultyWords(_ cls: CharacterClass) -> String {
        ["Easy to play", "Takes practice", "Hard to master"][difficulty(cls) - 1]
    }

    static func difficulty(_ cls: CharacterClass) -> Int {
        switch cls {
        case .warrior, .tank: 1
        case .rogue: 2
        case .mage: 3
        }
    }
}
