import SwiftUI

// MARK: - Under the tavern

/// The cellar of the tavern with the forty-second well, the fight with the Knot at its bottom
/// (the ordinary dice table) and the Knot's nest, searched by torch. A quest's place, reached
/// from Gretta (`FaceDoorQuest`): the server says which of the two the hero stands in.
struct FaceDoorCellarView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private enum Shard { case muzzle, nest }

    @State private var isOnScreen = false
    @State private var isFalling = false
    /// The hero went down to fight: his way back may bring the first half.
    @State private var wentDown = false
    @State private var card: Shard?
    @State private var ratSays = 0

    private var store: FaceDoorStore { .shared }
    private var hero: Character? { appState.currentCharacter }
    private var stage: FaceDoorQuest.Stage? { store.stage(of: hero) }
    private var isInNest: Bool { stage == .knotSlain || stage == .jawWhole }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if isInNest {
                KnotNestView(isLive: isOnScreen && card == nil, onHalf: { show(.nest) }, onDoor: toTheDoor)
                    .transition(.opacity)
            } else {
                well
            }
            if let card {
                FaceDoorShardCard(isFromNest: card == .nest) {
                    withAnimation(.easeOut(duration: MotionConstants.fast)) { self.card = nil }
                }
                .transition(.opacity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        // The bright stones of the cellar turned the clock black.
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton().steppedAside(card != nil)
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(isInNest ? language("The nest", "Гнездо") : language("The tavern cellar", "Погреб таверны"))
                    .font(language.sectionFont)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .subtleShadow()
            }
        }
        .onAppear {
            isOnScreen = true
            isFalling = false
            AmbientManager.shared.setZone(.dungeonDeep)
            Task { await comeBack() }
        }
        .onDisappear {
            isOnScreen = false
            // Into the fight: the table has its own.
            if !isFalling { AmbientManager.shared.setZone(.hub) }
        }
    }

    /// Where the quest stands now; back from a won fight, the half off the Knot's face first.
    private func comeBack() async {
        let before = stage
        await store.load(for: hero)
        guard stage == .knotSlain, wentDown || before == .taken else { return }
        wentDown = false
        show(.muzzle)
    }

    private func show(_ shard: Shard) {
        SFXManager.shared.play(.itemDrop)
        HapticManager.medium()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { card = shard }
    }

    /// The cellar gives its place to the door: Back from there leads to the tavern.
    private func toTheDoor() {
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        appState.mainPath.append(AppRoute.dungeonRush)
    }

    // MARK: The well

    private var well: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geo in
                Image("cellar-well")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    // The fall: the eye goes down the well, the light stays above.
                    .scaleEffect(isFalling && !reduceMotion ? 5 : 1, anchor: UnitPoint(x: 0.5, y: 0.64))
                    .brightness(isFalling ? -1 : 0)
                    .animation(.easeIn(duration: 1.3), value: isFalling)
                    .accessibilityHidden(true)
                Button(action: rat) { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .frame(width: geo.size.width * 0.24, height: geo.size.height * 0.1)
                    .offset(x: geo.size.width * 0.51, y: geo.size.height * 0.495)
                    .accessibilityLabel(language("A grey rat", "Серая крыса"))
                if ratSays > 0, !isFalling {
                    NPCRemark(name: nil, line: NPCLine(language("Eek", "Пи"), turn: ratSays), tail: .bottom(20))
                        .frame(width: 110)
                        .position(x: geo.size.width * 0.6, y: geo.size.height * 0.455)
                        .transition(.opacity)
                        .id(ratSays)
                }
            }
            .ignoresSafeArea()

            VStack(spacing: LayoutConstants.spaceSM) {
                Text(language("There are forty-one wells in the city. This is the forty-second.",
                              "Колодцев в городе сорок один. Этот сорок второй."))
                    .font(DarkFantasyTheme.npcRemark)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                QuestPlateButton(title: language("Go down the well", "Спуститься в колодец"), action: fall)
                    .disabled(isFalling || stage != .taken)
                    .opacity(stage == .taken ? 1 : 0.5)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, LayoutConstants.spaceMD)
            .padding(.top, LayoutConstants.space2XL)
            .background { TalkShade().ignoresSafeArea(edges: .bottom) }
            .opacity(isFalling ? 0 : 1)
        }
    }

    private func rat() {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        withAnimation(.easeOut(duration: MotionConstants.fast)) { ratSays += 1 }
    }

    private func fall() {
        guard let hero, !isFalling else { return }
        isFalling = true
        wentDown = true
        SFXManager.shared.play(.swingWhoosh)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.8))
            SFXManager.shared.play(.creatureGrowl)
            try? await Task.sleep(for: .seconds(0.55))
            // Left meanwhile: no fight opens behind him.
            guard isOnScreen else { return }
            appState.mainPath.append(AppRoute.interactiveBattle(
                characterId: hero.id,
                opponentId: KnotBoss.id,
                attackerMaxHp: hero.maxHp,
                defenderMaxHp: KnotBoss.info.hp,
                opponentType: .questBoss
            ))
        }
    }
}

// MARK: - A half of the jaw

struct FaceDoorShardCard: View {
    let isFromNest: Bool
    let onTake: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityDense)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            VStack(spacing: LayoutConstants.spaceMD) {
                Text(isFromNest ? language("The other half", "Вторая половина") : language("Half off its face", "Половина с морды"))
                    .font(language.titleFont)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .multilineTextAlignment(.center)
                Image(isFromNest ? "jaw-right" : "jaw-left")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 143)
                    .accessibilityHidden(true)
                Text(isFromNest ? language("It was slept on. The bone is still warm.", "На ней спали. Кость ещё тёплая.")
                                : language("The rope has snapped. The bone is still clacking.", "Верёвка порвана. Кость ещё клацает."))
                    .font(DarkFantasyTheme.npcRemark)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                QuestPlateButton(title: language("Take it", "Забрать"), isQuest: false) {
                    SFXManager.shared.play(.boneCrunch)
                    onTake()
                }
            }
            .padding(LayoutConstants.spaceLG)
            .background { ForgedPanel() }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
        .accessibilityAddTraits(.isModal)
    }
}
