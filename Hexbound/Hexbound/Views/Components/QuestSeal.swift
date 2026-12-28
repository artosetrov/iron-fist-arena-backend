import SwiftUI

// MARK: - The mark of a quest

/// Whatever moves a quest on wears this seal of wax with a face and burning eyes: the giver's
/// head, the question that is about it, the bubble while it is spoken of (Art, 2026-12-28:
/// "mark the quest talk apart from the ordinary"). One seal shows one next step. An ordinary
/// question never wears it; a quest's question already heard is an ordinary one.
///
/// One wax for all quests; the face pressed into it is the quest's own.
struct QuestSeal: View {
    var side: CGFloat = 36

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The eyes of the face, as parts of the picture.
    private static let eyes = [UnitPoint(x: 0.4, y: 0.435), UnitPoint(x: 0.635, y: 0.435)]

    var body: some View {
        Image("quest-seal")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: side, height: side)
            .overlay {
                if reduceMotion {
                    glow
                } else {
                    glow.phaseAnimator([0.55, 1.0]) { eyes, strength in
                        eyes.opacity(strength)
                    } animation: { _ in .easeInOut(duration: 0.9) }
                }
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: side * 0.08, y: side * 0.05)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var glow: some View {
        ZStack {
            ForEach(Self.eyes, id: \.self) { eye in
                Circle()
                    .fill(RadialGradient(colors: [DarkFantasyTheme.goldBright, DarkFantasyTheme.btnOrangeBright.opacity(0.7), .clear],
                                         center: .center, startRadius: 0, endRadius: side * 0.1))
                    .frame(width: side * 0.2, height: side * 0.2)
                    .position(x: side * eye.x, y: side * eye.y)
            }
        }
        .frame(width: side, height: side)
        .blendMode(.plusLighter)
    }
}

// MARK: - A quest's plate

/// A step of a quest to press: the crimson plate with the seal on it. `isQuest` off: the same
/// plate in gold, for what only takes a card away.
struct QuestPlateButton: View {
    let title: String
    var isQuest = true
    let action: () -> Void

    var body: some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTapHeavy)
            action()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                if isQuest { QuestSeal(side: 36) }
                Text(title)
                    .font(DarkFantasyTheme.npcChoice)
                    .foregroundStyle(isQuest ? DarkFantasyTheme.forgedInkCrimson : DarkFantasyTheme.textOnGold)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 30)
            .frame(maxWidth: .infinity)
            .frame(height: 64)
        }
        .buttonStyle(TalkChoiceStyle(family: isQuest ? .crimson : .gold))
    }
}

// MARK: - The quest is taken

/// The seal comes down under a painting of what the quest is about, and the quest is the
/// hero's. A tap or a moment closes it. Never on a bare dark (Art, 2026-12-28: "no background").
struct QuestTakenStamp: View {
    let quest: String
    /// The painting: its subject in the upper half, the seal takes the lower.
    let art: String
    let onClose: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDown = false
    @State private var isNamed = false
    @State private var isClosed = false

    var body: some View {
        ZStack {
            painting
            VStack(spacing: LayoutConstants.spaceSM) {
                Spacer()
                QuestSeal(side: 168)
                    .scaleEffect(isDown || reduceMotion ? 1 : 2.4)
                    .opacity(isDown ? 1 : 0)
                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(language("Quest taken", "Задание взято"))
                        .font(language.titleFont)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                    Text(quest)
                        .font(DarkFantasyTheme.npcChoice)
                        .foregroundStyle(DarkFantasyTheme.medallionParchment)
                }
                .multilineTextAlignment(.center)
                .opacity(isNamed ? 1 : 0)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, LayoutConstants.space2XL)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: close)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits([.isModal, .isButton])
        .accessibilityAction(.escape, close)
        .task {
            withAnimation(.easeIn(duration: 0.22)) { isDown = true }
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }
            // Never `.sealStamp`: that file is the victory trumpets.
            SFXManager.shared.play(.stampSlam)
            HapticManager.heavy()
            withAnimation(.easeOut(duration: MotionConstants.fast)) { isNamed = true }
            try? await Task.sleep(for: .milliseconds(260))
            SFXManager.shared.play(.waxStamp)
            // VoiceOver reads it and closes it itself.
            guard !UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(for: .seconds(1.9))
            if !Task.isCancelled { close() }
        }
    }

    private var painting: some View {
        GeometryReader { geo in
            Image(art)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height * 0.86)
                .clipped()
                .frame(height: geo.size.height, alignment: .top)
                .background(DarkFantasyTheme.bgAbyss)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.45), location: 0),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.1), location: 0.25),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.25), location: 0.5),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.92), location: 0.78),
                        .init(color: DarkFantasyTheme.bgAbyss, location: 0.86),
                    ], startPoint: .top, endPoint: .bottom)
                }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func close() {
        guard isDown, !isClosed else { return }
        isClosed = true
        onClose()
    }
}
