import SwiftUI

/// Reusable avatar image that resolves the character's skinKey via GameDataCache + AssetManager.
/// Uses 3-tier resolution: bundle → disk cache → network.
///
/// When `skinKey` cannot be resolved and a `deterministicSeed` is provided, the view picks a
/// stable portrait from a per-class skin pool (deterministic via the seed hash). Only when
/// both the primary skin and the pool fallback fail does it show the class icon fallback.
struct AvatarImageView: View {
    @Environment(GameDataCache.self) private var cache
    @Environment(\.displayScale) private var displayScale

    let skinKey: String?
    let characterClass: CharacterClass
    let size: CGFloat
    /// Stable seed (e.g. character id) used to pick a deterministic pool portrait when
    /// the primary skinKey cannot be resolved. If nil, falls through to the class icon.
    var deterministicSeed: String? = nil
    /// The class-icon fallback sits on a navy plate in lists and tiles. On a
    /// painted scene (a reward card's illustration) the plate reads as a pasted
    /// square, so the scene passes false and gets the emblem cut out.
    var showsFallbackPlate: Bool = true
    /// In a portrait frame's window: fill the given space, the figure standing
    /// large on the bottom edge (`HeadroomPortrait`) instead of a cropped
    /// `size`×`size` square. A cutout paints nothing behind itself: the caller
    /// puts the room there.
    var standsInFrame: Bool = false

    @State private var resolvedImage: UIImage?
    @State private var isLoading = false

    var body: some View {
        let resolvedKey = cache.skinImageKey(for: skinKey)
        if let image = resolvedImage ?? AssetManager.shared.image(forKey: resolvedKey) {
            renderedImage(image, key: resolvedKey)
        } else if let poolKey = classPoolKey,
                  let poolImage = AssetManager.shared.image(forKey: poolKey) {
            // Deterministic class-based pool fallback
            renderedImage(poolImage, key: nil)
                // A skin that is only on the server still replaces it.
                .task { await fetchSkin() }
        } else if isLoading {
            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .fill(DarkFantasyTheme.bgTertiary)
                .frame(width: size, height: size)
                .overlay {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.textTertiary)
                        .scaleEffect(0.6)
                }
        } else {
            fallbackIcon
        }
    }

    // MARK: - Rendered Image

    @ViewBuilder
    private func renderedImage(_ image: UIImage, key: String?) -> some View {
        if key != nil, LargeHeroPortrait.isNeeded(points: standsInFrame ? size * HeadroomPortrait.maxScale : size, displayScale: displayScale) {
            SharpHeroPortrait(key: key, small: image) { picture($0) }
        } else {
            picture(image)
        }
    }

    @ViewBuilder
    private func picture(_ image: UIImage) -> some View {
        if standsInFrame {
            HeadroomPortrait(image: image)
        } else {
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipped()
        }
    }

    // MARK: - Class Pool Fallback

    /// Resolved asset key from the per-class skin pool, picked deterministically by seed.
    private var classPoolKey: String? {
        deterministicSeed.map(Self.poolKey)
    }

    private static func poolKey(_ seed: String) -> String {
        heroPortraitPool[stableHash(seed) % heroPortraitPool.count]
    }

    /// The picture this view shows from the app itself, for a caller that has to know
    /// whether it is a cutout.
    static func bundled(_ skinKey: String?, seed: String, cache: GameDataCache) -> UIImage? {
        AssetManager.shared.image(forKey: cache.skinImageKey(for: skinKey))
            ?? AssetManager.shared.image(forKey: poolKey(seed))
    }

    /// Unified pool of bundled hero portraits used as random-but-stable avatars for
    /// opponents that do not have a dedicated skin. Sourced from `Assets.xcassets/Skins/`
    /// (`hero_portrait_01` … `hero_portrait_16`) — see `docs/07_ui_ux/ASSET_CONSISTENCY_AUDIT.md`.
    ///
    /// The pool is class-agnostic by design: backend bots often don't carry a gender/
    /// class-appropriate skin key, and deterministic seed-hash picking keeps the same
    /// opponent id → same portrait across sessions, so varying per class adds no value.
    ///
    /// 16 portraits is enough for visual variety on any
    /// single Arena/Leaderboard screen (≤ 6 opponents visible) while keeping bundle
    /// size small. If you grow this, bump the last index here and add matching
    /// imagesets under `Assets.xcassets/Skins/`.
    private static let heroPortraitPool: [String] = (1...16).map {
        String(format: "hero_portrait_%02d", $0)
    }

    /// Stable djb2 hash — unlike Swift's `String.hashValue`, this is deterministic across
    /// process launches, so the same character always gets the same portrait.
    private static func stableHash(_ s: String) -> Int {
        var h = 5381
        for scalar in s.unicodeScalars {
            h = ((h << 5) &+ h) &+ Int(scalar.value)
        }
        return abs(h)
    }

    // MARK: - Class Icon Fallback

    private var fallbackIcon: some View {
        // Show class icon instead of generic shield when no avatar is available
        ZStack {
            if showsFallbackPlate {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                    .fill(DarkFantasyTheme.bgTertiary)
            }
            Image(characterClass.iconAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size * (showsFallbackPlate ? 0.5 : 0.7), height: size * (showsFallbackPlate ? 0.5 : 0.7))
                .foregroundStyle(DarkFantasyTheme.textTertiary)
        }
        .frame(width: size, height: size)
            .task { await fetchSkin() }
    }

    /// Try to fetch from network in background
    private func fetchSkin() async {
        let resolvedKey = cache.skinImageKey(for: skinKey)
        let resolvedURL = cache.skinImageURL(for: skinKey)?.absoluteString
        guard resolvedKey != nil || resolvedURL != nil else { return }

        isLoading = true
        resolvedImage = await AssetManager.shared.fetchIfNeeded(
            key: resolvedKey,
            url: resolvedURL
        )
        isLoading = false
    }
}
