//
//  DiceRunePower.swift
//  Hexbound
//
//  What a rune does to the face it sits in (Art, 2026-12-28: "the die with a rune
//  should look cooler, the face could glow, depending on the rune, and in a fight
//  it should be seen at once"). Every rune belongs to one of nine powers; its veins
//  (`rune-veins-<power>`, painted, white) grow over the frame out of the stone's
//  corner, and code gives them the colour and the light. Looks only: the server
//  knows nothing of it.
//
//  Drawn by `DiceFaceArt` (the 3D table, the lair) and `DiceDieView` (2D).
//

import UIKit

enum DiceRunePower: String, CaseIterable, Sendable {
    case ember, blood, venom, shadow, arcane, frost, stone, life, storm

    var veinsAsset: String { "rune-veins-\(rawValue)" }

    /// The light. Nine colours that stay apart on the crimson panel and on the blue one.
    var color: UIColor {
        switch self {
        case .ember: return UIColor(red: 1.00, green: 0.44, blue: 0.08, alpha: 1)
        case .blood: return UIColor(red: 1.00, green: 0.10, blue: 0.13, alpha: 1)
        case .venom: return UIColor(red: 0.67, green: 1.00, blue: 0.14, alpha: 1)
        case .shadow: return UIColor(red: 0.78, green: 0.70, blue: 1.00, alpha: 1)
        case .arcane: return UIColor(red: 0.69, green: 0.33, blue: 1.00, alpha: 1)
        case .frost: return UIColor(red: 0.59, green: 0.94, blue: 1.00, alpha: 1)
        case .stone: return UIColor(red: 1.00, green: 0.80, blue: 0.33, alpha: 1)
        case .life: return UIColor(red: 0.31, green: 1.00, blue: 0.59, alpha: 1)
        case .storm: return UIColor(red: 0.38, green: 0.57, blue: 1.00, alpha: 1)
        }
    }

    /// The hot middle of a vein: the colour this far on its way to white. Blood stays red.
    var core: CGFloat { self == .blood ? 0.12 : 0.5 }

    var coreColor: UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r + (1 - r) * core, green: g + (1 - g) * core, blue: b + (1 - b) * core, alpha: 1)
    }
}

/// A rune's power and how strongly it shows: a Great rune takes the opposite corner too.
struct DiceRuneSign: Hashable, Sendable {
    let power: DiceRunePower
    var isGreat = false
    /// The stone's box as a share of the face (0.4 till 2026-12-28; Art: "the rune gets lost, very dark").
    static let stoneShare: CGFloat = 0.52
    /// Lesser 0.85, path 1, great 1.2.
    var strength: CGFloat = 1

    /// By the stone's own asset, `rune-<class>-<slug>`; nil for a bare face.
    init?(asset: String?) {
        guard let asset, asset.hasPrefix("rune-") else { return nil }
        let slug = asset.split(separator: "-").dropFirst(2).joined(separator: "-")
        switch slug {
        case "wrath", "flame", "meteor", "challenge": power = .ember
        case "blade", "frenzy", "headsman", "beast", "bloodletting", "riposte": power = .blood
        case "venom", "reaper": power = .venom
        case "dagger", "shadowstrike", "evasion", "smoke", "vanish": power = .shadow
        case "mana", "barrier", "mirror", "flow", "time": power = .arcane
        case "frost": power = .frost
        case "mail", "bulwark", "oath", "ram", "stone", "wall", "unbreakable", "bastion": power = .stone
        case "endurance", "fortify", "thorns": power = .life
        case "spark", "earthshatter": power = .storm
        default: power = .arcane   // a new rune shines before it is given a power
        }
        switch slug {
        case "beast", "oath", "vanish", "reaper", "meteor", "time", "bastion", "earthshatter":
            isGreat = true
            strength = 1.2
        case "frenzy", "bulwark", "headsman", "shadowstrike", "riposte", "venom", "flame", "flow", "frost",
             "challenge", "wall", "unbreakable":
            strength = 1
        default:
            strength = 0.85
        }
    }
}

/// The veins with their light: see-through over a flat face, on black for the 3D table,
/// where it is what shines.
enum DiceRuneLight {
    /// Painted once for each sign and size (2D). The 3D faces keep their own textures.
    @MainActor private static var cache: [Key: UIImage] = [:]

    private struct Key: Hashable, Sendable {
        let sign: DiceRuneSign
        let px: Int
        init(_ sign: DiceRuneSign, side: CGFloat) {
            self.sign = sign
            px = max(16, Int(side.rounded()))
        }
    }

    /// What `paint` has made, `side` pixels square.
    @MainActor
    static func image(_ sign: DiceRuneSign, side: CGFloat) -> UIImage? { cache[Key(sign, side: side)] }

    /// Paints what is missing, off the main thread: a vein's light is two wide blurs, and the frame
    /// that showed a die for the first time used to wait for them.
    @MainActor
    static func paint(_ signs: Set<DiceRuneSign>, side: CGFloat) async {
        let missing = signs.map { Key($0, side: side) }.filter { cache[$0] == nil }
        guard !missing.isEmpty else { return }
        let made = await Task.detached(priority: .userInitiated) { missing.map { ($0, picture($0.sign, px: CGFloat($0.px))) } }.value
        for (key, picture) in made { cache[key] = picture }
    }

    private nonisolated static func picture(_ sign: DiceRuneSign, px: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        // See-through: a blend mode on black does not get past the mask of the die's tile.
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: px, height: px), format: format).image { ctx in
            draw(sign, side: px, in: ctx.cgContext)
        }
    }

    /// Adds the lit veins to a picture `side` pixels square.
    nonisolated static func draw(_ sign: DiceRuneSign, side: CGFloat, in g: CGContext) {
        guard let art = UIImage(named: sign.power.veinsAsset) else { return }
        let veins = tinted(art, sign.power.coreColor, side: side)
        let rect = CGRect(x: 0, y: 0, width: side, height: side)
        func grow(_ share: CGFloat) {
            // Wide light, close light, then the ink itself.
            for (blur, alpha) in [(0.11, 1.0), (0.035, 0.9)] as [(CGFloat, CGFloat)] {
                g.saveGState()
                g.setBlendMode(.plusLighter)
                g.setShadow(offset: .zero, blur: side * blur,
                            color: sign.power.color.withAlphaComponent(min(1, alpha * sign.strength)).cgColor)
                veins.draw(in: rect, blendMode: .plusLighter, alpha: 0.45 * share * sign.strength)
                g.restoreGState()
            }
        }
        grow(1)
        guard sign.isGreat else { return }
        g.saveGState()
        g.translateBy(x: side, y: side)
        g.rotate(by: .pi)
        grow(0.8)
        g.restoreGState()
    }

    /// Dulls what lies under the veins, so their colour does not wash out on pale metal.
    nonisolated static func dull(_ sign: DiceRuneSign, side: CGFloat, in g: CGContext) {
        guard let art = UIImage(named: sign.power.veinsAsset) else { return }
        let dark = tinted(art, .black, side: side)
        let rect = CGRect(x: 0, y: 0, width: side, height: side)
        func lay() {
            g.saveGState()
            g.setShadow(offset: .zero, blur: side * 0.06, color: UIColor.black.cgColor)
            dark.draw(in: rect, blendMode: .normal, alpha: 0.75)
            g.restoreGState()
        }
        lay()
        guard sign.isGreat else { return }
        g.saveGState()
        g.translateBy(x: side, y: side)
        g.rotate(by: .pi)
        lay()
        g.restoreGState()
    }

    /// A picture's shape in one colour.
    nonisolated static func tinted(_ art: UIImage, _ color: UIColor, side: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let size = CGSize(width: side, height: side)
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            art.draw(in: CGRect(origin: .zero, size: size))
            color.setFill()
            ctx.fill(CGRect(origin: .zero, size: size), blendMode: .sourceIn)
        }
    }
}
