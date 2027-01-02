import SwiftUI

// MARK: - The hall of champions (2026-12-19)
//
// Canvas "кит v2 и экраны", board Л1 (Art: "этот список супер скучный и
// выглядит шаблонно"). The top three stand on a podium — each hero in the arch
// frame, a place seal (gold / silver / bronze) on top, the name and the value
// under. Everyone else is a forged row: place, the hero in a small gilt arch,
// name and class line, the rank crest and the value in gold. Your own row is
// pinned at the bottom of the screen with a gold light and a YOU tag.

/// What a board ranks by, and how its value reads.
enum LadderValueKind {
    case rating, level, gold

    init(tabKey: String) {
        switch tabKey {
        case "level": self = .level
        case "gold": self = .gold
        default: self = .rating
        }
    }

    func format(_ value: Int) -> String {
        value >= 10_000 ? "\(value / 1000)k" : "\(value)"
    }

    var spokenName: String {
        switch self {
        case .rating: "rating"
        case .level: "level"
        case .gold: "gold"
        }
    }
}

/// The glyph beside a value: the rank crest on the rating board, the XP
/// crystal on the level board, coins on the gold board.
struct LadderValueIcon: View {
    let kind: LadderValueKind
    let tierKey: String?
    let size: CGFloat

    var body: some View {
        if let asset {
            Image(decorative: asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size * 1.08)
        }
    }

    private var asset: String? {
        switch kind {
        case .rating: tierKey.flatMap { ArenaRankMedallion.crestAsset(forTierKey: $0) }
        case .level: "icon-xp"
        case .gold: "icon-gold"
        }
    }
}

/// A hero's face in a small gilt arch: the leaderboard rows, the conversation
/// header.
struct ArchPortrait: View {
    let avatar: String?
    let characterClass: CharacterClass
    var size = CGSize(width: 34, height: 40)
    /// Bots and heroes without a skin get a stable portrait from the class
    /// pool, not the bare class plate (the ladder's top rows were all plates,
    /// QA 2026-12-21).
    var seed: String? = nil
    /// A rival who is away goes grey inside the gold arch.
    var eye: RivalEye? = nil

    var body: some View {
        let arch = UnevenRoundedRectangle(
            topLeadingRadius: size.width / 2,
            bottomLeadingRadius: 5,
            bottomTrailingRadius: 5,
            topTrailingRadius: size.width / 2
        )
        AvatarImageView(skinKey: avatar, characterClass: characterClass, size: size.width,
                        deterministicSeed: seed)
            .frame(width: size.width, height: size.height)
            .greyWhenAway(eye)
            .background(DarkFantasyTheme.bgTertiary)
            .clipShape(arch)
            .overlay {
                arch.stroke(DarkFantasyTheme.bgAbyss, lineWidth: 5)
                arch.stroke(DarkFantasyTheme.gold, lineWidth: 2)
            }
            .depthShadow(.panel)
            .accessibilityHidden(true)
    }
}

/// The place on its seal: 1 gold, 2 silver, 3 bronze.
struct LadderPlaceSeal: View {
    let place: Int
    let size: CGFloat

    var body: some View {
        Text("\(place)")
            .font(place == 1 ? DarkFantasyTheme.heroSealLevel : DarkFantasyTheme.ladderSealPlace)
            .foregroundStyle(ink)
            .shadow(color: DarkFantasyTheme.forgedInkEngrave.opacity(0.55), radius: 0, y: 1)
            .frame(width: size, height: size)
            .background {
                Image(decorative: asset)
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
            }
            .accessibilityHidden(true)
    }

    private var asset: String {
        switch place {
        case 1: "hero-level-seal"
        case 2: "ladder-seal-silver"
        default: "ladder-seal-bronze"
        }
    }

    private var ink: Color {
        switch place {
        case 1: DarkFantasyTheme.heroSealInk
        case 2: DarkFantasyTheme.ladderSealInkSilver
        default: DarkFantasyTheme.ladderSealInkBronze
        }
    }
}

/// YOU, on a gold tag.
struct LadderYouTag: View {
    var body: some View {
        Text(tr("You", "Ты"))
            .font(DarkFantasyTheme.ladderYouTag)
            .foregroundStyle(DarkFantasyTheme.ladderYouInk)
            .padding(.horizontal, 6)
            .frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 3).fill(DarkFantasyTheme.ladderYouFill))
            .accessibilityHidden(true)
    }
}

// MARK: - Row

/// One hero on the board, on a forged plate.
struct LeaderboardRowView: View {
    /// `nil` place: you are not on the board yet (your pinned row).
    let place: Int?
    let name: String
    let characterClass: CharacterClass
    let avatar: String?
    let level: Int?
    let value: Int
    let tierKey: String?
    let valueKind: LadderValueKind
    let isSelf: Bool
    let onTap: (() -> Void)?
    /// The hero's id, so a bot without a skin has one face on every screen.
    private var seed: String?
    private var eye: RivalEye?

    init(entry: LeaderboardEntry, isSelf: Bool, valueKind: LadderValueKind, onTap: (() -> Void)?) {
        self.place = entry.rank
        self.name = entry.characterName
        self.seed = entry.characterId
        self.eye = entry.eye
        self.characterClass = CharacterClass(rawValue: entry.characterClass) ?? .warrior
        self.avatar = entry.avatar
        self.level = entry.level
        self.value = entry.value
        self.tierKey = entry.tierKey
        self.valueKind = valueKind
        self.isSelf = isSelf
        self.onTap = onTap
    }

    init(place: Int?, name: String, characterClass: CharacterClass, avatar: String?, level: Int?,
         value: Int, tierKey: String?, valueKind: LadderValueKind, isSelf: Bool, eye: RivalEye? = nil, onTap: (() -> Void)?) {
        self.place = place
        self.eye = eye
        self.name = name
        self.characterClass = characterClass
        self.avatar = avatar
        self.level = level
        self.value = value
        self.tierKey = tierKey
        self.valueKind = valueKind
        self.isSelf = isSelf
        self.onTap = onTap
    }

    var body: some View {
        Button {
            onTap?()
        } label: {
            HStack(spacing: 10) {
                // A search result has no place; your own row says "—" until you have one.
                if place != nil || isSelf {
                    Text(place.map { "\($0)" } ?? "—")
                        .font(DarkFantasyTheme.ladderPlaceFont)
                        .foregroundStyle(isSelf ? DarkFantasyTheme.goldBright : DarkFantasyTheme.ladderPlace)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .monospacedDigit()
                        .frame(width: (place ?? 0) > 999 ? 50 : (place ?? 0) > 99 ? 38 : 28)
                }

                ArchPortrait(avatar: avatar, characterClass: characterClass, seed: seed ?? name,
                             eye: isSelf ? nil : eye)

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(name)
                            .font(DarkFantasyTheme.ladderNameFont)
                            .foregroundStyle(DarkFantasyTheme.ladderName)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if isSelf { LadderYouTag() }
                    }
                    // In the lower line: beside the name it takes a small phone's room for it.
                    HStack(spacing: LayoutConstants.spaceXS) {
                        if !isSelf, let eye { RivalEyeIcon(eye: eye, size: 20).eyeSpot() }
                        Text(subline)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.ladderSub)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                Spacer(minLength: 4)

                LadderValueIcon(kind: valueKind, tierKey: tierKey, size: 26)
                Text(valueKind.format(value))
                    .font(DarkFantasyTheme.ladderValueFont)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(minWidth: 46, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .frame(height: 64)
            .forgedPanel(small: true, glow: isSelf ? DarkFantasyTheme.goldBright.opacity(0.4) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
        .accessibilityHint(hint)
        // Narrower than a finger's usual room: the name above it opens the profile.
        .opensEyePage(isSelf ? nil : eye, reach: 36)
    }

    private var hint: Text {
        if onTap == nil { return Text(isSelf ? tr("This is you", "Это ты") : "") }
        return isSelf ? Text(tr("Shows your place in the list", "Покажет твоё место в списке")) : Text(tr("Opens the profile", "Откроет профиль"))
    }

    private var subline: String {
        if let level { return "\(characterClass.displayName) · \(level)" }
        return characterClass.displayName
    }

    private var spoken: String {
        let at = place.map { tr("Place \($0)", "Место \($0)") } ?? tr("Not ranked yet", "Пока без места")
        return "\(at), \(name)\(isSelf ? "" : RivalEye.spoken(eye)), \(subline), \(valueKind.spokenName) \(value)"
    }
}

// MARK: - Podium

/// The top three: second on the left, first raised in the middle, third right.
struct LeaderboardPodium: View {
    let entries: [LeaderboardEntry]
    let valueKind: LadderValueKind
    let myCharacterId: String?
    let onTap: (LeaderboardEntry) -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: LayoutConstants.spaceSM) {
            slot(at: 1, place: 2)
            slot(at: 0, place: 1)
                .padding(.bottom, 32)
            slot(at: 2, place: 3)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceMD)
        .background {
            // The champions' light.
            RadialGradient(
                colors: [DarkFantasyTheme.ladderYouFill.opacity(0.26), .clear],
                center: UnitPoint(x: 0.5, y: 0.42),
                startRadius: 0,
                endRadius: 170
            )
            .accessibilityHidden(true)
        }
    }

    /// How high the place seal's centre sits over the window. It rides on the top of
    /// a plain arch and stands above a crest (a dragon's head, a crown, wings), so
    /// what the player bought or earned is not hidden (Art, 2026-12-24).
    private func sealLift(on frame: PortraitFrameArt, window: CGFloat, seal: CGFloat) -> CGFloat {
        let top = frame.spillAbove
        let crested = top > 0.27
        return window * max(0.2, top) + (crested ? seal * 0.4 : 0)
    }

    @ViewBuilder
    private func slot(at index: Int, place: Int) -> some View {
        if entries.indices.contains(index) {
            let entry = entries[index]
            let window: CGFloat = place == 1 ? 82 : 64
            let tile = CGSize(width: window, height: (window * LayoutConstants.heroFrameWindowAspect).rounded())
            let seal: CGFloat = place == 1 ? 44 : 36
            let isMe = entry.characterId == myCharacterId
            // His own frame and room: what he bought is seen by everyone.
            let frame = PortraitFrameArt.worn(entry.portraitFrame)
            let lift = sealLift(on: frame, window: window, seal: seal)

            Button {
                onTap(entry)
            } label: {
                VStack(spacing: 4) {
                    AvatarImageView(
                        skinKey: entry.avatar,
                        characterClass: CharacterClass(rawValue: entry.characterClass) ?? .warrior,
                        size: window,
                        deterministicSeed: entry.characterId,
                        standsInFrame: true
                    )
                    .frame(width: tile.width, height: tile.height)
                    .background(HeroClassScene(
                        characterClass: CharacterClass(rawValue: entry.characterClass) ?? .warrior,
                        size: tile,
                        hall: HeroHall.worn(entry.heroHall, level: entry.level ?? 1)
                    ))
                    .clipped()
                    .greyWhenAway(isMe ? nil : entry.eye)
                    .portraitFrame(frame, tile: tile)
                    .overlay(alignment: .top) {
                        LadderPlaceSeal(place: place, size: seal)
                            .offset(y: -lift - seal * 0.5)
                    }
                    // Room for the arch's crest and foot, which spill past the tile.
                    .padding(.top, max(lift + seal * 0.5, window * frame.spillAbove))
                    .padding(.bottom, window * max(0.2, frame.spillBelow))

                    Text(entry.characterName)
                        .font(place == 1 ? DarkFantasyTheme.ladderPodiumNameTop : DarkFantasyTheme.ladderPodiumName)
                        .foregroundStyle(isMe ? DarkFantasyTheme.goldBright : DarkFantasyTheme.ladderName)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    HStack(spacing: 5) {
                        LadderValueIcon(kind: valueKind, tierKey: entry.tierKey, size: 22)
                        Text(valueKind.format(entry.value))
                            .font(place == 1 ? DarkFantasyTheme.ladderPodiumValueTop : DarkFantasyTheme.ladderPodiumValue)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .monospacedDigit()
                    }
                    // Its room is kept for all three when one of them has an eye, or
                    // his portrait would stand higher than the others'.
                    if entries.prefix(3).contains(where: { $0.eye != nil }) {
                        RivalEyeIcon(eye: isMe ? nil : entry.eye, size: 26)
                            .frame(width: 26, height: 26)
                            .eyeSpot()
                    }
                }
                .frame(maxWidth: .infinity)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4, y: 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isMe)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Place \(place), \(entry.characterName)\(RivalEye.spoken(entry.eye)), \(valueKind.spokenName) \(entry.value)"))
            .accessibilityHint(isMe ? Text("This is you") : Text("Opens the profile"))
            .opensEyePage(isMe ? nil : entry.eye)
        } else {
            Color.clear.frame(maxWidth: .infinity)
        }
    }
}
