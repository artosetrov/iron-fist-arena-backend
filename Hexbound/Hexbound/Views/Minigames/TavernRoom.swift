import SwiftUI

// MARK: - The rented room

/// The hero's room upstairs: painted for the size of his chest, the mannequin in its corner
/// dressed in the set of his level, a candle and the moon for light. The chest opens the chest,
/// the bed gives a dream, the mannequin tells of what it wears, the board shows the trophies.
struct TavernRoomView: View {
    let room: TavernRoom
    let set: TavernSet
    let life: TavernLife
    let isLive: Bool
    let onMannequin: () -> Void
    let onChest: () -> Void
    let onBed: () -> Void
    let onBoard: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.height / TavernArt.roomSize.height
            let width = TavernArt.roomSize.width * scale
            ScrollView(.horizontal, showsIndicators: false) {
                ZStack(alignment: .topLeading) {
                    Image(room.picture)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: width, height: geo.size.height)
                    Image(set.patch(tier: room.tier))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: room.patch.width * scale, height: room.patch.height * scale)
                        .offset(x: room.patch.minX * scale, y: room.patch.minY * scale)
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isLive)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate - life.epoch
                        let frame = life.frame(at: t, lighting: room.lighting, still: reduceMotion)
                        TavernLightLayer(lighting: room.lighting, artSize: TavernArt.roomSize, scale: scale, strength: frame.light)
                    }
                    spot(room.mannequin, scale, label: language("The mannequin", "Манекен"), action: onMannequin)
                    spot(room.chest, scale, label: language("Your chest", "Твой сундук"), action: onChest)
                    spot(room.bed, scale, label: language("The bed", "Кровать"), action: onBed)
                    if let board = room.board {
                        spot(board, scale, label: language("The trophy wall", "Стена трофеев"), action: onBoard)
                    }
                }
                .frame(width: width, height: geo.size.height, alignment: .topLeading)
            }
            .defaultScrollAnchor(.center)
            .scrollDisabled(width <= geo.size.width)
        }
        .ignoresSafeArea()
    }

    private func spot(_ box: CGRect, _ scale: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        Button {
            HapticManager.light()
            SFXManager.shared.play(.uiTap)
            action()
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: box.width * scale, height: box.height * scale)
        .offset(x: box.minX * scale, y: box.minY * scale)
        .accessibilityLabel(label)
    }
}

// MARK: - The trophy wall

/// The board over the bed: an empty hook for each keeper of the eleven trials, his trophy on it
/// once he is slain.
struct TavernTrophyWall: View {
    let slain: Set<Int>
    let onTrophy: (Int) -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        GeometryReader { geo in
            let room = CGSize(width: geo.size.width - 2 * LayoutConstants.screenPadding, height: geo.size.height - 230)
            let width = min(room.width, room.height * TavernArt.boardSize.width / TavernArt.boardSize.height)
            let scale = width / TavernArt.boardSize.width
            VStack(spacing: LayoutConstants.spaceMS) {
                Spacer(minLength: 110)
                ZStack(alignment: .topLeading) {
                    Image("tavern-trophy-board")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: width, height: TavernArt.boardSize.height * scale)
                    ForEach(TavernArt.plaques.indices, id: \.self) { index in
                        let plaque = TavernArt.plaques[index]
                        if slain.contains(index) {
                            Image("tavern-trophy-\(index + 1)")
                                .resizable()
                                .interpolation(.high)
                                .frame(width: plaque.width * scale, height: plaque.height * scale)
                                .offset(x: plaque.minX * scale, y: plaque.minY * scale)
                                .allowsHitTesting(false)
                        }
                        Button {
                            HapticManager.light()
                            SFXManager.shared.play(.uiTap)
                            onTrophy(index)
                        } label: {
                            Color.clear.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .frame(width: plaque.width * 0.76 * scale, height: plaque.height * 0.8 * scale)
                        .offset(x: (plaque.minX + plaque.width * 0.12) * scale, y: (plaque.minY + plaque.height * 0.1) * scale)
                        .accessibilityLabel(language.city(TavernKeeper.all[index].trophy))
                    }
                }
                .frame(width: width, height: TavernArt.boardSize.height * scale, alignment: .topLeading)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 16, y: 8)
                ForgedTag(text: language("Keepers slain: \(slain.count) of \(TavernKeeper.all.count)",
                                         "Хранителей убито: \(slain.count) из \(TavernKeeper.all.count)"),
                          ink: DarkFantasyTheme.goldBright, height: 30)
                Spacer(minLength: 40)
            }
            .frame(width: geo.size.width)
        }
        .background(DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityDense).ignoresSafeArea())
    }
}
