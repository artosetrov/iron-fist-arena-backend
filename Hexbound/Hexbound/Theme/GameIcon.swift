import SwiftUI

/// SF Symbol names that the game refers to by meaning rather than by symbol.
///
/// This exists because of one bug. `"swords"` is not an SF Symbol — it never
/// has been — and thirteen surfaces passed it to `Image(systemName:)`: the
/// arena empty state and opponent cards, both hub battle banners, the guild
/// hall's duel list and its accept button, two inbox rows, the combat
/// preparation screen, the BACK TO ARENA button on the result screen, the
/// achievement card for the PvP category, the dungeon rush combat room and
/// the combat NPC hint. Every one of them rendered nothing, and the only
/// trace was a console line — `No symbol named 'swords' found in system
/// symbol set` — which is easy to scroll past.
///
/// A name that does not resolve costs nothing at compile time, so the
/// compiler cannot help here. Naming the few symbols the game picks by
/// meaning at least puts the next wrong guess in one place.
enum GameIcon {
    /// Battle, duel, PvP. SF Symbols has no crossed swords; the fencing
    /// figure is the closest thing that exists. Swap this one line if the
    /// art team would rather use `icon-fights` from the asset catalogue —
    /// note that an asset `Image` needs `.resizable()` and a frame, where
    /// a symbol takes `.font()`.
    static let battle = "figure.fencing"
}

// MARK: - Painted art for content glyphs

extension GameIcon {
    /// Painted (pen-and-ink) asset for each SF Symbol the game uses as
    /// *content*: currencies, items, stats, rewards, buildings, effects.
    ///
    /// UI chrome is deliberately absent — chevrons, close, checkmarks,
    /// plus/minus, info, arrows, stars — so it stays a system glyph. So are
    /// the PvP rank badges: they tell bronze from silver by tint, and
    /// painted art ignores `.foregroundStyle`.
    static let painted: [String: String] = [
        "coloncurrencysign.circle.fill": "icon-gold",
        "diamond.fill": "icon-gems",
        "cube.fill": "icon-legendary-shard",
        "bolt.fill": "icon-bolt",
        "bolt.horizontal.fill": "icon-bolt",
        "shield.fill": "icon-shield",
        "shield": "icon-shield",
        "shieldshape.fill": "icon-shield",
        "shield.lefthalf.filled": "icon-shield",
        "shield.righthalf.filled": "icon-shield",
        "bolt.shield.fill": "icon-shield",
        "sword": "icon-sword",
        "figure.fencing": "icon-fights",
        "figure.martial.arts": "icon-fights",
        "scope": "icon-crit",
        "target": "icon-crit",
        "sparkles": "icon-magic",
        "sparkle": "icon-magic",
        "wand.and.stars": "icon-magic",
        "flame.fill": "icon-flame",
        "flame": "icon-flame",
        "snowflake": "icon-frost",
        "heart.fill": "icon-vitality",
        "flask.fill": "icon-potion",
        "cross.vial.fill": "icon-potion",
        "cross.vial": "icon-potion",
        "cross.case.fill": "icon-potion",
        "skull.fill": "icon-fortune-lose",
        "crown.fill": "icon-fortune-x3",
        "trophy.fill": "icon-wins",
        "trophy": "icon-wins",
        "medal.fill": "icon-medal",
        "scroll.fill": "hud-quests",
        "scroll": "hud-quests",
        "gift.fill": "hud-gift",
        "shippingbox": "reward-loot",
        "shippingbox.fill": "reward-loot",
        "map.fill": "icon-map",
        "hourglass": "icon-stamina-timer",
        "person.3.fill": "icon-guild",
        "building.columns.fill": "icon-guild",
        "mug.fill": "icon-tavern",
        "cup.and.saucer.fill": "icon-tavern",
        "bag.fill": "icon-shop",
        "backpack": "icon-backpack",
    ]

    /// Meanings that one SF Symbol cannot carry on its own (`bolt.fill` is
    /// both stamina and a lightning strike). Pass these where a symbol name
    /// is expected; `GameGlyph` draws them as art.
    static let stamina = "icon-stamina"
    static let poison = "icon-poison"
    static let shard = "icon-legendary-shard"

    /// The painted asset for a symbol name, or the name itself when it
    /// already is an asset (`icon-…`, `hud-…`, `reward-…`).
    static func paintedAsset(for name: String) -> String? {
        if name.hasPrefix("icon-") || name.hasPrefix("hud-") || name.hasPrefix("reward-") {
            return name
        }
        return painted[name]
    }
}

/// A game-content glyph: painted art when `GameIcon.painted` has it,
/// the SF Symbol otherwise. A drop-in for `Image(systemName:)` — size it
/// with `.font(...)` exactly as before, or call `.resizable()` and give it
/// a frame. `.foregroundStyle` still tints the symbol fallback; painted
/// art keeps its own colours.
struct GameGlyph: View {
    private let name: String
    private let asset: String?
    private var isResizable = false

    init(_ name: String, asset: String? = nil) {
        self.name = name
        self.asset = asset ?? GameIcon.paintedAsset(for: name)
    }

    /// Mirrors `Image.resizable()` for call sites that size with a frame.
    func resizable() -> GameGlyph {
        var copy = self
        copy.isResizable = true
        return copy
    }

    var body: some View {
        if let asset {
            if isResizable {
                Image(decorative: asset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                // The hidden square picks up the font size from the
                // environment, the way the symbol it replaces did, so every
                // HStack keeps its spacing. The art is drawn a little larger
                // than that box because painted icons carry their own margin.
                Image(systemName: "square.fill")
                    .hidden()
                    .overlay {
                        GeometryReader { geo in
                            let side = max(geo.size.width, geo.size.height) * 1.3
                            Image(decorative: asset)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: side, height: side)
                                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                        }
                    }
            }
        } else if isResizable {
            Image(systemName: name).resizable()
        } else {
            Image(systemName: name)
        }
    }
}
