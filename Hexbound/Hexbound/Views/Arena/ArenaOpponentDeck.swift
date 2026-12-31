import SwiftUI

// Arena opponent deck (2026-12-16, prototype "Арена — выбор соперника").
// Every opponent the server sends sits in one swipe deck, like the hero deck at
// the gate (`CharacterSelectionView`). Each card wears the painted hero-card
// frame for the opponent's level, glows in the colour of the fight's
// difficulty, and shows the one number that decides the pick: the win chance.
// The full comparison is a drawer (`ArenaVersusPanel`) the player opens on
// demand; FIGHT stays at the bottom of the screen.
//
// Card face reworked 2026-12-18 (Art's pick A, canvas "Hexbound — Arena hero
// card"): the portrait fills the window over the class mat (`HeroCardFace`),
// the name is shown as typed, the win chance is a ring on the frame's corner
// opposite the level. Rating and win rate moved to the STATS drawer.

/// Whoever can stand on the other side of the comparison: a card of the deck
/// (`Opponent`) or a player whose profile is open (`OpponentProfile`).
protocol ArenaRival {
    var id: String { get }
    var characterName: String { get }
    var characterClass: CharacterClass { get }
    var avatar: String? { get }
    var level: Int { get }
    var maxHp: Int { get }
    var attackPower: Int { get }
    var armor: Int? { get }
    var agility: Int? { get }
    var pvpRating: Int { get }
    var pvpWins: Int { get }
    var pvpLosses: Int { get }
    var odds: RivalOdds? { get }
    var isBot: Bool? { get }
    var isOnline: Bool? { get }
}

extension ArenaRival {
    var eye: RivalEye? { RivalEye(isBot: isBot, isOnline: isOnline) }
}

extension Opponent: ArenaRival {}
extension OpponentProfile: ArenaRival {}

// MARK: - Odds

enum ArenaOdds {
    /// A display-only estimate from the stats both sides already show. The
    /// server decides the fight. (Moved from the old `ArenaComparisonSheet`,
    /// same formula.)
    /// Since 2026-12-28 the server counts it; the formula is for older ones.
    static func winChance(char: Character, opponent: any ArenaRival) -> Int {
        if let odds = opponent.odds { return odds.win }
        let myPower = Double(char.attackPower) + Double(char.armor ?? 0)
            + Double(char.maxHp) / 2.0 + Double(char.agility ?? 0) * 2.0
        let theirPower = Double(opponent.attackPower) + Double(opponent.armor ?? 0)
            + Double(opponent.maxHp) / 2.0 + Double(opponent.agility ?? 0) * 2.0
        let chance = 50.0 + (myPower - theirPower) / 5.0
        return min(95, max(15, Int(chance.rounded())))
    }

    static func winRate(wins: Int, losses: Int) -> Int {
        let total = wins + losses
        guard total > 0 else { return 0 }
        return Int((Double(wins) / Double(total) * 100).rounded())
    }
}

// MARK: - Difficulty

/// Read from the win chance, so the label and the number never disagree.
enum OpponentDifficulty {
    case easy, medium, hard

    init(winChance: Int) {
        if winChance >= 65 { self = .easy }
        else if winChance >= 40 { self = .medium }
        else { self = .hard }
    }

    /// Worded as odds: the tier comes from the win chance, so "MEDIUM"
    /// next to "WIN CHANCE 59%" said the same thing twice (QA 2026-12-16).
    /// Since 2026-12-18 the card shows only the number in this colour; the word
    /// is for VoiceOver.
    var label: String {
        switch self {
        case .easy: tr("Favored", "Лёгкий")
        case .medium: tr("Even", "Равный")
        case .hard: tr("Risky", "Опасный")
        }
    }

    var color: Color {
        switch self {
        case .easy: DarkFantasyTheme.difficultyEasy
        case .medium: DarkFantasyTheme.difficultyMedium
        case .hard: DarkFantasyTheme.difficultyHard
        }
    }
}

// MARK: - Deck

struct ArenaOpponentDeck: View {
    let opponents: [Opponent]
    let character: Character
    @Binding var position: String?
    /// The pit behind the deck moves with it (`Views/Arena/Pit`).
    let stage: ArenaPitStage
    /// False while the cards are in the skull's mouth: before the first set and
    /// between two sets.
    let isOut: Bool
    /// Tap on the card in the middle (opens the comparison).
    let onTapCurrent: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let space = "arena-deck"

    var body: some View {
        GeometryReader { geo in
            let byHeight = (geo.size.height - LayoutConstants.spaceLG * 2) / ArenaDeckCard.aspect
            // Narrower than the hero deck: the stands and the skull show round it.
            let cardWidth = max(150, min(300, geo.size.width * 0.6, byHeight))
            let cardHeight = ArenaDeckCard.height(forWidth: cardWidth)
            let step = cardWidth + LayoutConstants.spaceMD
            let inset = (geo.size.width - cardWidth) / 2

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: LayoutConstants.spaceMD) {
                    ForEach(opponents) { opponent in
                        let isCurrent = position == opponent.id
                        ArenaDeckCard(
                            opponent: opponent,
                            winChance: ArenaOdds.winChance(char: character, opponent: opponent),
                            isCurrent: isCurrent
                        )
                        .frame(width: cardWidth, height: cardHeight)
                        .id(opponent.id)
                        .contentShape(Rectangle())
                        .onTapGesture { tap(opponent.id) }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint(isCurrent ? "Compare stats" : "Show this opponent")
                        .accessibilityActions {
                            if opponent.eye != nil { Button(tr("What the eye means", "Что значит глаз")) { appState.openEyePage() } }
                        }
                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content
                                .scaleEffect(phase.isIdentity ? 1 : 0.84)
                                .rotation3DEffect(
                                    .degrees(phase.value * -16),
                                    axis: (x: 0, y: 1, z: 0),
                                    perspective: 0.5
                                )
                                .opacity(phase.isIdentity ? 1 : 0.55)
                        }
                    }
                }
                .scrollTargetLayout()
                // Room for the middle card's glow.
                .padding(.vertical, LayoutConstants.spaceLG)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.space)).minX } action: { x in
                    stage.scrolled(to: Double((inset - x) / step))
                }
            }
            .coordinateSpace(name: Self.space)
            .contentMargins(.horizontal, inset, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position)
            // A new set is a new deck: the old one kept its place on the table, not its card.
            .id(opponents.map(\.id))
            .scrollClipDisabled()
            .frame(height: cardHeight + LayoutConstants.spaceLG * 2)
            .scaleEffect(isOut || reduceMotion ? 1 : 0.08)
            .rotationEffect(.degrees(isOut || reduceMotion ? 0 : -26))
            .offset(y: isOut || reduceMotion ? 0 : -cardHeight * 0.28)
            .opacity(isOut ? 1 : 0)
            .animation(isOut ? .spring(response: 0.55, dampingFraction: 0.7) : .easeIn(duration: 0.3), value: isOut)
            // Measured outside the flight above. At the foot of its place: the free room goes to the stands above.
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                stage.place(
                    card: CGRect(x: frame.midX - cardWidth / 2,
                                 y: frame.maxY - LayoutConstants.spaceLG - cardHeight,
                                 width: cardWidth, height: cardHeight),
                    step: step, count: opponents.count
                )
            }
        }
    }

    private func tap(_ id: String) {
        if position == id {
            onTapCurrent()
        } else {
            withAnimation(MotionConstants.spring) { position = id }
        }
    }
}

// MARK: - Deck dots + arrows

struct ArenaDeckPager: View {
    let opponents: [Opponent]
    @Binding var position: String?

    private var index: Int {
        opponents.firstIndex(where: { $0.id == position }) ?? 0
    }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMD) {
            arrow("chevron.left", label: tr("Previous opponent", "Предыдущий соперник"), step: -1)
                .disabled(index == 0)

            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(Array(opponents.enumerated()), id: \.element.id) { i, _ in
                    Capsule()
                        .fill(i == index ? DarkFantasyTheme.gold : DarkFantasyTheme.bgDarkPanelBorder)
                        .frame(width: i == index ? 20 : 8, height: 8)
                }
            }
            .animation(MotionConstants.snappy, value: index)
            .accessibilityElement()
            .accessibilityLabel("Opponent \(index + 1) of \(opponents.count)")

            arrow("chevron.right", label: tr("Next opponent", "Следующий соперник"), step: 1)
                .disabled(index >= opponents.count - 1)
        }
    }

    /// The bone sign, not the painted iron arrow: iron on the iron plate was not to be seen
    /// (QA 2026-12-29).
    private func arrow(_ sign: String, label: String, step: Int) -> some View {
        Button {
            let next = index + step
            guard opponents.indices.contains(next) else { return }
            withAnimation(MotionConstants.spring) { position = opponents[next].id }
        } label: {
            GameGlyph(sign)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .foregroundStyle(DarkFantasyTheme.goldBright)
        }
        .buttonStyle(.forgedIcon(.round, size: 44))
        .accessibilityLabel(label)
    }
}

// MARK: - Card

/// One opponent: painted frame by level; inside it the class mat, the portrait
/// facing the player, name and class (`HeroCardFace`); the level in the socket
/// and the win chance in a ring on the opposite corner. Same frame geometry as
/// `GateHeroCard`.
struct ArenaDeckCard: View {
    let opponent: Opponent
    let winChance: Int
    let isCurrent: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shine: CGFloat = -0.6

    /// Card art is 300×402 pt (`CardFrames/card-frame-N`).
    static let aspect: CGFloat = 402.0 / 300.0
    static func height(forWidth w: CGFloat) -> CGFloat { (w * aspect).rounded() }

    private var tier: HeroCardTier { HeroCardTier(level: opponent.level) }
    private var difficulty: OpponentDifficulty { OpponentDifficulty(winChance: winChance) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let g = tier.geometry
            let win = CGRect(x: g.windowL * w, y: g.windowT * h,
                             width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
            let bleed = w * LayoutConstants.heroFaceBleed
            let ring = max(LayoutConstants.heroFaceOddsMin, w * LayoutConstants.heroFaceOddsShare)

            ZStack(alignment: .topLeading) {
                HeroCardWell(tier: tier, width: w, height: h)
                // 1. The face: his class's room (or the hall he wears), portrait, name and class. Runs a
                //    little under the frame so no seam shows at the window's edge.
                HeroCardFace(
                    name: opponent.characterName,
                    characterClass: opponent.characterClass,
                    skinKey: opponent.avatar,
                    seed: opponent.id,
                    mirrored: true,
                    window: win.size,
                    bleed: bleed,
                    hall: HeroHall.worn(opponent.heroHall, level: opponent.level),
                    eye: opponent.eye
                )
                .overlay {
                    if isCurrent && !reduceMotion {
                        LinearGradient(
                            colors: [.clear, DarkFantasyTheme.goldBright.opacity(0.16), .clear],
                            startPoint: UnitPoint(x: shine, y: 0.2),
                            endPoint: UnitPoint(x: shine + 0.4, y: 0.8)
                        )
                        .allowsHitTesting(false)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
                .offset(x: win.minX - bleed, y: win.minY - bleed)

                // 2. Level socket backing.
                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)

                // 3. The frame.
                Image(tier.asset)
                    .resizable()
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)

                // 4. Level in the socket.
                Text("\(opponent.level)")
                    .font(DarkFantasyTheme.cardTitle.weight(.bold))
                    .foregroundStyle(tier.levelColor)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)

                // 5. Win chance on the opposite corner, in the difficulty's colour.
                HeroCardOddsRing(chance: winChance, color: difficulty.color, diameter: ring)
                    .offset(x: (1 - g.socketX) * w - ring / 2, y: g.socketY * h - ring / 2)

                // 6. The eye, a bot's or a living player's, on the frame's lower rail.
                RivalEyeButton(eye: opponent.eye, size: 34)
                    // On a card at the side a tap brings the card to the middle.
                    .allowsHitTesting(isCurrent)
                    .position(x: w / 2, y: (g.windowB * h + h) / 2)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 14, y: 8)
            .cardShade(isCurrent)
            .animation(MotionConstants.smooth, value: isCurrent)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            tr("\(opponent.characterName)\(RivalEye.spoken(opponent.eye)), level \(opponent.level) \(opponent.origin.displayName) \(opponent.characterClass.displayName). \(difficulty.label), \(winChance) percent win chance. Rating \(opponent.pvpRating).", "\(opponent.characterName)\(RivalEye.spoken(opponent.eye)), уровень \(opponent.level), \(opponent.origin.displayName) \(opponent.characterClass.displayName). \(difficulty.label) бой, шанс победы \(winChance) процентов. Рейтинг \(opponent.pvpRating).")
        )
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { shine = 1.3 }
        }
        .onDisappear { shine = -0.6 }
    }
}

// MARK: - Versus drawer

/// The comparison, opened on demand from the deck (STATS or a tap on the middle
/// card). Variant B "tug of war" (2026-12-19, Art: "все ползунки и элементы
/// кастомными, может упростить и сделать понятнее"): only the three numbers a
/// dice fight is decided by — attack, defense, HP — two forged bars from
/// the middle (gold = you, crimson = them, see `VersusBar`). The win
/// chance is the ring between the two portraits; level, rating and win rate sit
/// under each name.
struct ArenaVersusPanel: View {
    let character: Character
    let opponent: any ArenaRival
    let winChance: Int
    /// Nil where the comparison is part of the page (a profile): no close stud.
    var onClose: (() -> Void)? = nil
    /// Opens the rival's profile from his face and name. Nil on the profile itself
    /// and for a starter bot, who has none.
    var onOpenRival: (() -> Void)? = nil
    /// Further numbers under the verdict (a profile lists every stat).
    var details: [VersusRow] = []

    private var rows: [VersusRow] {
        [
            VersusRow(label: tr("Attack", "Атака"), icon: "icon-sword",
                      mine: opponent.odds?.yourAttack ?? character.attackPower,
                      theirs: opponent.odds?.attack ?? opponent.attackPower),
            VersusRow(label: tr("Defense", "Защита"), icon: "icon-shield", mine: character.armor ?? 0, theirs: opponent.armor ?? 0),
            VersusRow(label: tr("HP", "Здоровье"), icon: "icon-vitality", mine: character.maxHp, theirs: opponent.maxHp)
        ]
    }

    private var difficulty: OpponentDifficulty { OpponentDifficulty(winChance: winChance) }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            header
            ForgedDivider()
            bars(rows)
            Text(verdict)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let courage = opponent.odds?.courage {
                Text(courage.line)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // The deck's card has only the eye; a profile says it on its own line.
            if onClose != nil, let eye = opponent.eye { RivalEyeNote(eye: eye) }
            if !details.isEmpty {
                ForgedDivider()
                bars(details)
            }
        }
        .padding(LayoutConstants.spaceMD + 2)
        .overlay(alignment: .topTrailing) {
            if let onClose {
                Button(action: onClose) {
                    GameGlyph("xmark")
                }
                .buttonStyle(.closeButton)
                .accessibilityLabel("Close comparison")
                // Inside the panel's corner, not hanging off it.
                .padding(LayoutConstants.spaceSM)
            }
        }
        .forgedPanel(glow: difficulty.color.opacity(0.22))
    }

    private func bars(_ rows: [VersusRow]) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ForEach(rows) { VersusBar(row: $0, rivalName: opponent.characterName) }
        }
    }

    /// One line in words: how many of the three fights you win.
    private var verdict: String {
        let ahead = rows.filter { $0.mine > $0.theirs }.count
        switch ahead {
        case 3: return tr("You lead in all three. \(difficulty.label) fight.", "Ты сильнее по всем трём. \(difficulty.label) бой.")
        case 0: return tr("\(opponent.characterName) leads in all three. \(difficulty.label) fight.", "\(opponent.characterName) сильнее по всем трём. \(difficulty.label) бой.")
        default: return tr("You lead in \(ahead) of 3. \(difficulty.label) fight.", "Ты сильнее в \(ahead) из 3. \(difficulty.label) бой.")
        }
    }

    // MARK: Header: you · the ring · them

    private var header: some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceSM) {
            side(name: character.characterName, skin: character.avatar, cls: character.characterClass, seed: nil,
                 mirrored: false, level: character.level, rating: character.pvpRating,
                 winRate: ArenaOdds.winRate(wins: character.pvpWins, losses: character.pvpLosses),
                 alignment: .leading)
            VStack(spacing: LayoutConstants.space2XS) {
                HeroCardOddsRing(chance: winChance, color: difficulty.color, diameter: 64)
                Text(tr("To Win", "Шанс победы"))
                    .font(DarkFantasyTheme.heroRibbonName)
                    .tracking(0.5)
                    .foregroundStyle(difficulty.color)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(winChance) percent win chance")
            if let onOpenRival {
                Button(action: onOpenRival) {
                    rivalSide.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the hero's profile")
            } else {
                rivalSide
            }
        }
    }

    private var rivalSide: some View {
        side(name: opponent.characterName, skin: opponent.avatar, cls: opponent.characterClass, seed: opponent.id,
             mirrored: true, level: opponent.level, rating: opponent.pvpRating,
             winRate: ArenaOdds.winRate(wins: opponent.pvpWins, losses: opponent.pvpLosses),
             alignment: .trailing, eye: opponent.eye)
    }

    private func side(name: String, skin: String?, cls: CharacterClass, seed: String?, mirrored: Bool,
                      level: Int, rating: Int, winRate: Int, alignment: HorizontalAlignment, eye: RivalEye? = nil) -> some View {
        VStack(alignment: alignment, spacing: LayoutConstants.space2XS) {
            AvatarImageView(skinKey: skin, characterClass: cls, size: 48, deterministicSeed: seed)
                .scaleEffect(x: mirrored ? -1 : 1, y: 1)
                .frame(width: 48, height: 48)
                .clipShape(Circle())
                .greyWhenAway(eye)
                .padding(5)
                .background(ForgedIconPlate(kind: mirrored ? .iron : .gold))
                .accessibilityHidden(true)
            Text(name)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(tr("Lv \(level) · \(rating.formatted()) · \(winRate)%", "Ур \(level) · \(rating.formatted()) · \(winRate)%"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityLabel("Level \(level), rating \(rating), \(winRate) percent wins")
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }
}

/// One number of both fighters.
struct VersusRow: Identifiable {
    let label: String
    let icon: String
    let mine: Int
    let theirs: Int
    /// A percentage gets its sign.
    var suffix = ""
    var id: String { label }
}

/// One number of yours against his on one line: two bars from the name in the
/// middle, yours to the left in gold, his to the right in crimson; the longer one
/// is full (2026-12-24, Art: "show both scales at once, yours and his, and more
/// compact"; one shared tug-of-war bar before). The arena's drawer and a profile.
struct VersusBar: View {
    let row: VersusRow
    let rivalName: String

    var body: some View {
        let top = Double(max(1, row.mine, row.theirs))
        HStack(spacing: LayoutConstants.spaceXS) {
            number(row.mine, over: row.theirs, ink: DarkFantasyTheme.goldBright, side: .leading)
            ForgedProgressBar(fraction: Double(row.mine) / top, height: LayoutConstants.versusBarHeight)
                .scaleEffect(x: -1, y: 1)
            HStack(spacing: LayoutConstants.spaceXS) {
                Image(decorative: row.icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                Text(row.label)
                    .font(DarkFantasyTheme.heroRibbonName)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
            }
            .frame(width: LayoutConstants.versusLabelWidth)
            ForgedProgressBar(fraction: Double(row.theirs) / top, height: LayoutConstants.versusBarHeight, tint: DarkFantasyTheme.danger)
            number(row.theirs, over: row.mine, ink: DarkFantasyTheme.danger, side: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label): you \(row.mine)\(row.suffix), \(rivalName) \(row.theirs)\(row.suffix)")
    }

    /// The bigger one takes its side's colour; equal ones are nobody's lead and stay bone.
    private func number(_ value: Int, over other: Int, ink: Color, side: Alignment) -> some View {
        Text("\(value)\(row.suffix)")
            .font(DarkFantasyTheme.numeral)
            .monospacedDigit()
            .foregroundStyle(value > other ? ink : value == other ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.textTertiaryAA)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: LayoutConstants.versusNumberWidth, alignment: side)
    }
}
