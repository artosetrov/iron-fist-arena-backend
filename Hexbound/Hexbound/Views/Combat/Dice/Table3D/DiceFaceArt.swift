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
    private static var cache: [String: TextureResource] = [:]
    private static let pixels: CGFloat = 384

    /// Body colour of a die — the metal, bone or stone around the face art.
    static func bodyColor(_ kind: DiceKind, look: DiceLook = .default) -> UIColor {
        look.skin.bodyColor(kind)
    }

    /// Texture for one server face (0…5) of a die, with its rune if any.
    static func texture(kind: DiceKind, serverFace: Int, runeAsset: String?, look: DiceLook) -> TextureResource? {
        let key = "\(kind.rawValue)|\(serverFace)|\(runeAsset ?? "-")|\(look.skin.rawValue)|\(look.characterClass.rawValue)"
        if let hit = cache[key] { return hit }
        guard let cg = image(kind: kind, serverFace: serverFace, runeAsset: runeAsset, look: look).cgImage else { return nil }
        guard let tex = try? TextureResource.generate(from: cg, options: .init(semantic: .color)) else { return nil }
        cache[key] = tex
        return tex
    }

    static func image(kind: DiceKind, serverFace: Int, runeAsset: String?, look: DiceLook) -> UIImage {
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
            let box = look.skin.panelBox
            let panelRect = CGRect(x: pixels * box.lo, y: pixels * box.lo,
                                   width: pixels * (box.hi - box.lo), height: pixels * (box.hi - box.lo))
            DicePanelArt.image(kind: kind, side: panelRect.width).draw(in: panelRect)

            // Class emblem — every emblem carries equal area on its canvas.
            let emblemSide = pixels * DiceLook.emblemScale
            let emblemRect = CGRect(x: (pixels - emblemSide) / 2, y: (pixels - emblemSide) / 2,
                                    width: emblemSide, height: emblemSide)
            ctx.cgContext.saveGState()
            ctx.cgContext.setShadow(offset: CGSize(width: pixels * 0.006, height: pixels * 0.016), blur: pixels * 0.024,
                                    color: UIColor.black.withAlphaComponent(0.75).cgColor)
            UIImage(named: look.emblemAsset(DiceZone.of(face: serverFace)))?.draw(in: emblemRect)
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
