import SwiftUI

/// The names of the game's icons. Views ask for a meaning by the name the system's
/// symbol for it has (`"xmark"`, `"bolt.fill"`); `GameGlyph` draws the game's own art.
/// No system symbol is drawn on a player's screen (Art, 2026-12-28: "all icons are
/// custom"): `scripts/check_painted_icons.py` fails on a new one.
enum GameIcon {
    /// Battle, duel, PvP.
    static let battle = "figure.fencing"
}

// MARK: - Painted art for content glyphs

extension GameIcon {
    /// The painted asset for every symbol name the game uses.
    ///
    /// `mark-…` are signs cut from bone (close, plus, check, chevrons, arrows, stars):
    /// templates, `.foregroundStyle` colours them. Everything else is a picture in its
    /// own colours. Art and sources: `scripts/game_glyph_assets.py`.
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
        // Signs: they take the colour of the text beside them.
        "xmark": "mark-cross",
        "xmark.circle.fill": "mark-cross",
        "plus": "mark-plus",
        "plus.circle.fill": "mark-plus",
        "plus.square.dashed": "mark-plus",
        "minus": "mark-minus",
        "checkmark": "mark-check",
        "checkmark.circle.fill": "mark-check",
        "chevron.left": "mark-chevron-left",
        "chevron.right": "mark-chevron-right",
        "chevron.up": "mark-chevron-up",
        "chevron.down": "mark-chevron-down",
        "arrow.left": "mark-arrow-left",
        "arrow.right": "mark-arrow-right",
        "arrow.down": "mark-arrow-down",
        "arrowtriangle.down.fill": "mark-chevron-down",
        "arrow.up.right": "mark-arrow-out",
        "arrow.up.circle": "mark-arrow-up",
        "arrow.up.circle.fill": "mark-arrow-up",
        "chart.line.uptrend.xyaxis": "mark-arrow-up",
        "arrow.clockwise": "mark-refresh",
        "arrow.triangle.2.circlepath": "mark-refresh",
        "arrow.trianglehead.2.counterclockwise.rotate.90": "mark-refresh",
        "clock.arrow.circlepath": "mark-refresh",
        "arrow.trianglehead.up.and.arrow.trianglehead.down": "mark-swap",
        "ellipsis": "mark-dots",
        "info": "mark-info",
        "info.circle": "mark-info",
        "info.circle.fill": "mark-info",
        "questionmark.circle": "mark-question",
        "magnifyingglass": "mark-search",
        "eye": "mark-eye",
        "eye.fill": "mark-eye",
        "eye.slash": "mark-eye-shut",
        "eye.slash.fill": "mark-eye-shut",
        "star": "mark-star-empty",
        "star.fill": "mark-star",
        "star.circle.fill": "mark-star",
        "circle.fill": "mark-star",
        "flag": "mark-flag",
        "flag.fill": "mark-flag",
        "clock": "mark-clock",
        "lock.fill": "mark-lock",
        // Pictures.
        "exclamationmark.triangle": "icon-warning",
        "exclamationmark.triangle.fill": "icon-warning",
        "wifi.slash": "icon-pigeon-dead",
        "server.rack": "icon-gear-broken",
        "bolt.slash": "icon-bolt-broken",
        "bolt.slash.fill": "icon-bolt-broken",
        "creditcard.trianglebadge.exclamationmark": "icon-purse-empty",
        "clock.badge.exclamationmark": "icon-hourglass-broken",
        "clock.badge.xmark": "icon-hourglass-broken",
        "door.left.hand.open": "icon-door",
        "trash": "icon-trash",
        "person.fill": "icon-stranger",
        "person.2.slash": "icon-stranger",
        "person.crop.circle.fill": "icon-stranger",
        "figure.stand": "icon-stranger",
        "drop.fill": "icon-blood",
        "leaf.fill": "icon-leaf",
        "pawprint.fill": "icon-paw",
        "ant.fill": "icon-spider",
        "snake.fill": "icon-snake",
        "moon.fill": "icon-moon",
        "paintpalette.fill": "icon-paint",
        "chair.lounge.fill": "icon-stool",
        "tray": "icon-bowl-empty",
        "hand.thumbsup.fill": "icon-thumbs-up",
        "face.smiling.fill": "icon-skull-laugh",
        "exclamationmark.circle.fill": "icon-skull-shock",
        "hand.wave.fill": "icon-bone-wave",
        "hand.raised.fill": "icon-gauntlet-stop",
        "figure.walk": "icon-boot-kick",
        "hurricane": "icon-whirlwind",
        "bubble.left.fill": "icon-letter",
        "envelope": "icon-letter",
        "hammer.fill": "fx-forge-hammer",
        "gearshape.fill": "icon-settings",
        "building.2.fill": "icon-city",
        "burst.fill": "icon-crit",
        "brain.head.profile": "icon-helmet",
        "book.closed.fill": "lore-book",
        "banknote.fill": "icon-gold",
        "chart.pie.fill": "ui-dice",
        "square.grid.2x2": "icon-backpack",
        "sparkles.rectangle.stack": "icon-magic",
        "lock.shield": "icon-padlock",
        "checkmark.seal": "slot-seal-claimed",
        "checkmark.seal.fill": "slot-seal-claimed",
        "xmark.seal.fill": "gate-seal-broken",
        "xmark.shield.fill": "icon-losses",
    ]

    /// Meanings that one SF Symbol cannot carry on its own (`bolt.fill` is
    /// both stamina and a lightning strike). Pass these where a symbol name
    /// is expected; `GameGlyph` draws them as art.
    static let stamina = "icon-stamina"
    static let poison = "icon-poison"
    static let shard = "icon-legendary-shard"

    /// The painted asset for a symbol name, or the name itself when it already is
    /// an asset: assets are written with hyphens (`icon-gold`), symbols never are.
    static func paintedAsset(for name: String) -> String? {
        name.contains("-") ? name : painted[name]
    }

    /// An icon for a row of the system's menu (`Menu`, `.contextMenu`): it draws a
    /// picture at its own size, so the asset is brought down to a row's.
    static func menuIcon(_ asset: String) -> Image {
        guard let source = UIImage(named: asset) else { return Image(asset) }
        let size = CGSize(width: 24, height: 24)
        let small = UIGraphicsImageRenderer(size: size).image { _ in source.draw(in: CGRect(origin: .zero, size: size)) }
        return Image(uiImage: small.withRenderingMode(asset.hasPrefix("mark-") ? .alwaysTemplate : .alwaysOriginal))
    }
}

/// An icon of the game. A drop-in for `Image(systemName:)` — size it with
/// `.font(...)` exactly as a symbol, or call `.resizable()` and give it a frame.
/// `.foregroundStyle` colours the signs (`mark-…`); pictures keep their own colours.
/// A name without art falls back to the system's symbol, so that nothing goes missing.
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
                            // A bone sign fills its square better than a picture does.
                            let side = max(geo.size.width, geo.size.height) * (asset.hasPrefix("mark-") ? 1.1 : 1.3)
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
