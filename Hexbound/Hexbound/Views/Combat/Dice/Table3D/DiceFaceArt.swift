//
//  DiceFaceArt.swift
//  Hexbound
//
//  Face textures for the 3D dice: the same pieces DiceDieView stacks in 2D
//  (skin frame, attack/guard panel, class emblem, socketed rune stone),
//  flattened into one image per face. The corners are filled with the die
//  body colour so the art plane can stay opaque.
//

import Combine
import RealityKit
import UIKit

extension TextureResource {
    /// A texture made without the main thread. `generate` keeps it waiting till the GPU has taken the
    /// picture, and a fight opens with some hundred of them.
    static func made(from picture: CGImage, _ semantic: Semantic) async -> TextureResource? {
        let options = CreateOptions(semantic: semantic)
        if let texture = await TextureOrder().texture(from: picture, options: options) { return texture }
        return try? generate(from: picture, options: options)
    }
}

/// One texture asked for. An order nobody answers in a few seconds counts as refused.
@MainActor
private final class TextureOrder {
    private var request: AnyCancellable?
    private var waiter: CheckedContinuation<TextureResource?, Never>?

    func texture(from picture: CGImage, options: TextureResource.CreateOptions) async -> TextureResource? {
        await withCheckedContinuation { waiter in
            self.waiter = waiter
            request = TextureResource.generateAsync(from: picture, options: options)
                .receive(on: DispatchQueue.main)
                .sink(receiveCompletion: { _ in MainActor.assumeIsolated { self.answer(nil) } },
                      receiveValue: { texture in MainActor.assumeIsolated { self.answer(texture) } })
            Task {
                try? await Task.sleep(for: .seconds(4))
                answer(nil)
            }
        }
    }

    private func answer(_ texture: TextureResource?) {
        waiter?.resume(returning: texture)
        waiter = nil
        request = nil
    }
}

@MainActor
enum DiceFaceArt {
    private static var cache: [Face: TextureResource] = [:]
    /// What shines on a face with a rune, on black (`DiceRunePower`).
    private static var lights: [Face: TextureResource] = [:]
    private nonisolated static let pixels: CGFloat = 384

    /// Body colour of a die — the metal, bone or stone around the face art.
    static func bodyColor(_ kind: DiceKind, look: DiceLook = .default) -> UIColor {
        look.skin.bodyColor(kind)
    }

    /// One picture: a zone of one die of one look, with its rune if any. Two
    /// server faces share a zone, so bare faces share the picture too.
    struct Face: Hashable, Sendable {
        let kind: DiceKind
        let zone: DiceZone
        let runeAsset: String?
        let look: DiceLook

        init(kind: DiceKind, serverFace: Int, runeAsset: String?, look: DiceLook) {
            self.kind = kind
            zone = DiceZone.of(face: serverFace)
            self.runeAsset = runeAsset
            self.look = look
        }

        var sign: DiceRuneSign? { DiceRuneSign(asset: runeAsset) }
    }

    /// Texture of a face; painted on the spot unless `prepare` has done it.
    static func texture(_ face: Face) -> TextureResource? {
        if let hit = cache[face] { return hit }
        return store(face, image(face, panel: panel(face)).cgImage)
    }

    /// The light of the rune on a face; nil for a bare one.
    static func light(_ face: Face) -> TextureResource? {
        guard face.sign != nil else { return nil }
        if let hit = lights[face] { return hit }
        return storeLight(face, light(of: face)?.cgImage)
    }

    @discardableResult
    private static func storeLight(_ face: Face, _ picture: CGImage?) -> TextureResource? {
        guard let picture,
              let texture = try? TextureResource.generate(from: picture, options: .init(semantic: .color)) else { return nil }
        lights[face] = texture
        return texture
    }

    /// Paints the missing faces side by side off the main thread, then hands
    /// them to the GPU. The fight's own looks are known only once the server
    /// names the match, so this runs behind the closed curtain.
    static func prepare(_ faces: Set<Face>) async {
        // The faces of the last match are nobody's any more: every match deals its dice their looks anew,
        // and kept for good they pile up from fight to fight.
        cache = cache.filter { faces.contains($0.key) }
        lights = lights.filter { faces.contains($0.key) }
        let missing = faces.filter { cache[$0] == nil }
        guard !missing.isEmpty else { return }
        let jobs = missing.map { ($0, panel($0)) }
        let painted = await withTaskGroup(of: (Face, UIImage, UIImage?).self) { group in
            for (face, panel) in jobs {
                group.addTask(priority: .userInitiated) { (face, image(face, panel: panel), light(of: face)) }
            }
            var out: [(Face, UIImage, UIImage?)] = []
            for await one in group { out.append(one) }
            return out
        }
        await withTaskGroup(of: Void.self) { group in
            for (face, picture, light) in painted where cache[face] == nil {
                group.addTask { @MainActor in
                    if let picture = picture.cgImage, let texture = await TextureResource.made(from: picture, .color) { cache[face] = texture }
                    if let light = light?.cgImage, let texture = await TextureResource.made(from: light, .color) { lights[face] = texture }
                }
            }
        }
    }

    /// The same pictures as plain images, for a stage that isn't RealityKit (`LairScene`).
    static func pictures(_ faces: [Face]) async -> [CGImage] {
        let jobs = faces.map { ($0, panel($0)) }
        return await Task.detached(priority: .userInitiated) {
            jobs.compactMap { image($0.0, panel: $0.1).cgImage }
        }.value
    }

    @discardableResult
    private static func store(_ face: Face, _ picture: CGImage?) -> TextureResource? {
        guard let picture,
              let texture = try? TextureResource.generate(from: picture, options: .init(semantic: .color)) else { return nil }
        cache[face] = texture
        return texture
    }

    private static func panel(_ face: Face) -> UIImage {
        DicePanelArt.image(kind: face.kind, side: panelRect(face.look.skin).width)
    }

    private nonisolated static func panelRect(_ skin: DiceSkin) -> CGRect {
        let box = skin.panelBox
        return CGRect(x: pixels * box.lo, y: pixels * box.lo,
                      width: pixels * (box.hi - box.lo), height: pixels * (box.hi - box.lo))
    }

    private nonisolated static var emblemRect: CGRect {
        let side = pixels * DiceLook.emblemScale
        return CGRect(x: (pixels - side) / 2, y: (pixels - side) / 2, width: side, height: side)
    }

    /// The stone in its corner, in its own proportions.
    private nonisolated static func runeRect(_ stone: UIImage) -> CGRect {
        let box = pixels * DiceRuneSign.stoneShare
        let scale = box / max(stone.size.width, stone.size.height, 1)
        let w = stone.size.width * scale, h = stone.size.height * scale
        return CGRect(x: pixels * 0.99 - w, y: pixels * 0.99 - h, width: w, height: h)
    }

    /// The veins, a rim of the same light round the emblem, and the stone. The emblem is cut
    /// out: it is lit from behind. The stone burns by itself, or it is lost in the corner.
    private nonisolated static func light(of face: Face) -> UIImage? {
        guard let sign = face.sign else { return nil }
        let size = CGSize(width: pixels, height: pixels)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let g = ctx.cgContext
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            DiceRuneLight.draw(sign, side: pixels, in: g)
            if let art = UIImage(named: face.look.emblemAsset(face.zone)) {
                let dark = DiceRuneLight.tinted(art, .black, side: 256)
                for blur in [0.075, 0.04] as [CGFloat] {
                    g.saveGState()
                    g.setShadow(offset: .zero, blur: pixels * blur, color: sign.power.color.cgColor)
                    dark.draw(in: emblemRect)
                    g.restoreGState()
                }
            }
            if let name = face.runeAsset, let stone = UIImage(named: name) {
                let rect = runeRect(stone)
                parted(stone, in: rect, g)
                // Dark first: its pale sigil and its facets shine, the metal hardly does.
                DiceRuneLight.tinted(stone, .black, side: 256).draw(in: rect)
                stone.draw(in: rect, blendMode: .normal, alpha: 0.6)
            }
        }
    }

    /// A dark edge round the stone, so it stands off the bright veins.
    private nonisolated static func parted(_ stone: UIImage, in rect: CGRect, _ g: CGContext) {
        for blur in [0.07, 0.04, 0.02] as [CGFloat] {
            g.saveGState()
            g.setShadow(offset: .zero, blur: pixels * blur, color: UIColor.black.cgColor)
            stone.draw(in: rect)
            g.restoreGState()
        }
    }

    private nonisolated static func image(_ face: Face, panel: UIImage) -> UIImage {
        let kind = face.kind, look = face.look, runeAsset = face.runeAsset
        let size = CGSize(width: pixels, height: pixels)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            look.skin.bodyColor(kind).setFill()
            ctx.fill(rect)
            UIImage(named: look.skin.tileAsset(kind))?.draw(in: rect)

            // Attack / guard panel over the tile's own inner panel.
            panel.draw(in: panelRect(look.skin))

            // The rune's veins over the frame and the panel, under the emblem.
            if let sign = face.sign {
                DiceRuneLight.dull(sign, side: pixels, in: ctx.cgContext)
                light(of: face)?.draw(in: rect, blendMode: .screen, alpha: 1)
            }

            // Class emblem — every emblem carries equal area on its canvas.
            ctx.cgContext.saveGState()
            ctx.cgContext.setShadow(offset: CGSize(width: pixels * 0.006, height: pixels * 0.016), blur: pixels * 0.024,
                                    color: UIColor.black.withAlphaComponent(0.75).cgColor)
            UIImage(named: look.emblemAsset(face.zone))?.draw(in: emblemRect)
            ctx.cgContext.restoreGState()

            if let runeAsset, let rune = UIImage(named: runeAsset) {
                parted(rune, in: runeRect(rune), ctx.cgContext)
            }
        }
    }
}
