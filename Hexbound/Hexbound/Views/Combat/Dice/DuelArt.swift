//
//  DuelArt.swift
//  Hexbound
//
//  The pictures of a fight, unpacked before the blow that shows them. A picture that is drawn for
//  the first time is unpacked by the frame that draws it, on the main thread, and a blow draws many
//  at once: the shield, the burst, the sparks, the shards, the mark. Here they are unpacked in the
//  background while the curtain is shut, and once more when the server names the round's blows, for
//  an element nobody expected. The fight keeps them until it goes.
//

import SwiftUI
import UIKit

@MainActor
enum DuelArt {
    private static var ready: [String: UIImage] = [:]
    /// Asked for already: it is ready, or on its way.
    private static var asked: Set<String> = []
    /// Whose pictures these are. A rematch opens before the old fight has left the screen.
    private static var owner: ObjectIdentifier?

    /// The unpacked picture; until it is here, the catalog's own.
    static func image(_ name: String) -> Image {
        if let picture = ready[name] { return Image(uiImage: picture) }
        #if DEBUG
        if owner != nil { missed[name, default: 0] += 1 }
        #endif
        return Image(decorative: name)
    }

    #if DEBUG
    /// What a fight has drawn out of the catalog, and how often: it was not ready, or nobody had asked for it.
    private static var missed: [String: Int] = [:]

    static func takeMissed() -> [String: Int] {
        defer { missed = [:] }
        return missed
    }
    #endif

    static func unpack(_ names: [String], for fight: DiceBattleViewModel) {
        let its = ObjectIdentifier(fight)
        if owner != its { (owner, ready, asked) = (its, [:], []) }
        let wanted = names.filter { asked.insert($0).inserted }
        guard !wanted.isEmpty else { return }
        Task.detached(priority: .userInitiated) {
            for name in wanted {
                guard let picture = UIImage(named: name)?.unpacked() else { continue }
                await keep(picture, as: name, for: its)
            }
        }
    }

    private static func keep(_ picture: UIImage, as name: String, for fight: ObjectIdentifier) {
        if owner == fight { ready[name] = picture }
    }

    /// The fight is over.
    static func release(by fight: DiceBattleViewModel) {
        guard owner == ObjectIdentifier(fight) else { return }
        (owner, ready, asked) = (nil, [:], [])
    }

    // MARK: What a fight shows

    /// The elements in a round's blows and in what follows them.
    static func elements(in events: [DiceEvent]) -> Set<DiceStrikeElement> {
        Set(events.indices.compactMap { index -> DiceStrikeElement? in
            switch events[index].t {
            case "strike": return DiceBattleViewModel.strikeElement(at: index, in: events)
            case "dot": return DiceStrikeElement(effect: events[index].kind)
            case "rune": return RuneSpirit(events[index].rune)?.element ?? DiceStrikeElement(effect: events[index].fx)
            default: return nil
            }
        })
    }

    /// In every fight, whoever fights: the blood, the sparks, the stone and the greens of the stands.
    static let always: [String] = {
        var names = pictures(of: DiceStrikeElement.blood)
        names += ["fx-slash", "fx-sparks", "fx-ring", "fx-dust-1", "fx-dust-2", "fx-dust-3", "fx-crack-great"]
        names += ["fx-chip-1", "fx-chip-2", "fx-chip-3", "fx-chip-4"]
        names += ["crowd-tomato", "crowd-splat", "crowd-bone", "crowd-cabbage", "stands-rail", "dice-ribbon-iron"]
        return names + plates + health
    }()

    /// The metal of the verdicts and of the buttons (`ForgedPlate`), and the panel under the choice, the news
    /// and the shouts. A canvas loads a picture anew each time it draws it after a pause, and out of the
    /// catalog it is unpacked anew for that as well.
    private static let plates: [String] = {
        let metals = ["gold", "gold-pressed", "iron", "iron-pressed", "smoke", "smoke-pressed", "cobalt", "crimson", "ember",
                      "disabled", "smoke-disabled"]
        return ["fk-panel-sm", "fk-icon-iron", "fk-icon-iron-disabled"] + metals.flatMap { metal in ["l", "m", "r"].map { "fk-plate-\(metal)-\($0)" } }
    }()

    /// What a blow brings out on an HP bar.
    private static let health = ["hp-fill-empty", "hp-fill-neutral", "hp-fill-blood", "hp-fill-blood-low", "hp-fill-steel", "hp-cracks",
                                 "hp-fx-bleed-bottom", "hp-fx-burn-top", "hp-fx-frost-top", "hp-fx-frost-bottom", "hp-fx-ooze-top",
                                 "hp-fx-ooze-bottom"]

    /// A blow of this element: the burst, its great one, the shards, the marks.
    static func pictures(of element: DiceStrikeElement) -> [String] {
        var names = [element.burstAsset, element.greatAsset]
        for i in 0..<6 { names.append(element.bitAsset(i)) }
        for i in 0..<element.markVariants { names.append(element.markAsset(i)) }
        return names
    }

    /// The window the round's choice is made in. It opens anew every round, and so did its pictures.
    static let choice = ["round-stroke-strike", "round-stroke-guard", "round-chalk", "round-swords", "round-shield",
                         "round-shield-broken", "dice-zone-slash", "duel-shield", "ui-arrow-right", "focus-crystal",
                         "focus-crystal-empty", "focus-potion", "round-goblin", "round-goblin-legs", "round-goblin-snort"]

    /// A flat die: its frame, his emblems, the stones on its faces and their veins.
    static func pictures(of die: DiceKind, look: DiceLook, runes: [String?]) -> [String] {
        let stones = runes.compactMap { $0 }
        return [look.skin.tileAsset(die)] + DiceZone.allCases.map { look.emblemAsset($0) } + stones
            + stones.compactMap { DiceRuneSign(asset: $0)?.power.veinsAsset }
    }

    /// What this fighter holds up against a blow: his class's shield, and on it whatever covers the zone.
    static func pictures(of guarding: FighterProfile?, look: DiceLook) -> [String] {
        var names = [GuardShieldArt(look.characterClass).imageName]
        for zone in DiceZone.allCases {
            switch GuardCover(of: guarding, zone: zone, emblem: look.emblemAsset(zone)) {
            // Items are trimmed too, so they are unpacked by themselves (`ItemImageView.unpack`).
            case .gear: break
            case .bare(let name), .emblem(let name): names.append(name)
            }
        }
        return names
    }
}

extension UIImage {
    /// The picture in memory of its own, ready for the display. `preparingForDisplay` alone is not enough for a
    /// piece of a larger picture, and the catalog keeps its small ones on common sheets: whoever draws such a
    /// piece unpacks it, a canvas each time it loads it.
    nonisolated func unpacked() -> UIImage? {
        guard let packed = cgImage, let colors = CGColorSpace(name: CGColorSpace.sRGB),
              let paper = CGContext(data: nil, width: packed.width, height: packed.height, bitsPerComponent: 8, bytesPerRow: 0, space: colors,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return preparingForDisplay() }
        paper.setBlendMode(.copy)
        paper.draw(packed, in: CGRect(x: 0, y: 0, width: packed.width, height: packed.height))
        guard let pixels = paper.makeImage() else { return preparingForDisplay() }
        let own = UIImage(cgImage: pixels, scale: scale, orientation: imageOrientation).withRenderingMode(renderingMode)
        return own.preparingForDisplay() ?? own
    }
}
