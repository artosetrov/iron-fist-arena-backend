import SwiftUI

/// Forge Stage, step 1 — origin: race and gender. The look picker lives on the
/// portrait itself (see `OnboardingDetailView.heroStage`), so this panel only
/// answers "what does this origin give me?" and "male or female?".
///
/// QA 2026-12-16: the arrows used to flank the MALE/FEMALE toggle while they
/// actually cycled looks, and the origin bonus chips never said what a stat does.
/// 2026-12-29: the bonus table became medals hung on the card (`ForgeMedalRow`).
struct ForgeOriginPanel: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ForgeMedalRow(medals: ForgeMedal.gifts(vm.originBonuses))

            HStack(spacing: LayoutConstants.spaceSM) {
                ForEach(CharacterOrigin.allCases) { origin in
                    ForgeChoiceTile(
                        asset: origin.iconAsset,
                        title: origin.displayName,
                        isSelected: vm.selectedOrigin == origin,
                        accent: DarkFantasyTheme.gold,
                        height: 58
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
                Text(tr("Next: Class", "Дальше: класс"))
            }
            .buttonStyle(.primary(enabled: vm.canProceed))
            .disabled(!vm.canProceed)
        }
        // The medals hang on the card's lower rail.
        .padding(.top, -ForgeMedalRow.hang)
    }

    // MARK: - Gender

    /// The kit's switcher: a gold plate sliding in the outline trough.
    private var genderToggle: some View {
        TabSwitcher(tabs: [tr("MALE", "МУЖЧИНА"), tr("FEMALE", "ЖЕНЩИНА")], selectedIndex: genderIndex)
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

// MARK: - Medals

/// One thing a choice gives: a stat raised or lowered, or how hard the class is
/// to play.
struct ForgeMedal: Identifiable, Equatable {
    enum Kind: Equatable {
        /// "+3" on the gold seal, "−1" on the red one.
        case stat(Int)
        /// One to three red studs lit.
        case effort(Int)
    }

    let id: String
    /// The painted sign on the plate.
    let icon: String
    let name: String
    /// What a point of the stat buys ("Attack power").
    let effect: String?
    let kind: Kind

    /// A choice's bonuses, the largest first; what it takes away comes last.
    static func gifts(_ bonuses: [StatBonus]) -> [ForgeMedal] {
        bonuses.enumerated()
            .sorted { ($0.element.value, -$0.offset) > ($1.element.value, -$1.offset) }
            .map { _, bonus in
                let stat = ForgeStat.type(bonus.key)
                return ForgeMedal(id: bonus.key, icon: stat?.iconAsset ?? "icon-xp", name: bonus.label,
                                  effect: stat?.shortEffect, kind: .stat(bonus.value))
            }
    }

    var spoken: String {
        switch kind {
        case .stat(let value):
            let change = value > 0 ? tr("plus \(value)", "плюс \(value)") : tr("minus \(abs(value))", "минус \(abs(value))")
            return [name, change, effect].compactMap { $0 }.joined(separator: ", ")
        case .effort(let level):
            return tr("\(name), \(level) of \(ForgeMedalRow.effortSteps)", "\(name), \(level) из \(ForgeMedalRow.effortSteps)")
        }
    }
}

/// What a choice gives, hung on the card's lower rail (2026-12-29, Art on the
/// table that stood under the card: "не совсем нравится экран со статами";
/// canvas "Создание героя: крупная карта и статы"). A round iron plate with the
/// stat's painted sign, the number on a wax seal, the stat's name and what it
/// buys. No panel behind them: they stand on the scene, like the tiles.
struct ForgeMedalRow: View {
    let medals: [ForgeMedal]

    /// The plate's side.
    static let plate: CGFloat = 56
    /// How far the row climbs onto the card: half a plate, less the clear
    /// margin the card's art has under its frame.
    static let hang: CGFloat = 26
    /// A class is easy, takes practice or is hard to master.
    static let effortSteps = 3

    var body: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            ForEach(medals) { medal in
                ForgeMedalView(medal: medal)
                    .frame(maxWidth: 118)
            }
        }
        // Its own height, whatever the screen offers: the stack above deals the
        // spare height out in equal shares, and lines that may shrink to fit a
        // width shrank to fit that share (the class step, 2026-12-29).
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .animation(MotionConstants.snappy, value: medals)
    }
}

private struct ForgeMedalView: View {
    let medal: ForgeMedal

    var body: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            plate
            VStack(spacing: 0) {
                Text(medal.name)
                    .font(DarkFantasyTheme.forgeMedalName)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
                second
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(medal.spoken)
    }

    private var plate: some View {
        ZStack {
            ForgedIconPlate(kind: .round)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 5, y: 3)
            Image(decorative: medal.icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 40, height: 40)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 2, y: 1)
        }
        .frame(width: ForgeMedalRow.plate, height: ForgeMedalRow.plate)
        .overlay(alignment: .bottomTrailing) {
            if case .stat(let value) = medal.kind {
                seal(value)
                    .offset(x: 10, y: 8)
            }
        }
    }

    /// "+3" on the gold wax seal, a loss on the red one.
    private func seal(_ value: Int) -> some View {
        Text(value > 0 ? "+\(value)" : "−\(abs(value))")
            .font(DarkFantasyTheme.forgeMedalValue)
            .monospacedDigit()
            .foregroundStyle(value > 0 ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.textPrimary)
            .frame(width: 32, height: 32)
            .background {
                Image(decorative: value > 0 ? "hero-level-seal" : "item-level-seal-red")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 1)
            }
    }

    /// Under the name: what the stat buys, or the class's weight in studs.
    @ViewBuilder
    private var second: some View {
        switch medal.kind {
        case .stat:
            Text(medal.effect ?? "")
                .font(DarkFantasyTheme.statPlateEffect)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
        case .effort(let level):
            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(1...ForgeMedalRow.effortSteps, id: \.self) { step in
                    Image(decorative: "fk-stud")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 14, height: 14)
                        .saturation(step <= level ? 1 : 0)
                        .opacity(step <= level ? 1 : 0.5)
                }
            }
            // As tall as the stat medals' second line, so the row keeps one foot.
            .frame(height: 25)
        }
    }
}
