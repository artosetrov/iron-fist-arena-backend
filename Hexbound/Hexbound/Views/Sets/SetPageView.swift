import SwiftUI

// A Brood set on a page of its own: the whole suit on an empty air, what the pieces
// give, who holds them (Art, 2026-12-27: "show how the sets look, their rank, whom they
// fall from").

/// The suit: helmet, chest, belt and boots on nobody, the gloves and the weapon beside him.
struct SetFigure: View {
    let set: BroodSet
    let lit: Set<String>
    /// The suit alone, for a narrow shelf.
    var isDoll = false

    /// Centre and the longer side, on a 440 × 336 stage.
    private struct Place: Identifiable {
        let id: String
        let x: CGFloat
        let y: CGFloat
        let side: CGFloat
        var isBeside: Bool { id == "gloves" || id == "weapon" }
    }

    /// Bottom layer first.
    private static let places = [
        Place(id: "boots", x: 220, y: 284, side: 104), Place(id: "chest", x: 220, y: 166, side: 150),
        Place(id: "belt", x: 220, y: 232, side: 98), Place(id: "helmet", x: 220, y: 62, side: 116),
        Place(id: "gloves", x: 84, y: 206, side: 112), Place(id: "weapon", x: 354, y: 206, side: 140),
    ]
    static let stage = CGSize(width: 440, height: 336)
    private static let doll = CGSize(width: 168, height: 336)

    var body: some View {
        let size = isDoll ? Self.doll : Self.stage
        GeometryReader { geo in
            let k = min(geo.size.width / size.width, geo.size.height / size.height)
            let left = (geo.size.width - size.width * k) / 2
            let top = (geo.size.height - size.height * k) / 2
            let shift = (Self.stage.width - size.width) / 2
            ZStack(alignment: .topLeading) {
                ForEach(Self.places.filter { !isDoll || !$0.isBeside }) { place in
                    if let piece = set.pieces.first(where: { $0.slot == place.id }) {
                        Image(decorative: piece.imageKey)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: place.side * k, height: place.side * k)
                            .setPieceLight(lit.contains(piece.catalogId))
                            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 5 * k, y: 4 * k)
                            .position(x: left + (place.x - shift) * k, y: top + place.y * k)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The land of a rank behind a page, dark where the words are.
struct SetBackdrop: View {
    let rank: SetRank

    var body: some View {
        GeometryReader { geo in
            Image(rank.backdrop)
                .resizable()
                .scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                .clipped()
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: DarkFantasyTheme.bgAbyss.opacity(0.85), location: 0),
                            .init(color: DarkFantasyTheme.bgAbyss.opacity(0.3), location: 0.16),
                            .init(color: DarkFantasyTheme.bgAbyss.opacity(0.2), location: 0.36),
                            .init(color: DarkFantasyTheme.bgAbyss.opacity(0.94), location: 0.54),
                            .init(color: DarkFantasyTheme.bgAbyss, location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct SetPageView: View {
    let set: BroodSet
    /// The hero left for the map: whatever is open under the page closes too.
    var onLeave: () -> Void = {}

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var showsTale = false

    var body: some View {
        let owned = appState.ownedPieces(of: set)
        let have = SetProgress(set, having: owned)
        let worn = SetProgress(set, having: appState.wornCatalogIds)
        ZStack {
            SetBackdrop(rank: set.tier)
            VStack(spacing: LayoutConstants.spaceSM) {
                header
                ZStack(alignment: .topTrailing) {
                    SetFigure(set: set, lit: owned)
                        .frame(maxWidth: .infinity, maxHeight: SetFigure.stage.height)
                    Button {
                        showsTale = true
                    } label: {
                        ItemCardMark(sign: .picture("lore-book"), word: tr("Its Tale", "Её история"))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.scalePress)
                    .accessibilityLabel("Read the tale of \(set.name)")
                }
                .layoutPriority(-1)
                status(have: have, worn: worn)
                bonuses(worn)
                if set.beasts.isEmpty {
                    BeastRow(picture: "world-dragon-face", name: tr("Skargath", "Скаргат"), place: tr("His lair is still shut", "Его логово ещё закрыто"),
                             chance: nil, holds: "", isOpen: false)
                } else {
                    ForEach(set.beasts) { BeastRow($0) }
                }
                button(have)
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.bottom, LayoutConstants.spaceSM)
        }
        .fullScreenCover(isPresented: $showsTale) {
            ItemTaleView(catalogId: set.pieces.first { $0.slot == "chest" }?.catalogId ?? "").environment(appState)
        }
        .onAppear { SFXManager.shared.play(.uiOpen) }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceXS) {
            ItemLevelSeal(level: set.level, tooHigh: !set.unlocked)
            VStack(spacing: 0) {
                SetRankLine(set: set)
                Text(set.name)
                    .font(DarkFantasyTheme.itemCardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4, y: 2)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            ItemCardClose { dismiss() }
        }
        .padding(.top, LayoutConstants.spaceXS)
    }

    private func status(have: SetProgress, worn: SetProgress) -> some View {
        let text = !set.unlocked && have.total == 0 ? tr("Opens at Level \(set.level)", "Откроется на уровне \(set.level)")
            : worn.step > 0 || have.total == 0 ? tr("\(have.count) found, \(worn.total) worn", "Найдено: \(have.count), надето: \(worn.total)") : tr("\(have.count) found", "Найдено: \(have.count)")
        return Text(text)
            .font(DarkFantasyTheme.itemCardDelta)
            .foregroundStyle(have.isFull ? DarkFantasyTheme.textSuccess
                             : set.unlocked ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
    }

    /// Lit = working now, on the hero.
    private func bonuses(_ worn: SetProgress) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            bonus("2", tr("You hit \(set.strike)% harder", "Бьёшь на \(set.strike)% сильнее"), isOn: worn.total >= 2)
            bonus("4", tr("You take \(set.guardPercent)% less damage", "Получаешь на \(set.guardPercent)% меньше урона"), isOn: worn.total >= 4)
            bonus("5", set.five, isOn: worn.isFull)
            bonus("+1", tr("With its own weapon: \(set.kindred)", "Со своим оружием: \(set.kindred)"), isOn: worn.isFull && worn.hasWeapon)
        }
        .itemCardPlate(tint: set.tier.ink, inset: LayoutConstants.spaceMD)
    }

    private func bonus(_ count: String, _ text: String, isOn: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(count)
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(isOn ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.textSecondary)
                .frame(width: 32, height: 32)
                .background {
                    Image(decorative: "hero-level-seal")
                        .resizable()
                        .scaledToFit()
                        .saturation(isOn ? 1 : 0)
                        .brightness(isOn ? 0 : -0.35)
                }
            Text(text)
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(isOn ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textTertiaryAA)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count == "+1" ? "And the weapon" : "\(count) pieces"): \(text). \(isOn ? "Working" : "Not yet")")
    }

    /// The map rides to the beast that still holds something he misses.
    @ViewBuilder
    private func button(_ have: SetProgress) -> some View {
        if let goal = set.beasts.first(where: { ($0.holds == "weapon") == have.isFull }) ?? set.beasts.first {
            Button {
                dismiss()
                onLeave()
                appState.travel(to: .spot(goal.spot), isOnWorldMap: false)
            } label: {
                if set.unlocked { Text(tr("Show on the Map", "Показать на карте")) } else { Text.plate(tr("Opens at Level \(set.level)", "Откроется на уровне \(set.level)")) }
            }
            .buttonStyle(.primary)
            .disabled(!set.unlocked)
        } else {
            Button(tr("Close", "Закрыть")) { dismiss() }
                .buttonStyle(.secondary)
        }
    }
}

/// The rank's sign, its name, whose the set is.
struct SetRankLine: View {
    let set: BroodSet
    var showsLevel = false

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: set.tier.sign)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                .clipShape(Circle())
            Text(showsLevel ? tr("\(set.tier.title) · Level \(set.level)", "\(set.tier.title.tr) · Уровень \(set.level)") : "\(set.tier.title) · \(owner)")
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(set.tier.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
        }
    }

    private var owner: String {
        CharacterClass(rawValue: set.classRestriction ?? "")?.displayName ?? tr("Any class", "Любой класс")
    }
}

/// Who holds the pieces, where, how often one falls.
struct BeastRow: View {
    let picture: String
    let name: String
    let place: String
    /// nil = nothing falls yet.
    let chance: Int?
    let holds: String
    let isOpen: Bool

    init(picture: String, name: String, place: String, chance: Int?, holds: String, isOpen: Bool) {
        self.picture = picture
        self.name = name
        self.place = place
        self.chance = chance
        self.holds = holds
        self.isOpen = isOpen
    }

    init(_ beast: BroodSet.Beast) {
        self.init(picture: WorldBeast.bosses[beast.id]?.fullImage ?? "world-dragon-face", name: beast.name, place: beast.spot,
                  chance: beast.dropChance, holds: beast.holds, isOpen: beast.unlocked)
    }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            BeastFace(picture: picture)
                .saturation(isOpen ? 1 : 0)
                .brightness(isOpen ? 0 : -0.15)
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .font(DarkFantasyTheme.itemCardDelta)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text(place)
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: LayoutConstants.spaceXS)
            if let chance {
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(chance)%")
                        .font(DarkFantasyTheme.itemCardValue)
                        .foregroundStyle(isOpen ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textTertiaryAA)
                        .monospacedDigit()
                    Text(holds)
                        .font(DarkFantasyTheme.itemCardLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                .fixedSize()
            }
        }
        .padding(.leading, LayoutConstants.spaceMS)
        .padding(.trailing, LayoutConstants.spaceMD + 2)
        .padding(.vertical, LayoutConstants.spaceSM + 2)
        .forgedWell()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chance.map { "\(name) at \(place), \(holds), \($0) percent" } ?? "\(name). \(place)")
    }
}

/// Head and shoulders in a dark round.
private struct BeastFace: View {
    let picture: String
    private static let side: CGFloat = 54

    var body: some View {
        // A full figure is cut at the chest; a face stands whole.
        let zoom: CGFloat = picture.hasSuffix("-full") ? 1.6 : 1
        Image(decorative: picture)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: Self.side * zoom, height: Self.side * zoom, alignment: .top)
            .frame(width: Self.side, height: Self.side, alignment: .top)
            .background(DarkFantasyTheme.itemCardFace)
            .clipShape(Circle())
            .overlay(Circle().stroke(DarkFantasyTheme.bgAbyss, lineWidth: 2))
    }
}
