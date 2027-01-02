import SwiftUI

/// A nest falls out of a slain boss (Art, 2026-12-27, canvas board 10): it rises out of
/// what is left of him, spins, slams down on the board twice, the dice drop into it, and
/// his victim's story opens under it. Shown over the end of the fight; the way out of it
/// is one of its two buttons.
struct NestDropView: View {
    let nest: DiceNestWon
    let characterClass: CharacterClass
    /// He takes it (true) or leaves it in the bag for later.
    let onDone: (Bool) -> Void

    private enum Beat: Int { case dark, rise, board, nests, dice, card }

    @State private var beat = Beat.dark
    @State private var shake: CGFloat = 0
    /// One answer.
    @State private var isAnswered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rarity: ItemRarity { ItemRarity(rawValue: nest.rarity) ?? .rare }
    private var light: Color { DarkFantasyTheme.rarityColor(for: rarity) }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 2 * LayoutConstants.screenPadding, 400)
            ZStack {
                DarkFantasyTheme.bgAbyss.opacity(beat == .dark ? 0 : 0.93)
                    .ignoresSafeArea()

                if beat == .rise {
                    RadialGradient(colors: [light.opacity(0.75), light.opacity(0)], center: .center, startRadius: 0, endRadius: width * 0.5)
                        .frame(width: width, height: width)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                    DiceNestImage(key: nest.key, side: width * 0.62)
                        .shadow(color: light, radius: 18)
                        .modifier(NestSpin(isFlat: reduceMotion))
                        .transition(.opacity)
                }

                VStack(spacing: LayoutConstants.spaceLG) {
                    if beat.rawValue >= Beat.board.rawValue {
                        DiceForgedRibbon(text: tr("NEW DICE NEST", "НОВОЕ ГНЕЗДО ДЛЯ КОСТЕЙ"))
                            .transition(.opacity)
                        DiceNestBoard(nest: nest.key, characterClass: characterClass, width: width,
                                      showsNests: beat.rawValue >= Beat.nests.rawValue,
                                      showsDice: beat.rawValue >= Beat.dice.rawValue,
                                      isLive: beat == .card)
                            .offset(x: shake)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                    if beat == .card {
                        story
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .contentShape(Rectangle())
        // Nothing under it can be pressed; a tap hurries the show.
        .onTapGesture { if beat != .card { withAnimation(.easeOut(duration: 0.2)) { beat = .card } } }
        .task { await play() }
        .accessibilityAddTraits(.isModal)
    }

    private var story: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            ForgedTag(text: tr("TAKEN FROM \(nest.boss.uppercased())", "ВЗЯТО У: \(nest.boss.uppercased())"), ink: light, dot: light)
            Text(nest.name.tr)
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.itemCardTint(for: rarity))
            Text(nest.lore)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
            Text(nest.kill == 1 ? tr("On the first kill, at \(nest.chance)%.", "С первого убийства, шанс \(nest.chance)%.") : tr("On kill \(nest.kill), at \(nest.chance)%.", "С убийства №\(nest.kill), шанс \(nest.chance)%."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            HStack(spacing: LayoutConstants.spaceSM) {
                Button(tr("Later", "Позже")) { answer(false) }
                    .buttonStyle(.ghost)
                Button(tr("Lay It Down", "Постелить")) { answer(true) }
                    .buttonStyle(.primary)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(LayoutConstants.spaceLG)
        .frame(maxWidth: 400)
        .background(ForgedPanel())
    }

    private func answer(_ wears: Bool) {
        guard !isAnswered else { return }
        isAnswered = true
        onDone(wears)
    }

    private func play() async {
        guard !reduceMotion else {
            withAnimation(.easeOut(duration: 0.3)) { beat = .card }
            return
        }
        await step(.rise, after: 0.05, .easeOut(duration: 0.35))
        SFXManager.shared.play(.finaleBurst)
        await step(.board, after: 1.45, .spring(duration: 0.45, bounce: 0.2))
        await step(.nests, after: 0.5, .easeIn(duration: 0.3))
        guard await pause(0.28) else { return }
        SFXManager.shared.play(.hitPhysical)
        HapticManager.heavy()
        for x in [-7, 6, -4, 3, 0] as [CGFloat] {
            shake = x
            guard await pause(0.04) else { return }
        }
        await step(.dice, after: 0.35, .easeIn(duration: 0.25))
        guard await pause(0.24) else { return }
        SFXManager.shared.play(.diceHit)
        await step(.card, after: 0.45, .easeOut(duration: 0.25))
        HapticManager.success()
    }

    /// The next beat, unless a tap has jumped to the end.
    private func step(_ next: Beat, after seconds: Double, _ animation: Animation) async {
        guard await pause(seconds), beat.rawValue < next.rawValue else { return }
        withAnimation(animation) { beat = next }
    }

    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled && beat != .card
    }
}

/// Two turns on its way up.
private struct NestSpin: ViewModifier {
    let isFlat: Bool
    @State private var isUp = false

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(isUp || isFlat ? 720 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .scaleEffect(isUp || isFlat ? 1 : 0.15)
            .offset(y: isUp || isFlat ? -26 : 60)
            .onAppear { withAnimation(.timingCurve(0.2, 0.7, 0.3, 1, duration: 1.3)) { isUp = true } }
    }
}
