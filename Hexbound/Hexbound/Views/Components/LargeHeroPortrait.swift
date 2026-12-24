import ImageIO
import SwiftUI

/// The big copy of a bundled look (`PremiumAvatarsLarge/<skin_key>-large`, 1440 px WebP).
///
/// `PremiumAvatars` keeps 768 px, enough up to about 256 pt. On the Appearance stage the
/// hero is some 480 pt wide, and the small copy came out blurred there (Art, 2026-12-24).
/// The big copy is a data asset: lists and medallions never decode it, only a portrait
/// drawn larger than the small copy can carry.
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
        return await Task.detached(priority: .userInitiated) {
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
