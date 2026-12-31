//
//  DiceMaterials.swift
//  Hexbound
//
//  What the 3D table and the card that breaks over it are made of.
//
//  A number set on a material (a roughness, a metal, a tint with no picture under it) makes it a kind
//  of its own, and for every new kind the engine builds a shader. It builds one at a time, and the main
//  thread waits for all that were asked for before: on a simulator the first fight stood still for a
//  third of a second to a whole one at the felt, at the blood, at the first burnt chip in the middle of
//  a crit, at the card before it broke. The same number given as a picture, one white dot times the
//  number, looks the same to the last pixel and is the kind the engine has ready.
//
//  Three kinds are left that it has to build: a flat picture with a mask, a stain cut out by its mask,
//  and a lacquered card. `ready()` asks for them behind the curtain, one after another, with time for
//  the engine between them. Only the main thread may ask: from another one RealityKit ends the game.
//

import RealityKit
import UIKit

@MainActor
enum DiceMaterials {
    /// A surface with a picture on it.
    static func painted(_ picture: TextureResource, tint: UIColor = .white, roughness: Float, metallic: Float = 0) -> PhysicallyBasedMaterial {
        surface(tint, .init(picture), roughness, metallic)
    }

    /// A surface of one colour.
    static func solid(_ color: UIColor, roughness: Float, metallic: Float = 0) -> PhysicallyBasedMaterial {
        surface(color, dot, roughness, metallic)
    }

    /// The loser's card under its varnish.
    static func lacquered(_ picture: TextureResource) -> PhysicallyBasedMaterial {
        var material = painted(picture, roughness: 0.55, metallic: 0.05)
        material.clearcoat = .init(scale: 0.35, texture: dot)
        material.clearcoatRoughness = .init(scale: 0.25, texture: dot)
        return material
    }

    /// What lies flat on the board and is seen only where its mask is white.
    static func stain(_ picture: TextureResource, mask: TextureResource) -> PhysicallyBasedMaterial {
        var material = painted(picture, roughness: 0.3)
        material.blending = .transparent(opacity: .init(scale: 1, texture: .init(mask)))
        // Cut the empty texels out: see-through alone still lets the highlight and
        // the room's reflection light the whole plane (the pale squares).
        material.opacityThreshold = 0.5
        return material
    }

    /// Lit by nothing and seen as far as its mask lets it.
    static func flat(_ color: UIColor, _ picture: TextureResource? = nil, mask: TextureResource, scale: Float = 1) -> UnlitMaterial {
        var material = UnlitMaterial(color: color)
        if let picture { material.color = .init(tint: color, texture: .init(picture)) }
        material.blending = .transparent(opacity: .init(scale: scale, texture: .init(mask)))
        return material
    }

    /// What glows by itself in one colour.
    static func glow(_ color: UIColor) async -> PhysicallyBasedMaterial.EmissiveColor {
        guard let ember = await speck(color, .color) else { return .init(color: color) }
        return .init(texture: .init(ember))
    }

    private static func surface(_ tint: UIColor, _ picture: MaterialParameters.Texture?, _ roughness: Float, _ metallic: Float) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: tint, texture: picture)
        material.roughness = .init(scale: roughness, texture: dot)
        material.metallic = .init(scale: metallic, texture: dot)
        return material
    }

    // MARK: Ahead of time

    private static var preparing: Task<Void, Never>?

    /// The kinds the engine has to build, ready before a blow asks for them.
    static func ready() async {
        let work = preparing ?? Task {
            guard let white else { return }
            let kinds: [@MainActor () -> Void] = [
                { _ = UnlitMaterial() },
                { _ = flat(.white, mask: white) },
                { _ = stain(white, mask: white) },
                { _ = lacquered(white) },
            ]
            for ask in kinds {
                ask()
                // It builds them on threads of its own meanwhile.
                try? await Task.sleep(for: .milliseconds(180))
            }
        }
        preparing = work
        await work.value
    }

    // MARK: One white dot

    /// Whatever it is multiplied by is what one gets.
    private static let dot: MaterialParameters.Texture? = white.map { .init($0) }
    private static let white = paint(.white).flatMap { try? TextureResource.generate(from: $0, options: .init(semantic: .raw)) }

    private static func speck(_ color: UIColor, _ semantic: TextureResource.Semantic) async -> TextureResource? {
        guard let picture = paint(color) else { return nil }
        return await TextureResource.made(from: picture, semantic)
    }

    private static func paint(_ color: UIColor) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        let square = CGRect(x: 0, y: 0, width: 4, height: 4)
        return UIGraphicsImageRenderer(size: square.size, format: format).image { ctx in
            color.setFill()
            ctx.fill(square)
        }.cgImage
    }
}
