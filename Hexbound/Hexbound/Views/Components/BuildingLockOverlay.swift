import SwiftUI

// MARK: - Building Lock Overlay (BUG-57)
//
// Reusable lock indicator drawn OVER a dim/grayscale building sprite in
// `CityBuildingView`. The previous implementation was a bare padlock
// icon with a tiny "LV.4" label that QA couldn't tell apart from an
// open building — this version is unmistakable: dark vignette + gold
// padlock disc + gold level pill so the player sees what's blocking
// them at a glance.
//
// All values go through `DarkFantasyTheme` / `LayoutConstants` per the
// design system rules. No hardcoded colors, no custom font sizes.
//
// **Reusability**: any screen that needs a "level-locked sprite" marker
// (future: building previews, Coming-Soon teasers, mini-game slots)
// can reuse this overlay unchanged.
struct BuildingLockOverlay: View {
    /// Required character level for unlock. `nil` renders the "SOON"
    /// pill for route-less placeholder surfaces that are still editor/config-only.
    let requiredLevel: Int?

    /// Scales the padlock + pill proportionally with the building
    /// sprite so a tall building gets a bigger lock and a small kiosk
    /// gets a compact one. Passed as the sprite's `buildingHeight`.
    let spriteHeight: CGFloat

    /// Overrides the pill text when the gate is not a level ("CLEAR …").
    var caption: String? = nil

    private var padlockSize: CGFloat {
        // 28…52pt, scales with sprite height
        min(max(spriteHeight * 0.32, 28), 52)
    }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            padlockBadge
            levelPill
        }
        // Soft dark vignette behind the entire stack — lifts the lock
        // marker off the grayscale sprite so it never blends in.
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceSM)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .stroke(DarkFantasyTheme.gold.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    // MARK: - Padlock badge (ornamental lock asset with soft gold glow)

    private var padlockBadge: some View {
        ZStack {
            // Soft gold halo behind the lock — lifts it off the sprite
            // without redrawing a flat disc.
            Circle()
                .fill(DarkFantasyTheme.gold.opacity(0.22))
                .frame(width: padlockSize * 1.6, height: padlockSize * 1.6)
                .blur(radius: padlockSize * 0.22)

            Image("icon-padlock")
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: padlockSize, height: padlockSize)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 2)
        }
    }

    // MARK: - Level pill (gold capsule under the padlock)

    @ViewBuilder
    private var levelPill: some View {
        let text = caption ?? requiredLevel.map { "LV \($0)" } ?? "SOON"
        Text(text)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .font(DarkFantasyTheme.badge)
            .textCase(.uppercase)
            .tracking(1)
            .foregroundStyle(DarkFantasyTheme.textOnGold)
            .padding(.horizontal, LayoutConstants.spaceSM)
            .padding(.vertical, LayoutConstants.space2XS)
            .background(
                Capsule().fill(DarkFantasyTheme.gold)
            )
            .overlay(
                Capsule()
                    .stroke(DarkFantasyTheme.bgAbyss.opacity(0.5), lineWidth: 1)
            )
    }

    // MARK: - Accessibility

    private var accessibilityText: String {
        if let caption { return "Locked. \(caption.capitalized) first." }
        if let lvl = requiredLevel {
            return "Locked. Unlocks at level \(lvl)."
        }
        return "Locked. Coming soon."
    }
}

// MARK: - Building Unlock Config
//
// Client-side mirror for hub unlock visibility + local unlock ceremonies.
// Character level remains server-authoritative; this table must stay aligned
// with `backend/src/lib/game/tutorial.ts::BUILDING_UNLOCK_LEVELS`.
//
// Important: the IDs here are hub/view IDs (`battlepass`, `ranks`,
// `guild-hall`, `black-market`), while the backend tutorial helper uses its own
// snake_case keys (`battle_pass`, `leaderboard`, `guild`, `black_market`).
// Keep LEVELS aligned even though the key names differ.
enum BuildingUnlockConfig {
    /// Maps CityBuilding.id → required character level
    static let levels: [String: Int] = [
        "arena": 1,            // tutorial baseline
        "shop": 1,             // tutorial baseline
        "achievements": 2,     // first post-tutorial reward loop
        "dungeon": 4,          // first PvE branch
        "gold-mine": 6,        // idle loop
        "tavern": 6,           // minigame/social beat
        "battlepass": 8,       // long-term progression
        "ranks": 8,            // leaderboard layer
        "guild-hall": 12,      // social hub
        "black-market": 12,    // contraband drops — shipped as its own screen 2026-10-14
    ]

    /// Check if building is unlocked for given character level
    static func isUnlocked(_ buildingId: String, characterLevel: Int) -> Bool {
        guard let required = levels[buildingId] else { return true }
        return characterLevel >= required
    }

    /// Get required level for a building (nil = always unlocked)
    static func requiredLevel(for buildingId: String) -> Int? {
        levels[buildingId]
    }

    /// Buildings that unlock at exactly this level (used by ceremony
    /// dispatcher).
    static func buildingsUnlocking(at level: Int) -> [String] {
        levels
            .filter { $0.value == level && $0.value < 99 && $0.value > 1 }
            .map(\.key)
            .sorted()
    }

    /// Buildings that will unlock at level+1 — used for anticipation
    /// toasts on the level BEFORE the unlock ("One more level — Gold
    /// Mine awakens.")
    static func buildingsUnlockingNext(currentLevel: Int) -> [String] {
        buildingsUnlocking(at: currentLevel + 1)
    }
}

// MARK: - Hanging sign

/// A place's name on a plank hung from two chains (2026-12-21, Art: "custom
/// assets and plaques for the locked places"). The name is set in code on the
/// painted board (`hub-sign`, a 3-slice: the iron straps and chains keep their
/// size, the plank stretches). A locked place's board darkens, a padlock sits
/// in the boss on its left strap, and what opens it hangs under it on an iron
/// tab.
struct HangingSign<Accessory: View>: View {
    let text: String
    var locked = false
    /// The next place to go: the board glows.
    var highlighted = false
    /// "LV 12", "CLEAR CATACOMBS" — shown under a locked board.
    var requirement: String? = nil
    @ViewBuilder var accessory: () -> Accessory

    /// Painted proportions at 56 pt: chain room above the plank, strap caps.
    private static var height: CGFloat { 56 }
    private static var chainRoom: CGFloat { 22 }
    private static var cap: CGFloat { 23 }

    var body: some View {
        VStack(spacing: -3) {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text(text)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(locked ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
                    .lineLimit(1)
                accessory()
            }
            .padding(.leading, Self.cap + 4)
            .padding(.trailing, Self.cap + 2)
            .padding(.top, Self.chainRoom)
            .frame(height: Self.height)
            .background {
                Image(decorative: "hub-sign")
                    .resizable(capInsets: EdgeInsets(top: 0, leading: Self.cap, bottom: 0, trailing: Self.cap),
                               resizingMode: .stretch)
                    .interpolation(.high)
                    .brightness(locked ? -0.22 : 0)
                    .saturation(locked ? 0.6 : 1)
                    .shadow(color: highlighted ? DarkFantasyTheme.goldGlow : .clear, radius: 10)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
            }
            .overlay(alignment: .topLeading) {
                if locked {
                    Image(decorative: "icon-padlock")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 16, height: 16)
                        .offset(x: -3, y: Self.chainRoom - 4.5)
                }
            }
            .fixedSize()
            if locked, let requirement {
                ForgedTag(text: requirement.uppercased(), ink: DarkFantasyTheme.goldBright, height: 24)
            }
        }
    }
}

extension HangingSign where Accessory == EmptyView {
    init(text: String, locked: Bool = false, highlighted: Bool = false, requirement: String? = nil) {
        self.init(text: text, locked: locked, highlighted: highlighted, requirement: requirement) { EmptyView() }
    }
}

/// The sealed painting of a place (`<image>-locked`: chained, boarded, a
/// padlock; a dungeon behind a lowered portcullis), when there is one.
enum SealedArt {
    static func name(for imageName: String) -> String? {
        let sealed = imageName + "-locked"
        return UIImage(named: sealed) != nil ? sealed : nil
    }
}

// MARK: - Locked place card

/// What the card for a locked place shows.
struct LockedPlace: Identifiable, Equatable {
    let id: String
    let name: String
    /// The sealed painting if there is one, else the place's own sprite.
    let art: String
    let requiredLevel: Int?
    /// A gate other than the level ("Clear Catacombs first").
    let condition: String?
    let description: String
    /// Small facts under the description ("Levels 12–20", "10 bosses").
    var facts: [String] = []
    var isDungeon = false
}

/// What each hub building is, for its locked card.
enum PlaceLore {
    static func building(_ id: String) -> String {
        switch id {
        case "achievements": "Every deed is carved into these walls, and the hall pays for each one in gold and gems."
        case "dungeon": "A descent with no map: room after room of monsters, traps and treasure. Push deeper for richer loot, or lose it all."
        case "gold-mine": "Miners dig while you fight. Gold piles up even when you are away; come back and collect it."
        case "tavern": "Dice, cups and rumours. Try your luck at the shell game and the fortune wheel, and hear what the locals know."
        case "battlepass": "The season's war banner. Every fight fills its track with chests, gold and looks you cannot get anywhere else."
        case "ranks": "The ladder of champions. See where you stand against every fighter in the realm and climb for season rewards."
        case "guild-hall": "Swear an oath with other fighters. A guild shares tribute and fights for its name together."
        case "black-market": "The Scavenger drops by every two hours with loot stripped from the arena and the dungeons. Every other drop is free."
        default: "This place is sealed for now."
        }
    }
}

/// The card a locked place opens (2026-12-21, Art: "a beautiful modal like an
/// item's, what the building is and when it opens"): the item card's painted
/// frame and face, the sealed painting floating over a gold glow, the name, the
/// way in (a level bar, or the dungeon to clear first) and what waits inside.
struct LockedPlaceModal: View {
    let place: LockedPlace
    let playerLevel: Int
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floating = false

    private let tint = DarkFantasyTheme.goldBright
    private let rarity: ItemRarity = .epic

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 2 * LayoutConstants.spaceMS, 350)
            let height = min(geo.size.height * 0.74, 560)
            ZStack {
                DarkFantasyTheme.bgBackdrop
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .accessibilityHidden(true)

                RadialGradient(colors: [tint.opacity(0.22), tint.opacity(0)],
                               center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0,
                               endRadius: max(geo.size.height, 1) * 0.5)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                VStack(spacing: LayoutConstants.spaceMS) {
                    card(width: width, height: height)
                        .padding(.top, LayoutConstants.spaceLG)
                    Button { close() } label: { Text("Got it") }
                        .buttonStyle(.neutral)
                        .frame(width: width * 0.7)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .transition(.opacity)
        .onAppear {
            SFXManager.shared.play(.uiOpen)
            guard !reduceMotion else { return }
            withAnimation(MotionConstants.breathing) { floating = true }
        }
    }

    private func card(width: CGFloat, height: CGFloat) -> some View {
        let art: CGFloat = min(190, height * 0.36)
        let stage = LayoutConstants.itemCardCrestClear + art
        return ZStack(alignment: .top) {
            ItemModalCardFace(
                tint: tint,
                artCenterY: LayoutConstants.itemCardCrestClear + art / 2 - LayoutConstants.itemCardFaceInset,
                scrimTop: stage - LayoutConstants.itemCardFaceInset - LayoutConstants.spaceLG,
                lit: true
            )
            .padding(LayoutConstants.itemCardFaceInset)

            Image(place.art)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: art * 1.15, height: art)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 10, y: 12)
                .offset(y: LayoutConstants.itemCardCrestClear - 6
                        + (floating ? -MotionConstants.itemCardFloat : MotionConstants.itemCardFloat))
                .accessibilityHidden(true)

            ItemModalTag(text: "SEALED", foreground: DarkFantasyTheme.goldBright,
                         fill: DarkFantasyTheme.bgAbyss.opacity(0.85), stroke: DarkFantasyTheme.gold,
                         icon: "icon-padlock")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, LayoutConstants.itemCardContentInset - 8)
                .padding(.top, LayoutConstants.itemCardCrestClear - 18)

            ScrollView {
                details
                    .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .padding(.top, stage + LayoutConstants.spaceXS)
            .padding(.horizontal, LayoutConstants.itemCardContentInset - 6)
            .padding(.bottom, ItemModalCardStyle.bottomClearance(rarity))

            ItemModalFrame(rarity: rarity)
                .allowsHitTesting(false)
        }
        .frame(width: width, height: height)
        .overlay(alignment: .topTrailing) {
            Button { close() } label: { Image(systemName: "xmark") }
                .buttonStyle(.closeButton)
                .accessibilityLabel("Close")
                .offset(x: LayoutConstants.spaceSM, y: -LayoutConstants.spaceSM)
        }
    }

    private var details: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(place.name)
                .font(DarkFantasyTheme.gateTitle)
                .foregroundStyle(DarkFantasyTheme.gateTitleGold)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)

            ForgedDivider(railHeight: 6)

            if let condition = place.condition {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(decorative: "icon-padlock").resizable().scaledToFit().frame(width: 18, height: 18)
                    Text(condition)
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .multilineTextAlignment(.center)
                }
            }

            if let lvl = place.requiredLevel, playerLevel < lvl {
                VStack(spacing: LayoutConstants.spaceXS) {
                    HStack {
                        Text("Opens at level \(lvl)")
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                        Spacer()
                        ForgedTag(text: "\(playerLevel) / \(lvl)", ink: DarkFantasyTheme.goldBright, height: 24)
                    }
                    ForgedProgressBar(fraction: Double(playerLevel) / Double(max(lvl, 1)), height: 18)
                    Text(levelsToGo(lvl))
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
                .accessibilityElement(children: .combine)
            }

            Text(place.description)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, LayoutConstants.space2XS)

            if !place.facts.isEmpty {
                HStack(spacing: LayoutConstants.spaceXS) {
                    ForEach(place.facts, id: \.self) { ForgedTag(text: $0, height: 24) }
                }
            }
        }
    }

    private func levelsToGo(_ lvl: Int) -> String {
        let n = lvl - playerLevel
        return n == 1 ? "One more level to go" : "\(n) more levels to go"
    }

    private func close() {
        SFXManager.shared.play(.uiClose)
        onClose()
    }
}
