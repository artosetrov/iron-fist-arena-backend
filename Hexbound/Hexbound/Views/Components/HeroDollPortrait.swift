import SwiftUI

/// The hero standing in the portrait frame he wears — the centre of the doll on
/// the Hero screen and on a profile (2026-12-18, Art: "the hero in the centre
/// must be in the frame that is selected or bought in the shop").
///
/// Top to bottom inside the portrait cell: the painted arch (`PortraitFrameArt`,
/// the same frames as the duel) with the whole figure in its window, the level on
/// a gold seal and the class on an iron stud at the window's upper corners, the
/// name on the iron ribbon across the frame's foot, the class line, and the
/// caller's info (XP for your hero, rank and rating for someone else's), and with
/// `hp` the forged HP bar at the cell's foot (Art, 2026-12-27: "the HP bar under
/// the avatar, the avatar higher").
///
/// A null or unknown frame key is the standard wood-and-iron arch.
struct HeroDollPortrait<Info: View>: View {
    let name: String
    let characterClass: CharacterClass
    let avatar: String?
    let level: Int
    let frameKey: String?
    var isLowHp: Bool = false
    var prestige: Int? = nil
    /// The hero's id: a bot without a skin keeps the face it has in the arena.
    var seed: String? = nil
    /// HP under the portrait. The doll then stands as high as its frame's crest
    /// allows, and the window gives way if the cell is too short for it all.
    var hp: HP? = nil
    /// The portrait cell this view fills.
    let size: CGSize
    @ViewBuilder var info: () -> Info

    struct HP: Equatable {
        let current: Int
        let max: Int
    }

    /// The window's width and the room above it for the frame's crest.
    private func seat(for art: PortraitFrameArt) -> (window: CGFloat, headroom: CGFloat) {
        let full = size.width * LayoutConstants.heroFrameWindow
        guard hp != nil else {
            return (full.rounded(), full.rounded() * LayoutConstants.heroFrameHeadroom)
        }
        // Every crest is its own height: this one's tip, not the tallest frame's,
        // decides how high the hero stands.
        let rise = LayoutConstants.heroFrameCrestRise
        let room = size.height + rise - LayoutConstants.heroFrameFoot
        let window = min(full, room / (art.spillAbove + LayoutConstants.heroFrameWindowAspect)).rounded(.down)
        return (window, max(0, window * art.spillAbove - rise))
    }

    var body: some View {
        let art = PortraitFrameArt.worn(frameKey)
        let (windowW, headroom) = seat(for: art)
        let windowH = (windowW * LayoutConstants.heroFrameWindowAspect).rounded()
        let tile = CGSize(width: windowW, height: windowH)
        let seal = (windowW * LayoutConstants.heroFrameSeal).rounded()
        let stud = (windowW * LayoutConstants.heroFrameStud).rounded()

        VStack(spacing: 0) {
            AvatarImageView(
                skinKey: avatar,
                characterClass: characterClass,
                size: windowW,
                deterministicSeed: seed,
                standsInFrame: true
            )
            .frame(width: windowW, height: windowH)
            // The class's own backdrop behind the figure (Art, 2026-12-19: the
            // hall is the room around the card; the window keeps the class).
            .background(HeroCardMat(characterClass: characterClass, size: tile))
            .overlay {
                // Low HP: the window reddens (the frame's glow pulses below).
                if isLowHp {
                    DarkFantasyTheme.danger.opacity(0.18)
                        .allowsHitTesting(false)
                }
            }
            .clipped()
            .portraitFrame(art, tile: tile)
            .glowPulse(color: DarkFantasyTheme.danger, intensity: 0.5, isActive: isLowHp)
            .overlay(alignment: .topTrailing) {
                levelSeal(size: seal)
                    .offset(x: seal * 0.38, y: -seal * 0.12)
            }
            .overlay(alignment: .topLeading) {
                classStud(size: stud)
                    .offset(x: -stud * 0.40, y: -stud * 0.05)
            }
            .padding(.top, headroom)

            HeroNameRibbon(text: name, width: min(size.width, windowW + 44))
                .padding(.top, -LayoutConstants.heroFrameRibbonOverlap)

            // Class and info sit on a soft dark plaque: the hero's hall shows
            // behind the card, and the words must read on any room
            // (Art, 2026-12-19: "проверь чтобы вся инфа читалась").
            VStack(spacing: LayoutConstants.space2XS) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(characterClass.displayName)
                        .font(DarkFantasyTheme.heroRibbonName)
                        .tracking(0.5)
                        .foregroundStyle(DarkFantasyTheme.classColor(for: characterClass))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let prestige, prestige > 0 {
                        Text("P\(prestige)")
                            .font(DarkFantasyTheme.caption.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.cyan)
                            .padding(.horizontal, LayoutConstants.spaceXS)
                            .padding(.vertical, LayoutConstants.space2XS)
                            .background(
                                Capsule()
                                    .fill(DarkFantasyTheme.cyan.opacity(0.15))
                                    .overlay(Capsule().stroke(DarkFantasyTheme.cyan.opacity(0.3), lineWidth: 1))
                            )
                            .accessibilityLabel(Text("Prestige \(prestige)"))
                    }
                }

                info()
                    .padding(.horizontal, LayoutConstants.spaceXS)
            }
            .padding(.vertical, LayoutConstants.space2XS)
            .padding(.horizontal, LayoutConstants.spaceXS)
            .background(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgAbyss.opacity(0.62))
                    .blur(radius: 5)
            )
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 1.5, y: 1)
            .padding(.top, LayoutConstants.space2XS)

            if let hp {
                HPBarView(currentHp: hp.current, maxHp: hp.max, size: .large)
                    .padding(.top, LayoutConstants.spaceXS)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .contentShape(Rectangle())
    }

    /// The level on the gold seal, hanging on the window's upper right corner.
    private func levelSeal(size: CGFloat) -> some View {
        Text("\(level)")
            .font(DarkFantasyTheme.heroSealLevel)
            .foregroundStyle(DarkFantasyTheme.heroSealInk)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .shadow(color: DarkFantasyTheme.forgedInkEngrave.opacity(0.55), radius: 0, y: 1)
            .padding(.horizontal, size * 0.2)
            .frame(width: size, height: size)
            .background {
                Image(decorative: "hero-level-seal")
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Level \(level)"))
    }

    /// The class crest on the kit's round iron stud, on the upper left corner.
    private func classStud(size: CGFloat) -> some View {
        Image(decorative: characterClass.iconAsset)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size * 0.54, height: size * 0.54)
            .frame(width: size, height: size)
            .background {
                ForgedIconPlate(kind: .round)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 1)
            }
    }
}

/// A name on the painted iron ribbon (`dice-ribbon-iron`, the same piece as the
/// duel's slot ribbons): the forked ends never stretch, a long name shrinks to fit.
struct HeroNameRibbon: View {
    let text: String
    let width: CGFloat

    // The ribbon is 40 pt tall at its native size; the plate is its top 73 %, the
    // curled tails hang below it. Each end (54 pt) keeps its shape.
    private static let paintedHeight: CGFloat = 40
    private static let plateHeight: CGFloat = 29
    private static let capInset: CGFloat = 54
    private static let textInset: CGFloat = 26

    var body: some View {
        let w = max(Self.capInset * 2, width)
        Text(text)
            .font(DarkFantasyTheme.heroRibbonName)
            .tracking(0.5)
            .foregroundStyle(DarkFantasyTheme.forgedInkIron)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
            .padding(.horizontal, Self.textInset)
            .frame(width: w, height: Self.plateHeight)
            .background(alignment: .top) {
                Image(decorative: "dice-ribbon-iron")
                    .resizable(capInsets: EdgeInsets(top: 0, leading: Self.capInset, bottom: 0, trailing: Self.capInset),
                               resizingMode: .stretch)
                    .frame(width: w, height: Self.paintedHeight)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 3, y: 2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(text))
    }
}
