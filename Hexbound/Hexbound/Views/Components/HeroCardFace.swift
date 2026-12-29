import SwiftUI

// Hero card face (2026-12-18, Art's pick A of the "Hexbound — Arena hero card" canvas).
// The inside of a painted hero card: the class's dice mat as the background
// (cropped inside the mat's own border and dimmed), a warm light behind the
// head, the portrait standing on the bottom edge and filling the window's
// height, and the name and class over a dark scrim. No capitals: the name as
// the player typed it, the class as a word. The frame, the level socket and the
// corner ring are the card's own (`ArenaDeckCard`).

// MARK: - Class backdrop

/// The class backdrop is the class's table mat from the dice duel
/// (`DiceMats/dice-mat-<class>`, pen and ink, 384×571 pt).
enum HeroCardBackdrop {
    /// Width over height of the mat art.
    static let matAspect: CGFloat = 1152.0 / 1714.0

    static func asset(for characterClass: CharacterClass) -> String {
        "dice-mat-\(characterClass.rawValue)"
    }

    /// The part of the mat inside its painted border, as fractions of the mat.
    static func interior(for characterClass: CharacterClass) -> CGRect {
        switch characterClass {
        case .warrior: CGRect(x: 0.105, y: 0.075, width: 0.79, height: 0.85)
        case .rogue: CGRect(x: 0.10, y: 0.06, width: 0.80, height: 0.88)
        case .mage: CGRect(x: 0.115, y: 0.10, width: 0.77, height: 0.80)
        case .tank: CGRect(x: 0.10, y: 0.07, width: 0.80, height: 0.86)
        }
    }

    /// Share of the mat's light that is kept: the pale steel of the guardian is
    /// dimmed the most, the dark rogue felt hardly at all.
    static func light(for characterClass: CharacterClass) -> CGFloat {
        switch characterClass {
        case .warrior: 0.55
        case .rogue: 0.95
        case .mage: 0.72
        case .tank: 0.42
        }
    }
}

/// The class's painted room behind a hero card (Art, 2026-12-22: "a boring
/// glow — make it cool"): a war forge for the warrior, a night alley for the
/// assassin, a sanctum for the warlock, a gatehouse for the guardian
/// (`ClassScenes/class-scene-<class>`, drawn in the halls' style). A hall the
/// hero chose to wear stands there instead; the dice mat is the last fallback.
struct HeroClassScene: View {
    let characterClass: CharacterClass
    let size: CGSize
    /// A worn hall (`HeroHall` key) — wins over the class room.
    var hall: String? = nil

    static func asset(for characterClass: CharacterClass) -> String {
        "class-scene-\(characterClass.rawValue)"
    }

    private var art: String? {
        if let hall, UIImage(named: HeroHall.asset(hall)) != nil { return HeroHall.asset(hall) }
        let scene = Self.asset(for: characterClass)
        return UIImage(named: scene) != nil ? scene : nil
    }

    var body: some View {
        if let art {
            Image(decorative: art)
                .resizable()
                .scaledToFill()
                .frame(width: size.width, height: size.height, alignment: .top)
                .clipped()
                .accessibilityHidden(true)
        } else {
            HeroCardMat(characterClass: characterClass, size: size)
        }
    }
}

/// A band of light swaying across the room behind the hero, never over his face.
/// It reads the clock: a repeating animation jumped back at the end of each run
/// (Art, 2026-12-25). Slowest where it turns, so there is no seam.
struct CardBackLight: View {
    let size: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let period: Double = 9

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let now: Double = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let turn: Double = now / Self.period * 2 * Double.pi
            let x = CGFloat(0.25 + 0.45 * sin(turn))
            LinearGradient(
                colors: [.clear, DarkFantasyTheme.goldBright.opacity(0.2), .clear],
                startPoint: UnitPoint(x: x, y: 0.2),
                endPoint: UnitPoint(x: x + 0.5, y: 0.8)
            )
        }
        .frame(width: size.width, height: size.height)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The mat's inside, filling the given box (cropped like `scaledToFill`).
struct HeroCardMat: View {
    let characterClass: CharacterClass
    let size: CGSize

    var body: some View {
        let crop = HeroCardBackdrop.interior(for: characterClass)
        let aspect = HeroCardBackdrop.matAspect
        // The mat drawn `aspect`×1 units; its inside is crop.width·aspect × crop.height.
        let insideW = crop.width * aspect
        let insideH = crop.height
        let scale = max(size.width / insideW, size.height / insideH)
        let x = -crop.minX * aspect * scale - (insideW * scale - size.width) / 2
        let y = -crop.minY * scale - (insideH * scale - size.height) / 2

        Image(HeroCardBackdrop.asset(for: characterClass))
            .resizable()
            .frame(width: aspect * scale, height: scale)
            .offset(x: x, y: y)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .overlay(DarkFantasyTheme.bgAbyss.opacity(1 - HeroCardBackdrop.light(for: characterClass)))
            .clipped()
            .accessibilityHidden(true)
    }
}

// MARK: - Face

struct HeroCardFace: View {
    let name: String
    let characterClass: CharacterClass
    let skinKey: String?
    /// Picks a stable pool portrait when the skin can't be resolved.
    var seed: String? = nil
    /// Enemies face the player.
    var mirrored = false
    /// The frame's open window, and how far the face runs under the frame on
    /// every side (so no seam shows at the window's edge).
    let window: CGSize
    let bleed: CGFloat
    /// A hall the hero wears (`HeroHall` key) stands behind him instead of his
    /// class's room — the room other players see on his card.
    var hall: String? = nil
    /// A rival who is away: he and his room go grey, his name stays.
    var eye: RivalEye? = nil

    private var size: CGSize {
        CGSize(width: window.width + bleed * 2, height: window.height + bleed * 2)
    }

    var body: some View {
        let portrait = window.width * LayoutConstants.heroFacePortraitScale

        ZStack(alignment: .bottom) {
            HeroClassScene(characterClass: characterClass, size: size, hall: hall)
                .greyWhenAway(eye)

            // Darker edges; no light behind the head (Art, 2026-12-22: no glow).
            EllipticalGradient(
                colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.6)],
                center: UnitPoint(x: 0.5, y: 0.4),
                startRadiusFraction: 0.5,
                endRadiusFraction: 1
            )

            // The bust stands on the bottom edge; the window's height is filled,
            // the shoulders run off the sides.
            AvatarImageView(
                skinKey: skinKey,
                characterClass: characterClass,
                size: portrait,
                deterministicSeed: seed,
                showsFallbackPlate: false
            )
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .frame(width: portrait, height: portrait)
            .offset(y: portrait * LayoutConstants.heroFacePortraitDrop)
            .frame(width: size.width, height: size.height, alignment: .bottom)
            .greyWhenAway(eye)
            .accessibilityHidden(true)

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.6), location: 0.45),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.97), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: size.height * LayoutConstants.heroFaceScrimShare)

            identity
                .padding(.horizontal, bleed + LayoutConstants.spaceSM)
                .padding(.bottom, bleed + LayoutConstants.spaceSM + LayoutConstants.space2XS)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
    }

    private var identity: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Text(name)
                .font(DarkFantasyTheme.heroFaceName)
                .foregroundStyle(DarkFantasyTheme.heroFaceNameInk)
                .lineLimit(1)
                // 24 pt down to 18, then the tail is cut.
                .minimumScaleFactor(0.75)
                .truncationMode(.tail)
            HStack(spacing: LayoutConstants.spaceXS) {
                Image(characterClass.iconAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                Text(characterClass.displayName)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.classColor(for: characterClass))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .subtleShadow()
    }
}

// MARK: - Win-chance ring

/// The win chance on the frame's top-right corner, opposite the level socket:
/// a dark socket with a bronze rim, the ring filled to the chance in the
/// difficulty's colour, the number inside.
struct HeroCardOddsRing: View {
    let chance: Int
    let color: Color
    let diameter: CGFloat

    var body: some View {
        let line = LayoutConstants.heroFaceOddsLine
        let fraction = max(0.02, min(1, CGFloat(chance) / 100))

        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [DarkFantasyTheme.heroFaceRingCenter, DarkFantasyTheme.bgAbyss],
                        center: UnitPoint(x: 0.5, y: 0.4),
                        startRadius: 0,
                        endRadius: diameter * 0.5
                    )
                )
            Circle()
                .strokeBorder(DarkFantasyTheme.heroFaceRingRim, lineWidth: 2)
            Circle()
                .stroke(DarkFantasyTheme.heroFaceRingRimDark, lineWidth: 1)
            Circle()
                .inset(by: 3 + line / 2)
                .stroke(DarkFantasyTheme.textPrimary.opacity(0.10), lineWidth: line)
            Circle()
                .inset(by: 3 + line / 2)
                .trim(from: 0, to: fraction)
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(chance)%")
                .font(DarkFantasyTheme.heroFaceOdds)
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                // "60%" must fit the small ring on deck cards — it was
                // truncating to "60…" (QA 2026-12-20, B7).
                .minimumScaleFactor(0.5)
                .allowsTightening(true)
                .padding(.horizontal, line + 4)
        }
        .frame(width: diameter, height: diameter)
        .compositingGroup()
        .shadow(color: color.opacity(0.35), radius: 6)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(chance) percent win chance")
    }
}
