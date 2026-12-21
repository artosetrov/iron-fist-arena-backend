//
//  DiceLook.swift
//  Hexbound
//
//  How a fighter's dice look in one match: a random frame skin and the
//  zone emblems of the fighter's class. Purely cosmetic — the server never
//  sees it, and it changes no odds.
//
//  • Skin: one of six frames, picked per match and per fighter from a stable
//    hash, so the same match always looks the same (replays, reconnects).
//    Both dice of a fighter share the skin.
//  • Emblems: head / chest / legs drawn for the fighter's class
//    (`dice-emblem-<class>-<zone>`). Every emblem sits on the same square
//    canvas with the same opaque area, so they weigh the same on a face.
//  • Attack vs guard is told by the code-drawn panel (DicePanelArt), not by
//    the frame, so it reads the same on every skin.
//
//  Spec: claude/DICE_SKINS_CLASS_EMBLEMS_2026-12-09.md (project docs)
//

import UIKit

enum DiceSkin: String, CaseIterable, Sendable {
    case ironEmber = "iron-ember"
    case boneCarver = "bone-carver"
    case obsidianVein = "obsidian-vein"
    case dragonHoard = "dragon-hoard"
    case frostbound
    case voidShard = "void-shard"

    /// Frame tile of a die face (Assets.xcassets/DiceSkins; the original
    /// Iron & Ember tiles keep their names).
    func tileAsset(_ kind: DiceKind) -> String {
        switch self {
        case .ironEmber: return kind.tileAsset
        default: return "dice-skin-\(rawValue)-\(kind == .attack ? "attack" : "guard")"
        }
    }

    /// The die body — the metal, bone or stone around the face art.
    func bodyColor(_ kind: DiceKind) -> UIColor {
        let rgb: (CGFloat, CGFloat, CGFloat)
        switch (self, kind) {
        case (.ironEmber, .attack): rgb = (0.25, 0.16, 0.12)
        case (.ironEmber, .guardDie): rgb = (0.14, 0.16, 0.23)
        case (.boneCarver, .attack): rgb = (0.45, 0.37, 0.25)
        case (.boneCarver, .guardDie): rgb = (0.38, 0.38, 0.36)
        case (.obsidianVein, _): rgb = (0.08, 0.08, 0.09)
        case (.dragonHoard, .attack): rgb = (0.42, 0.30, 0.12)
        case (.dragonHoard, .guardDie): rgb = (0.30, 0.31, 0.33)
        case (.frostbound, _): rgb = (0.42, 0.52, 0.60)
        case (.voidShard, _): rgb = (0.14, 0.10, 0.20)
        }
        return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
    }

    /// How shiny the body material is (RealityKit metallic / roughness).
    var bodyMetallic: Float {
        switch self {
        case .ironEmber, .dragonHoard: return 0.6
        case .obsidianVein, .frostbound: return 0.3
        case .boneCarver, .voidShard: return 0.05
        }
    }

    var bodyRoughness: Float {
        switch self {
        case .obsidianVein: return 0.15
        case .frostbound: return 0.25
        case .ironEmber, .dragonHoard: return 0.38
        case .boneCarver, .voidShard: return 0.7
        }
    }

    /// The tile's inner panel, as a fraction of the tile side (left/top,
    /// right/bottom). Measured on the shipped art; the code-drawn panel
    /// covers exactly this area.
    var panelBox: (lo: CGFloat, hi: CGFloat) {
        switch self {
        case .ironEmber: return (0.232, 0.778)
        case .voidShard: return (0.152, 0.838)
        case .frostbound: return (0.171, 0.830)
        default: return (0.178, 0.830)
        }
    }

    /// Stable pick for one fighter in one match. FNV-1a, so the result does
    /// not change between launches (Swift's `hashValue` does).
    static func pick(matchId: String, fighterId: String) -> DiceSkin {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in "\(matchId)|\(fighterId)".utf8 {
            h ^= UInt64(byte)
            h = h &* 0x0000_0100_0000_01B3
        }
        return allCases[Int(h % UInt64(allCases.count))]
    }
}

/// Everything that decides how one fighter's dice are drawn.
struct DiceLook: Hashable, Sendable {
    var skin: DiceSkin
    var characterClass: CharacterClass

    /// Hero → Dice and anywhere without a match: the classic frame.
    static func standard(_ characterClass: CharacterClass) -> DiceLook {
        DiceLook(skin: .ironEmber, characterClass: characterClass)
    }

    static let `default` = DiceLook.standard(.warrior)

    func emblemAsset(_ zone: DiceZone) -> String {
        "dice-emblem-\(characterClass.rawValue)-\(zone.rawValue)"
    }

    /// Side of the emblem as a share of the face. The emblem art already
    /// carries its own padding (equal area per emblem), so one size fits all.
    static let emblemScale: CGFloat = 0.72 // 0.60 read small on the 3D faces (Art, 2026-12-21)
}
