import SwiftUI

// Arena opponent deck (2026-12-16, prototype "Арена — выбор соперника").
// Every opponent the server sends sits in one swipe deck, like the hero deck at
// the gate (`CharacterSelectionView`). Each card wears the painted hero-card
// frame for the opponent's level, glows in the colour of the fight's
// difficulty, and shows the one number that decides the pick: the win chance.
// The full comparison is a drawer (`ArenaVersusPanel`) the player opens on
// demand; FIGHT stays at the bottom of the screen.

// MARK: - Odds

enum ArenaOdds {
    /// A display-only estimate from the stats both sides already show. The
    /// server decides the fight. (Moved from the old `ArenaComparisonSheet`,
    /// same formula.)
    static func winChance(char: Character, opponent: Opponent) -> Int {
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
    var label: String {
        switch self {
        case .easy: "FAVORED"
        case .medium: "EVEN"
        case .hard: "RISKY"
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
    /// Tap on the card in the middle (opens the comparison).
    let onTapCurrent: () -> Void

    var body: some View {
        GeometryReader { geo in
            let byHeight = (geo.size.height - LayoutConstants.spaceLG * 2) / ArenaDeckCard.aspect
            let cardWidth = max(150, min(300, geo.size.width * 0.72, byHeight))
            let cardHeight = ArenaDeckCard.height(forWidth: cardWidth)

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
            }
            .contentMargins(.horizontal, (geo.size.width - cardWidth) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position)
            .scrollClipDisabled()
            .frame(height: cardHeight + LayoutConstants.spaceLG * 2)
            .frame(width: geo.size.width, height: geo.size.height)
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
            arrow("ui-arrow-left", label: "Previous opponent", step: -1)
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

            arrow("ui-arrow-right", label: "Next opponent", step: 1)
                .disabled(index >= opponents.count - 1)
        }
    }

    private func arrow(_ asset: String, label: String, step: Int) -> some View {
        Button {
            let next = index + step
            guard opponents.indices.contains(next) else { return }
            withAnimation(MotionConstants.spring) { position = opponents[next].id }
        } label: {
            Image(asset)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .frame(width: LayoutConstants.touchComfortable, height: LayoutConstants.touchComfortable)
                .background(Circle().fill(DarkFantasyTheme.bgSecondary.opacity(0.9)))
                .overlay(Circle().stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Card

/// One opponent: painted frame by level, art facing the player, name, class,
/// difficulty, win chance, rating and win rate. Same frame geometry as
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
    private var classColor: Color { DarkFantasyTheme.classColor(for: opponent.characterClass) }
    private var winRate: Int { ArenaOdds.winRate(wins: opponent.pvpWins, losses: opponent.pvpLosses) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let g = tier.geometry
            let win = CGRect(x: g.windowL * w, y: g.windowT * h,
                             width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
            let bottomBlock: CGFloat = 84
            let artRect = CGRect(x: win.minX, y: win.minY, width: win.width, height: win.height - bottomBlock)

            ZStack(alignment: .topLeading) {
                // 1. Card body under the frame.
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgSecondary)
                    .frame(width: win.width + w * 0.04, height: win.height + w * 0.04)
                    .offset(x: win.minX - w * 0.02, y: win.minY - w * 0.02)

                // 2. Art + name.
                art(in: artRect)
                    .offset(x: artRect.minX, y: artRect.minY)

                // Difficulty, top-right of the art window.
                Text(difficulty.label)
                    .font(DarkFantasyTheme.body.bold())
                    .tracking(1.5)
                    .foregroundStyle(difficulty.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .badgeCapsule(color: difficulty.color)
                    .background(Capsule().fill(DarkFantasyTheme.bgAbyss.opacity(0.7)))
                    .fixedSize()
                    .frame(width: win.width - LayoutConstants.spaceSM, alignment: .trailing)
                    .offset(x: win.minX, y: win.minY + LayoutConstants.spaceSM)

                // 3. Win chance + rating + win rate.
                odds
                    .padding(.horizontal, LayoutConstants.spaceSM)
                    .frame(width: win.width, height: bottomBlock - LayoutConstants.spaceXS, alignment: .top)
                    .offset(x: win.minX, y: artRect.maxY + LayoutConstants.spaceXS)

                // 4. Level socket backing.
                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)

                // 5. The frame.
                Image(tier.asset)
                    .resizable()
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)

                // 6. Level in the socket.
                Text("\(opponent.level)")
                    .font(DarkFantasyTheme.cardTitle.weight(.bold))
                    .foregroundStyle(tier.levelColor)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .shadow(color: isCurrent ? difficulty.color.opacity(0.6) : .clear, radius: 24)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 12, y: 8)
            .animation(MotionConstants.smooth, value: isCurrent)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(opponent.characterName), level \(opponent.level) \(opponent.origin.displayName) \(opponent.characterClass.displayName). \(difficulty.label.capitalized), \(winChance) percent win chance. Rating \(opponent.pvpRating)."
        )
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { shine = 1.3 }
        }
        .onDisappear { shine = -0.6 }
    }

    private func art(in rect: CGRect) -> some View {
        ZStack(alignment: .bottom) {
            // Enemies face the player (mirrored), as in combat and VS views.
            AvatarImageView(
                skinKey: opponent.avatar,
                characterClass: opponent.characterClass,
                size: rect.width,
                deterministicSeed: opponent.id
            )
            .scaleEffect(x: -1, y: 1)
            .frame(width: rect.width, height: rect.height)
            .clipped()
            .background(
                RadialGradient(colors: [difficulty.color.opacity(0.35), DarkFantasyTheme.bgAbyss],
                               center: .center, startRadius: 0, endRadius: rect.width)
            )

            LinearGradient(colors: [.clear, DarkFantasyTheme.bgSecondary], startPoint: .top, endPoint: .bottom)
                .frame(height: rect.height * 0.45)

            VStack(spacing: 0) {
                Text(opponent.characterName.uppercased())
                    .font(DarkFantasyTheme.title)
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4, y: 1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(opponent.characterClass.iconAsset)
                        .resizable().scaledToFit()
                        .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                    Text(opponent.characterClass.displayName.uppercased())
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .tracking(1.5)
                        .foregroundStyle(classColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceXS)
            .padding(.bottom, LayoutConstants.spaceXS)
        }
        .frame(width: rect.width, height: rect.height)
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
        .clipped()
    }

    private var odds: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(alignment: .firstTextBaseline) {
                Text("WIN CHANCE")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: LayoutConstants.space2XS)
                Text("\(winChance)%")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(difficulty.color)
                    .monospacedDigit()
            }

            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Capsule().fill(DarkFantasyTheme.bgAbyss.opacity(0.7))
                    Capsule()
                        .fill(difficulty.color)
                        .frame(width: bar.size.width * max(0.02, min(1, CGFloat(winChance) / 100)))
                        .overlay(BarFillHighlight(cornerRadius: 3))
                }
            }
            .frame(height: 6)

            HStack(spacing: LayoutConstants.spaceSM) {
                numberChip("icon-pvp-rating", "\(opponent.pvpRating)", label: "Rating")
                Spacer(minLength: 0)
                // A rival with no fights has no rate — "0%" read as "loses
                // every time".
                numberChip("icon-wins", opponent.pvpWins + opponent.pvpLosses == 0 ? "—" : "\(winRate)%", label: "Win rate")
            }
        }
    }

    private func numberChip(_ asset: String, _ value: String, label: String) -> some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Image(asset)
                .resizable().scaledToFit()
                .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
            Text(value)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        // The card has no room for a visible word; VoiceOver gets one.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(value)")
    }
}

// MARK: - Versus drawer

/// The stat comparison, opened on demand from the deck (STATS or a tap on the
/// middle card). Two-sided bars: green where that side is ahead.
struct ArenaVersusPanel: View {
    let character: Character
    let opponent: Opponent
    let winChance: Int
    let onClose: () -> Void

    private struct Row: Identifiable {
        let label: String
        let mine: Int
        let theirs: Int
        var suffix: String = ""
        var id: String { label }
    }

    private var rows: [Row] {
        [
            Row(label: "Attack", mine: character.attackPower, theirs: opponent.attackPower),
            Row(label: "Defense", mine: character.armor ?? 0, theirs: opponent.armor ?? 0),
            Row(label: "HP", mine: character.maxHp, theirs: opponent.maxHp),
            Row(label: "Speed", mine: character.agility ?? 0, theirs: opponent.agility ?? 0),
            Row(label: "Win rate",
                mine: ArenaOdds.winRate(wins: character.pvpWins, losses: character.pvpLosses),
                theirs: ArenaOdds.winRate(wins: opponent.pvpWins, losses: opponent.pvpLosses),
                suffix: "%"),
            Row(label: "Level", mine: character.level, theirs: opponent.level)
        ]
    }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            header
            VStack(spacing: LayoutConstants.spaceSM) {
                ForEach(rows) { row($0) }
            }
            HStack(spacing: LayoutConstants.spaceXS) {
                Text("Estimated win chance")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Text("\(winChance)%")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(OpponentDifficulty(winChance: winChance).color)
            }
        }
        .padding(LayoutConstants.spaceMD)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.modalRadius
            )
        )
        .surfaceLighting(cornerRadius: LayoutConstants.modalRadius, topHighlight: 0.10, bottomShadow: 0.16)
        .innerBorder(cornerRadius: LayoutConstants.modalRadius - 2, inset: 2, color: DarkFantasyTheme.borderMedium.opacity(0.15))
        .cornerBrackets(color: DarkFantasyTheme.gold.opacity(0.4), length: 18, thickness: 1.5)
        .cornerDiamonds(color: DarkFantasyTheme.gold.opacity(0.5), size: 5)
        .compositingGroup()
        .dualShadow(glowColor: DarkFantasyTheme.gold.opacity(0.15), glowRadius: 16, depth: .modal)
    }

    private var header: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            portrait(skin: character.avatar, cls: character.characterClass, seed: nil,
                     mirrored: false, ring: DarkFantasyTheme.success)
            Text(character.characterName)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text("VS")
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            Spacer(minLength: 0)
            Text(opponent.characterName)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            portrait(skin: opponent.avatar, cls: opponent.characterClass, seed: opponent.id,
                     mirrored: true, ring: DarkFantasyTheme.danger)
            Button(action: onClose) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.closeButton)
            .accessibilityLabel("Close comparison")
        }
    }

    private func portrait(skin: String?, cls: CharacterClass, seed: String?, mirrored: Bool, ring: Color) -> some View {
        AvatarImageView(skinKey: skin, characterClass: cls, size: 40, deterministicSeed: seed)
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
            .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD).stroke(ring, lineWidth: 2))
            .accessibilityHidden(true)
    }

    private func row(_ r: Row) -> some View {
        let top = CGFloat(max(r.mine, r.theirs, 1))
        return HStack(spacing: LayoutConstants.spaceXS) {
            Text("\(r.mine)\(r.suffix)")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(tint(r.mine, r.theirs))
                .monospacedDigit()
                .frame(width: 52, alignment: .leading)
            bar(CGFloat(r.mine) / top, color: tint(r.mine, r.theirs), leading: false)
            Text(r.label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 78)
            bar(CGFloat(r.theirs) / top, color: tint(r.theirs, r.mine), leading: true)
            Text("\(r.theirs)\(r.suffix)")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(tint(r.theirs, r.mine))
                .monospacedDigit()
                .frame(width: 52, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(r.label): you \(r.mine)\(r.suffix), \(opponent.characterName) \(r.theirs)\(r.suffix)")
    }

    private func bar(_ fraction: CGFloat, color: Color, leading: Bool) -> some View {
        GeometryReader { geo in
            ZStack(alignment: leading ? .leading : .trailing) {
                Capsule().fill(DarkFantasyTheme.bgAbyss.opacity(0.7))
                Capsule()
                    .fill(color)
                    .frame(width: geo.size.width * max(0.02, min(1, fraction)))
                    .overlay(BarFillHighlight(cornerRadius: 3))
            }
        }
        .frame(height: 8)
    }

    private func tint(_ value: Int, _ other: Int) -> Color {
        if value > other { return DarkFantasyTheme.success }
        if value < other { return DarkFantasyTheme.danger }
        return DarkFantasyTheme.textTertiary
    }
}
