import ImageIO
import SwiftUI

/// The big copy of a bundled look (`PremiumAvatarsLarge/<skin_key>-large`, 1440 px WebP).
///
/// `PremiumAvatars` keeps 768 px, enough up to about 256 pt. On the Appearance stage the
/// hero is some 480 pt wide, and the small copy came out blurred there (Art, 2026-12-24).
/// The big copy is a data asset: lists and medallions never decode it, only a portrait
/// drawn larger than the small copy can carry.
///
/// Most big copies are not in the app download: their datasets carry an
/// On-Demand Resources tag, one per origin and gender (`HeroLargePacks`). Until
/// the pack lands (or with no network) the small copy stays on screen. The two
/// looks per origin that `ForgeCrowdCast` stands nearest are untagged, because
/// the forge is shown on first launch.
enum LargeHeroPortrait {
    /// Side of the small copy, in pixels.
    static let smallPixels: CGFloat = 768

    /// A few of them only: one takes about 8 MB decoded.
    nonisolated(unsafe) private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 6
        return cache
    }()

    /// Whether a portrait `points` wide is stretched past the small copy.
    static func isNeeded(points: CGFloat, displayScale: CGFloat) -> Bool {
        points * displayScale > smallPixels * 1.1
    }

    static func cached(_ key: String?) -> UIImage? {
        guard let key else { return nil }
        return cache.object(forKey: key as NSString)
    }

    /// Off the main thread: decoding takes longer than a frame.
    static func load(_ key: String) async -> UIImage? {
        if let hit = cached(key) { return hit }
        if let image = await decodeAndCache(key) { return image }
        guard await HeroLargePacks.shared.access(key) else { return nil }
        return await decodeAndCache(key)
    }

    private static func decodeAndCache(_ key: String) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            guard let image = decode(key) else { return nil }
            cache.setObject(image, forKey: key as NSString)
            return image
        }.value
    }

    /// Nil for a look that has no big copy in the bundle.
    nonisolated static func decode(_ key: String) -> UIImage? {
        guard let data = NSDataAsset(name: "\(key)-large")?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(
                  source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
              ) else { return nil }
        return UIImage(cgImage: image)
    }
}

/// The On-Demand Resources packs that hold the big copies.
@MainActor
final class HeroLargePacks {
    static let shared = HeroLargePacks()

    /// Requests are held for the whole session: the system may purge a
    /// pack's files once its request is released.
    private var held: [String: NSBundleResourceRequest] = [:]
    private var inFlight: [String: NSBundleResourceRequest] = [:]
    private var waiting: [String: [CheckedContinuation<Bool, Never>]] = [:]

    /// "demon_f_ashen_valkyrie" → "hero-large-demon-f". Must match the
    /// `on-demand-resource-tags` that `scripts/avatar_grid.py` writes.
    static func tag(for key: String) -> String? {
        let parts = key.split(separator: "_")
        guard parts.count > 2,
              ["human", "orc", "skeleton", "demon", "dogfolk"].contains(parts[0]),
              ["m", "f"].contains(parts[1]) else { return nil }
        return "hero-large-\(parts[0])-\(parts[1])"
    }

    /// Fetches the pack of `key`. False if it has none or it did not arrive.
    func access(_ key: String) async -> Bool {
        guard let tag = Self.tag(for: key) else { return false }
        if held[tag] != nil { return true }
        return await withCheckedContinuation { done in
            waiting[tag, default: []].append(done)
            guard inFlight[tag] == nil else { return }
            let request = NSBundleResourceRequest(tags: [tag])
            request.loadingPriority = NSBundleResourceRequestLoadingPriorityUrgent
            inFlight[tag] = request
            request.beginAccessingResources { error in
                let arrived = error == nil
                Task { @MainActor in HeroLargePacks.shared.finish(tag, arrived: arrived) }
            }
        }
    }

    private func finish(_ tag: String, arrived: Bool) {
        let request = inFlight.removeValue(forKey: tag)
        if arrived { held[tag] = request }
        for done in waiting.removeValue(forKey: tag) ?? [] { done.resume(returning: arrived) }
    }
}

/// Draws the small copy at once and swaps in the big one as soon as it is decoded.
struct SharpHeroPortrait<Content: View>: View {
    let key: String?
    let small: UIImage
    @ViewBuilder let content: (UIImage) -> Content

    @State private var large: UIImage?
    @State private var largeKey: String?

    var body: some View {
        content(shown)
            .task(id: key) {
                guard let key, let image = await LargeHeroPortrait.load(key), !Task.isCancelled else { return }
                large = image
                largeKey = key
            }
    }

    private var shown: UIImage {
        if let large, largeKey == key { return large }
        return LargeHeroPortrait.cached(key) ?? small
    }
}
