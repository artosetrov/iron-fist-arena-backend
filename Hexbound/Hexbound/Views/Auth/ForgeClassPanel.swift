import SwiftUI

/// Forge Stage, step 2 — class. The stage aura takes the class colour; the
/// medals are the server's class bonuses (real since 2026-10-16) and how hard
/// the class is to play.
///
/// 2026-12-29: the table (Playstyle / Scales with / To play) and the chips
/// under it are gone. What the class gives hangs on the card as medals
/// (`ForgeMedalRow`), how it fights is one line, every number is on the card's
/// back (`ForgeHeroSheet`).
struct ForgeClassPanel: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        let cls = vm.selectedClass ?? .warrior

        VStack(spacing: LayoutConstants.spaceSM) {
            ForgeMedalRow(medals: Self.medals(for: cls, bonuses: vm.classBonuses))

            Text(Self.playstyle(cls))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 22)
                .contentTransition(.opacity)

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

            Button {
                SFXManager.shared.play(.uiTap)
                vm.nextStep()
            } label: {
                Text(tr("Choose \(cls.displayName)", "Выбрать: \(cls.displayName)"))
            }
            .buttonStyle(.primary(enabled: vm.canProceed))
            .disabled(!vm.canProceed)
        }
        // The medals hang on the card's lower rail.
        .padding(.top, -ForgeMedalRow.hang)
    }

    /// What the class gives, then how hard it is to play well: said in words,
    /// with studs for weight ("Easy / Medium / Hard" alone read as a game
    /// difficulty setting, Art 2026-12-21).
    static func medals(for cls: CharacterClass, bonuses: [StatBonus]) -> [ForgeMedal] {
        ForgeMedal.gifts(bonuses) + [
            ForgeMedal(id: "effort", icon: "rush-ui-combat-skull", name: difficultyWords(cls),
                       effect: nil, kind: .effort(difficulty(cls))),
        ]
    }

    static func playstyle(_ cls: CharacterClass) -> String {
        switch cls {
        case .warrior: tr("Up close · hits hardest", "Вблизи · бьёт сильнее всех")
        case .rogue: tr("Fast · dodges and crits", "Быстрый · уклоны и криты")
        case .mage: tr("Spells · burst damage", "Заклинания · взрывной урон")
        case .tank: tr("Outlasts everyone", "Переживёт всех")
        }
    }

    static func difficultyWords(_ cls: CharacterClass) -> String {
        [tr("Easy to play", "Играть легко"), tr("Takes practice", "Нужна практика"), tr("Hard to master", "Трудно освоить")][difficulty(cls) - 1]
    }

    static func difficulty(_ cls: CharacterClass) -> Int {
        switch cls {
        case .warrior, .tank: 1
        case .rogue: 2
        case .mage: 3
        }
    }
}
