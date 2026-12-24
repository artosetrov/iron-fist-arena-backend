//
//  DiceFaceArt.swift
//  Hexbound
//
//  Face textures for the 3D dice: the same pieces DiceDieView stacks in 2D
//  (skin frame, attack/guard panel, class emblem, socketed rune stone),
//  flattened into one image per face. The corners are filled with the die
//  body colour so the art plane can stay opaque.
//

import RealityKit
import UIKit

@MainActor
enum DiceFaceArt {
    private static var cache: [Face: TextureResource] = [:]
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
    }

    /// Texture of a face; painted on the spot unless `prepare` has done it.
    static func texture(_ face: Face) -> TextureResource? {
        if let hit = cache[face] { return hit }
        return store(face, image(face, panel: panel(face)).cgImage)
    }

    /// Paints the missing faces side by side off the main thread, then hands
    /// them to the GPU. The fight's own looks are known only once the server
    /// names the match, so this runs behind the closed curtain.
    static func prepare(_ faces: Set<Face>) async {
        let missing = faces.filter { cache[$0] == nil }
        guard !missing.isEmpty else { return }
        let jobs = missing.map { ($0, panel($0)) }
        let painted = await withTaskGroup(of: (Face, UIImage).self) { group in
            for (face, panel) in jobs {
                group.addTask(priority: .userInitiated) { (face, image(face, panel: panel)) }
            }
            var out: [(Face, UIImage)] = []
            for await one in group { out.append(one) }
            return out
        }
        for (face, picture) in painted where cache[face] == nil { store(face, picture.cgImage) }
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

            // Class emblem — every emblem carries equal area on its canvas.
            let emblemSide = pixels * DiceLook.emblemScale
            let emblemRect = CGRect(x: (pixels - emblemSide) / 2, y: (pixels - emblemSide) / 2,
                                    width: emblemSide, height: emblemSide)
            ctx.cgContext.saveGState()
            ctx.cgContext.setShadow(offset: CGSize(width: pixels * 0.006, height: pixels * 0.016), blur: pixels * 0.024,
                                    color: UIColor.black.withAlphaComponent(0.75).cgColor)
            UIImage(named: look.emblemAsset(face.zone))?.draw(in: emblemRect)
            ctx.cgContext.restoreGState()

            if let runeAsset, let rune = UIImage(named: runeAsset) {
                let w = pixels * 0.38, h = pixels * 0.42
                let runeRect = CGRect(x: pixels - w - pixels * 0.01, y: pixels - h - pixels * 0.01, width: w, height: h)
                ctx.cgContext.saveGState()
                ctx.cgContext.setShadow(offset: CGSize(width: 0, height: pixels * 0.008), blur: pixels * 0.015,
                                        color: UIColor.black.withAlphaComponent(0.85).cgColor)
                rune.draw(in: runeRect)
                ctx.cgContext.restoreGState()
            }
        }
    }
}
