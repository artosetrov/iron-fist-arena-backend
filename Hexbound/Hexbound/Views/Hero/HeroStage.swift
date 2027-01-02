import SwiftUI

// The hero's screen, 2026-12-27 (Art: "what if the avatar is big, right in the
// background, as on the screen where it is changed"; canvas "Hero: HP под аватаркой
// и чипы валют"). He stands in his hall across the whole width, the slots over him,
// his face between the two columns; his name, class and XP lie on his chest.

/// Where the slots are on screen: the hero and his room move with them. A class of
/// its own, so that scrolling redraws the stage and nothing else.
@MainActor @Observable
final class HeroStageScroll {
    /// The top of the slots, in the screen's space.
    var slotsTop: CGFloat = 226
}

/// The hero in his hall, behind the whole screen: yours, or a rival on his profile.
struct HeroStage<Hero: CharacterDisplay>: View {
    let character: Hero
    let scroll: HeroStageScroll

    @Environment(GameDataCache.self) private var cache

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let side = (width * LayoutConstants.heroStageScale).rounded()
            let top = scroll.slotsTop - geo.frame(in: .global).minY
            let roomHeight = width * LayoutConstants.appearanceRoomAspect
            let slots = width * 1.02

            ZStack(alignment: .top) {
                DarkFantasyTheme.bgPrimary
                ZStack(alignment: .top) {
                    HeroClassScene(
                        characterClass: character.characterClass,
                        size: CGSize(width: width, height: roomHeight),
                        hall: character.heroHallKey
                    )
                    .overlay(DarkFantasyTheme.bgAbyss.opacity(0.16))
                    RadialGradient(
                        colors: [DarkFantasyTheme.gateEmber.opacity(0.26), .clear],
                        center: .center, startRadius: 0, endRadius: side * 0.62
                    )
                    .frame(width: side, height: side)
                    .offset(y: top - side * LayoutConstants.heroStageRise - roomTop(top, width: width))
                }
                .frame(width: width, height: roomHeight, alignment: .top)
                .offset(y: roomTop(top, width: width))

                hero(side: side)
                    .offset(y: top - side * LayoutConstants.heroStageRise)

                // His chest and everything under it sink into the dark: the words
                // and the bag read on it.
                VStack(spacing: 0) {
                    LinearGradient(
                        stops: [
                            .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 0.38),
                            .init(color: DarkFantasyTheme.bgPrimary.opacity(0.7), location: 0.62),
                            .init(color: DarkFantasyTheme.bgPrimary.opacity(0.88), location: 0.84),
                            .init(color: DarkFantasyTheme.bgPrimary, location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: slots)
                    DarkFantasyTheme.bgPrimary
                        .frame(height: max(geo.size.height, roomHeight))
                }
                .offset(y: top)

                DarkFantasyTheme.sceneTopFade
                    .frame(height: geo.size.height * 0.24)
            }
            .frame(width: width, height: geo.size.height, alignment: .top)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The room hangs from the top of the screen and never comes down from it.
    private func roomTop(_ slotsTop: CGFloat, width: CGFloat) -> CGFloat {
        min(0, slotsTop - width * LayoutConstants.heroStageRoomRise)
    }

    @ViewBuilder
    private func hero(side: CGFloat) -> some View {
        let picture = AvatarImageView(
            skinKey: character.avatar,
            characterClass: character.characterClass,
            size: side,
            deterministicSeed: character.id,
            showsFallbackPlate: false
        )
        .frame(width: side, height: side)

        if hasPaintedBackdrop {
            // A portrait with a wall of its own melts into the hall at its edges.
            picture.mask {
                RadialGradient(
                    stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)],
                    center: .center, startRadius: 0, endRadius: side * 0.52
                )
            }
        } else {
            picture.shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 18, y: 8)
        }
    }

    private var hasPaintedBackdrop: Bool {
        AvatarImageView.bundled(character.avatar, seed: character.id, cache: cache)?.portraitFit.hasBackdrop == true
    }
}

/// What the slots over the big hero show.
struct HeroSlotsStage {
    /// The slot whose things the bag shows; the others step back.
    var picked: String? = nil
    /// Slots with something better in the bag.
    var better: Set<String> = []
    /// What the shop has for an empty slot the bag has nothing for.
    var goals: [String: SlotGoal] = [:]
    /// On its way from the bag: its slot stays empty until it lands.
    var arriving: String? = nil
    var gains: [HeroGain] = []

    static func anchor(_ slot: String) -> String { "hero-slot-\(slot)" }
}

/// Name, class and XP on the big hero's chest: the middle of the slots' grid.
struct HeroStagePlate<Info: View>: View {
    let name: String
    let characterClass: CharacterClass
    let level: Int
    let prestige: Int?
    let size: CGSize
    /// What the last thing he put on gave him; takes the place of class and XP.
    let gains: [HeroGain]
    /// The room the gains may take, over the slots at the sides.
    let fullWidth: CGFloat
    @ViewBuilder var info: () -> Info

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Spacer(minLength: 0)
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("\(level)")
                    .font(DarkFantasyTheme.numeral)
                    .monospacedDigit()
                    .foregroundStyle(DarkFantasyTheme.heroSealInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: LayoutConstants.heroStageSeal, height: LayoutConstants.heroStageSeal)
                    .background { Image(decorative: "hero-level-seal").resizable().interpolation(.high) }
                    .accessibilityLabel(Text("Level \(level)"))
                Text(name)
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 2)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 9)
            }
            .frame(height: LayoutConstants.heroStageNameRow)

            VStack(spacing: LayoutConstants.space2XS) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(characterClass.displayName)
                        .font(DarkFantasyTheme.heroRibbonName)
                        .foregroundStyle(DarkFantasyTheme.classColor(for: characterClass))
                    if let prestige, prestige > 0 {
                        Text("P\(prestige)")
                            .font(DarkFantasyTheme.caption.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.cyan)
                            .accessibilityLabel(Text("Prestige \(prestige)"))
                    }
                }
                info()
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 1.5, y: 1)
            .opacity(gains.isEmpty ? 1 : 0)
            .overlay {
                if !gains.isEmpty {
                    HeroGainsPlate(gains: gains)
                        .frame(width: fullWidth)
                        .transition(.opacity.combined(with: .offset(y: 12)))
                }
            }
        }
        .padding(.bottom, LayoutConstants.spaceSM)
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
    }
}

// MARK: - What a thing gave

/// One number that went up or down.
struct HeroGain: Identifiable, Equatable {
    let name: String
    let amount: Int
    var id: String { name }

    /// The worn gear before and after. Max HP and armor go by the server's rules
    /// (`item-balance.ts`: 5 × VIT + 3 × END; 2 × END + STR / 2), the third number is
    /// the stat the class strikes with.
    static func between(_ before: [Item], _ after: [Item], for characterClass: CharacterClass) -> [HeroGain] {
        func sum(_ items: [Item], _ key: String) -> Int {
            items.filter { $0.isEquipped == true }.reduce(0) { $0 + ($1.effectiveStats[key] ?? 0) }
        }
        func change(_ key: String) -> Int { sum(after, key) - sum(before, key) }

        let strikes: (key: String, name: String)
        switch characterClass {
        case .warrior, .tank: strikes = ("str", tr("Strength", "Сила"))
        case .rogue: strikes = ("agi", tr("Agility", "Ловкость"))
        case .mage: strikes = ("int", tr("Intelligence", "Интеллект"))
        }
        return [
            HeroGain(name: tr("Max HP", "Макс. здоровье"), amount: 5 * change("vit") + 3 * change("end")),
            HeroGain(name: strikes.name, amount: change(strikes.key)),
            HeroGain(name: tr("Armor", "Броня"), amount: Int((2 * Double(change("end")) + 0.5 * Double(change("str"))).rounded())),
        ]
        .filter { $0.amount != 0 }
    }
}

private struct HeroGainsPlate: View {
    let gains: [HeroGain]

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            ForEach(gains) { gain in
                Text("\(gain.amount > 0 ? "+" : "−")\(abs(gain.amount)) \(gain.name)")
                    .foregroundStyle(gain.amount > 0 ? DarkFantasyTheme.success : DarkFantasyTheme.textDanger)
            }
        }
        .font(DarkFantasyTheme.numeral)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, LayoutConstants.spaceLG)
        .frame(height: 40)
        .background {
            ForgedPlate(family: .smoke)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The bag for one slot

/// "Gloves · Best first" over the bag while one slot is picked on the hero.
struct HeroFilterBar: View {
    let title: String
    let note: String
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(title)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .accessibilityAddTraits(.isHeader)
            Text(note)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .frame(maxWidth: .infinity)
            Button(action: onClose) {
                Image(decorative: "fk-mark-cross")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 22, height: 22)
                    .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show the whole bag")
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.leading, LayoutConstants.spaceLG)
        .padding(.trailing, LayoutConstants.spaceSM)
        .frame(height: LayoutConstants.heroFilterBar)
        .background { ForgedPlate(family: .smoke) }
    }
}

// MARK: - A thing on its way from the bag to its slot

struct HeroGearFlight: Identifiable, Equatable {
    let item: Item
    /// Both in the screen's space.
    let from: CGRect
    let to: CGRect
    var id: String { item.id }

    static func == (a: HeroGearFlight, b: HeroGearFlight) -> Bool { a.id == b.id && a.from == b.from }
}

struct HeroGearFlightView: View {
    let flight: HeroGearFlight
    @State private var isThere = false

    static let seconds = 0.42

    var body: some View {
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            let at = isThere ? flight.to : flight.from
            ItemCardView(item: flight.item, context: .equipment(slotAsset: nil)) { }
                .frame(width: at.width, height: at.height)
                .shadow(color: DarkFantasyTheme.goldGlow, radius: 14)
                .position(x: at.midX - origin.x, y: at.midY - origin.y)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { withAnimation(.easeInOut(duration: Self.seconds)) { isThere = true } }
    }
}
