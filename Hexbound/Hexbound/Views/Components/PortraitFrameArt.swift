import SwiftUI

/// A painted portrait frame (docs/06_game_systems/PORTRAIT_FRAMES.md).
///
/// The server owns the catalog, prices and ownership; the client only knows how
/// to draw a key it ships art for. Each frame is two assets in
/// `PortraitFrames/`: the painted arch, and its window as a mask, both on the
/// same canvas. `window` is where the portrait sits, as fractions of that
/// canvas; every window is 1.14 tall per unit of width — the duel arch
/// (`DiceBattleView.portraitAspect`).
struct PortraitFrameArt: Equatable, Sendable {
    let key: String
    /// Canvas height ÷ width.
    let aspect: CGFloat
    /// Portrait window, fractions of the canvas.
    let window: CGRect

    var imageName: String { "portrait-frame-\(key)" }
    var maskName: String { "portrait-frame-\(key)-mask" }

    /// Measured from the art (scripts: User/Frames/frames.json).
    static let all: [String: PortraitFrameArt] = {
        func art(_ key: String, _ aspect: CGFloat, _ x0: CGFloat, _ x1: CGFloat, _ y0: CGFloat, _ y1: CGFloat) -> PortraitFrameArt {
            PortraitFrameArt(key: key, aspect: aspect, window: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
        }
        let list = [
            // Everyone's frame until they wear another (null on the server).
            art(PortraitFrameArt.standardKey, 1.1150, 0.1313, 0.8687, 0.1270, 0.8810),
            art("iron-warden", 1.1696, 0.1320, 0.8687, 0.1684, 0.8865),
            art("bone-carver", 1.1591, 0.1272, 0.8728, 0.1468, 0.8801),
            art("dragon-hoard", 1.2524, 0.1193, 0.8800, 0.2138, 0.9064),
            art("fungal-grotto", 1.1516, 0.1432, 0.8568, 0.1889, 0.8952),
            art("frozen-abyss", 1.1806, 0.1432, 0.8561, 0.1853, 0.8738),
            art("infernal-throne", 1.2095, 0.1464, 0.8523, 0.1807, 0.8459),
            art("arena-gold", 1.3352, 0.1576, 0.8417, 0.2028, 0.7870),
            art("arena-diamond", 1.1926, 0.1367, 0.8625, 0.1881, 0.8816),
            art("arena-grandmaster", 1.3523, 0.1027, 0.8966, 0.1819, 0.8514),
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.key, $0) })
    }()

    /// The plain wood-and-iron arch every hero, bot and boss wears by default.
    /// Not in the server catalog: a null (or unknown) frame reads as this one.
    static let standardKey = "standard"

    static var standard: PortraitFrameArt {
        all[standardKey] ?? PortraitFrameArt(key: standardKey, aspect: 1.115,
                                             window: CGRect(x: 0.1313, y: 0.127, width: 0.7374, height: 0.754))
    }

    static func named(_ key: String?) -> PortraitFrameArt? {
        guard let key else { return nil }
        return all[key]
    }

    /// What a fighter actually wears: their frame, else the standard one.
    static func worn(_ key: String?) -> PortraitFrameArt {
        named(key) ?? standard
    }

    /// How far the art runs past the window above and below, in window widths.
    var spillAbove: CGFloat { window.minY * aspect / window.width }
    var spillBelow: CGFloat { (1 - window.maxY) * aspect / window.width }

    /// The canvas size that puts the window exactly on a `tile`-sized portrait,
    /// and the offset of the canvas centre from the tile centre.
    func layout(forTile tile: CGSize) -> (size: CGSize, offset: CGSize) {
        let w = tile.width / window.width
        let h = w * aspect
        let dx = (0.5 - window.midX) * w
        let dy = (0.5 - window.midY) * h
        return (CGSize(width: w, height: h), CGSize(width: dx, height: dy))
    }
}

extension View {
    /// Puts a painted frame around a portrait tile of `tile` size: the portrait is
    /// cut to the frame's window and the arch is drawn over it, spilling past the
    /// tile (ornaments, crest). Layout size is unchanged.
    func portraitFrame(_ art: PortraitFrameArt, tile: CGSize) -> some View {
        let l = art.layout(forTile: tile)
        return self
            .mask {
                Image(art.maskName)
                    .resizable()
                    .frame(width: l.size.width, height: l.size.height)
                    .offset(l.offset)
            }
            .overlay {
                Image(art.imageName)
                    .resizable()
                    .frame(width: l.size.width, height: l.size.height)
                    .offset(l.offset)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

/// One frame as a picker tile: the whole painted canvas at `width`, with the
/// hero's portrait in its window.
struct PortraitFrameThumb<Portrait: View>: View {
    let art: PortraitFrameArt
    var width: CGFloat = 84
    @ViewBuilder var portrait: () -> Portrait

    var body: some View {
        let w = width
        let h = width * art.aspect
        ZStack {
            portrait()
                .frame(width: w * art.window.width, height: h * art.window.height)
                .clipped()
                .position(x: w * art.window.midX, y: h * art.window.midY)
                .frame(width: w, height: h)
                .mask { Image(art.maskName).resizable() }
            Image(art.imageName)
                .resizable()
                .accessibilityHidden(true)
        }
        .frame(width: w, height: h)
    }
}

/// How a portrait sits in a frame's window. The hero is never cut at the top
/// (Art, 2026-12-18: heads, horns and hair stay whole) and fills the window
/// (Art, 2026-12-24: "the hero is very small in the avatar, a lot of space above").
///
/// A cutout is enlarged until its own top edge nears the arch, at most
/// `maxScale`, and stands on the bottom edge: the shoulders run off the sides.
/// Nothing is painted behind it, so the caller's room shows
/// (`HeroClassScene`, a boss's pit). A portrait with its own painted backdrop is
/// fitted to the width, the headroom being the flat colour of its top edge.
///
/// Bosses and mobs are not on the heroes' avatar grid: their art runs to the
/// picture's edges, with the head off to one side. `underArch` seats them by
/// their outline instead (`PortraitFit.archSeat`; Art, 2026-12-24: the skeleton
/// "stands out from all the others").
struct HeadroomPortrait: View {
    let image: UIImage
    var underArch = false

    /// The most a small figure grows over the window's width.
    static let maxScale: CGFloat = 1.34
    /// Air kept between the figure and the window's top, as a share of its width.
    private static let topAir: CGFloat = 0.07

    /// Drawn width ÷ window width.
    static func scale(figureTop: CGFloat, imageAspect: CGFloat, windowAspect: CGFloat) -> CGFloat {
        // A wide creature would lose its sides.
        guard imageAspect >= 0.95, figureTop < 1 else { return 1 }
        return min(maxScale, max(1, (windowAspect - topAir) / (imageAspect * (1 - figureTop))))
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let aspect = image.size.width > 0 ? image.size.height / image.size.width : 1
            let fit = image.portraitFit
            if fit.hasBackdrop && !underArch {
                ZStack(alignment: .bottom) {
                    Color(uiColor: image.topEdgeColor)
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: w, height: w * aspect)
                        .mask {
                            LinearGradient(
                                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12)],
                                startPoint: .top, endPoint: .bottom
                            )
                        }
                }
                .frame(width: w, height: h, alignment: .bottom)
                .clipped()
            } else {
                let seat = underArch ? fit.archSeat(imageAspect: aspect, windowAspect: w > 0 ? h / w : 1) : nil
                let drawn = w * (seat?.scale ?? Self.scale(figureTop: fit.figureTop, imageAspect: aspect,
                                                           windowAspect: w > 0 ? h / w : 1))
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: drawn, height: drawn * aspect)
                    .mask { cutMask(fit) }
                    .offset(x: w * (seat?.shift ?? 0), y: seat == nil ? 0 : w * PortraitFit.sink)
                    .frame(width: w, height: h, alignment: .bottom)
                    .clipped()
            }
        }
    }
}

extension HeadroomPortrait {
    /// Art chopped off flat at its canvas edge (a wing, a cloud) shows a ruler
    /// line once it is seated inside the window: that side fades out instead.
    @ViewBuilder
    fileprivate func cutMask(_ fit: PortraitFit) -> some View {
        if underArch, fit.cutLeft != nil || fit.cutRight != nil || fit.cutTop != nil {
            let fade: CGFloat = 0.07
            let left = fit.cutLeft ?? -fade
            let right = fit.cutRight ?? 1 + fade
            let top = fit.cutTop ?? -fade
            LinearGradient(colors: [.clear, .black],
                           startPoint: UnitPoint(x: left, y: 0.5), endPoint: UnitPoint(x: left + fade, y: 0.5))
                .mask(LinearGradient(colors: [.black, .clear],
                                     startPoint: UnitPoint(x: right - fade, y: 0.5), endPoint: UnitPoint(x: right, y: 0.5)))
                .mask(LinearGradient(colors: [.clear, .black],
                                     startPoint: UnitPoint(x: 0.5, y: top), endPoint: UnitPoint(x: 0.5, y: top + fade)))
        } else {
            Rectangle()
        }
    }
}

/// What `HeadroomPortrait` needs to know about a picture.
final class PortraitFit: Sendable {
    /// Where the figure starts, as a share of the picture's height.
    let figureTop: CGFloat
    /// The picture has its own painted backdrop (its top edge is opaque).
    let hasBackdrop: Bool
    /// The figure's outline, row by row: its left and right ends from the
    /// picture's middle and the row's top from the picture's foot (0…1).
    private let outline: [Row]
    /// Sides where the art was chopped off flat, as shares of the picture; nil = whole.
    let cutLeft: CGFloat?
    let cutRight: CGFloat?
    let cutTop: CGFloat?

    struct Row: Sendable {
        let left: CGFloat
        let right: CGFloat
        let top: CGFloat
    }

    /// How far a figure seated under the arch sinks behind the sill, as a share
    /// of the window's width: the ragged foot of a bust stays out of sight.
    static let sink: CGFloat = 0.03

    init(figureTop: CGFloat, hasBackdrop: Bool, outline: [Row] = [],
         cutLeft: CGFloat? = nil, cutRight: CGFloat? = nil, cutTop: CGFloat? = nil) {
        self.figureTop = figureTop
        self.hasBackdrop = hasBackdrop
        self.outline = outline
        self.cutLeft = cutLeft
        self.cutRight = cutRight
        self.cutTop = cutTop
    }

    /// The largest size, and the least step aside, at which the outline stays
    /// inside the arch and, from the chest up, between the posts (shoulders may
    /// run behind them). Shares of the window's width.
    func archSeat(imageAspect: CGFloat, windowAspect: CGFloat) -> (scale: CGFloat, shift: CGFloat) {
        let radius: CGFloat = 0.5
        let sideAir: CGFloat = 0.03
        let topAir: CGFloat = 0.05
        let maxShift: CGFloat = 0.16
        let springLine = windowAspect - radius
        let chest: CGFloat = 0.5

        var scale = HeadroomPortrait.maxScale
        while scale > 0.7 {
            var low = -maxShift
            var high = maxShift
            for row in outline {
                let y = row.top * imageAspect * scale - Self.sink
                if y > windowAspect - topAir { low = 1; high = -1; break }
                guard y > chest else { continue }
                let rise = max(0, y - springLine)
                let reach = radius - sideAir
                let half = max(0, reach * reach - rise * rise).squareRoot()
                low = max(low, -half - row.left * scale)
                high = min(high, half - row.right * scale)
            }
            if low <= high { return (scale, min(max(0, low), high)) }
            scale -= 0.02
        }
        return (0.7, 0)
    }
}

extension UIImage {
    private static let edgeColors = NSCache<UIImage, UIColor>()
    private static let portraitFits = NSCache<UIImage, PortraitFit>()

    /// Measured once per image (one 64×64 draw) and cached.
    var portraitFit: PortraitFit {
        if let hit = Self.portraitFits.object(forKey: self) { return hit }
        var fit = PortraitFit(figureTop: 0, hasBackdrop: false)
        let side = 64
        var px = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = px.withUnsafeMutableBytes { buffer -> Bool in
            guard let cg = cgImage,
                  let ctx = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        if drawn {
            // Solid pixels per row, top row first; a lone spark is not the figure.
            let solid: [[Int]] = (0..<side).map { y in (0..<side).filter { px[(y * side + $0) * 4 + 3] > 64 } }
            let top = solid.firstIndex { $0.count >= 2 } ?? 0
            let unit = CGFloat(side)
            let outline: [PortraitFit.Row] = solid.enumerated().compactMap { y, row in
                guard row.count >= 2, let first = row.first, let last = row.last else { return nil }
                return PortraitFit.Row(left: CGFloat(first) / unit - 0.5, right: CGFloat(last + 1) / unit - 0.5,
                                       top: 1 - CGFloat(y) / unit)
            }
            // A flat run of solid cells on the outermost row or column = a cut side.
            let flat = 13
            let columns = (0..<side).map { x in solid.filter { $0.contains(x) }.count }
            let left = columns.firstIndex { $0 >= 2 } ?? 0
            let right = columns.lastIndex { $0 >= 2 } ?? side - 1
            fit = PortraitFit(
                figureTop: CGFloat(top) / unit,
                hasBackdrop: solid[0].count > side * 3 / 4,
                outline: outline,
                cutLeft: columns[left] >= flat ? CGFloat(left) / unit : nil,
                cutRight: columns[right] >= flat ? CGFloat(right + 1) / unit : nil,
                cutTop: solid[top].count >= flat ? CGFloat(top) / unit : nil
            )
        }
        Self.portraitFits.setObject(fit, forKey: self)
        return fit
    }

    /// The average colour of the top 3 % of the image — a portrait's backdrop.
    /// Measured once per image (one 1×1 draw) and cached.
    var topEdgeColor: UIColor {
        if let hit = Self.edgeColors.object(forKey: self) { return hit }
        var color = UIColor(DarkFantasyTheme.bgSecondary)
        if let cg = cgImage {
            let strip = max(1, cg.height * 3 / 100)
            if let top = cg.cropping(to: CGRect(x: 0, y: 0, width: cg.width, height: strip)) {
                var px = [UInt8](repeating: 0, count: 4)
                let space = CGColorSpaceCreateDeviceRGB()
                if let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                       space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                    ctx.interpolationQuality = .medium
                    ctx.draw(top, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                    let a = CGFloat(px[3]) / 255
                    if a > 0.05 {
                        color = UIColor(red: CGFloat(px[0]) / 255 / a, green: CGFloat(px[1]) / 255 / a,
                                        blue: CGFloat(px[2]) / 255 / a, alpha: 1)
                    }
                }
            }
        }
        Self.edgeColors.setObject(color, forKey: self)
        return color
    }
}
