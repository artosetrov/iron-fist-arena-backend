//
//  DuelHalls.swift
//  Hexbound
//
//  The rooms a dice duel is fought in (Art, 2026-12-27: "the background behind the
//  table and the heroes is black, let's make something cool and custom"). The rival's
//  hall stands behind the far side of the board, yours behind the near one; whoever
//  wins fills the screen with his. No hall worn: the class's own room. A dungeon
//  boss fights in his lair. The board lies over all of it, and every hall has its own
//  nests for the dice (`DiceTableScene.feltImage`).
//
//  One picture per hall (`DuelHalls/duel-hall-<key>`, 402 × 715 units, all drawn to one
//  layout): the far wall with the slab their name lies on, the floor, the near wall
//  with yours. `DuelHallLayout` stretches its bands so the slabs land under the
//  columns on every phone. Art's rules for a new one: the wall behind a hero is flat
//  (no niche, no arch: he hangs there in his own frame), the slabs stay empty.
//  Most pictures are On-Demand Resources; the class rooms and the first two lairs are
//  in the app and stand in until a pack lands.
//

import ImageIO
import SwiftUI
import UIKit

// MARK: - Which hall

enum DuelHall {
    /// The halls inside the app itself; the same list is untagged in the asset catalog.
    static let inTheApp: Set = [
        "class-warrior", "class-rogue", "class-mage", "class-tank", "training-camp", "desecrated-catacombs",
    ]

    static func room(of characterClass: CharacterClass?) -> String {
        "class-\((characterClass ?? .warrior).rawValue)"
    }

    /// Where a fighter stands: the hall he wears, else his class's room.
    static func key(of fighter: FighterProfile?) -> String {
        if let hall = fighter?.hall, light[hall] != nil { return hall }
        return room(of: fighter?.characterClass)
    }

    /// The place's own hall when he is no hero; nil = a hero's.
    static func place(_ type: InteractiveOpponentType, dungeonId: String?) -> String? {
        switch type {
        case .pvp, .bot:
            return nil
        case .dungeonBoss, .worldBeast, .questBoss:
            let lair = dungeonId?.replacingOccurrences(of: "_", with: "-")
            return lair.flatMap { light[$0] != nil ? $0 : nil } ?? "desecrated-catacombs"
        case .dungeonRush, .descent:
            return "ribs"
        }
    }

    /// What stands there until the hall's pack is on the phone.
    static func standIn(for type: InteractiveOpponentType, fighter: FighterProfile?) -> String {
        type == .pvp || type == .bot ? room(of: fighter?.characterClass) : "desecrated-catacombs"
    }

    // MARK: Light

    enum Air { case ember, snow, dust, mote, spore, bubble }

    /// The light and matter of a painting, not interface colours: the colour of its fire,
    /// what floats in the air, and where it burns on the far and the near wall
    /// (x, y, width in the picture's units).
    struct Light {
        let color: Color
        let ink: UIColor
        let air: Air
        let far: [CGRect]
        let near: [CGRect]

        init(
            _ rgba: (Double, Double, Double, Double), _ air: Air,
            _ far: [(Double, Double, Double)], _ near: [(Double, Double, Double)]
        ) {
            color = Color(red: rgba.0 / 255, green: rgba.1 / 255, blue: rgba.2 / 255).opacity(rgba.3)
            ink = UIColor(red: rgba.0 / 255, green: rgba.1 / 255, blue: rgba.2 / 255, alpha: 1)
            self.air = air
            self.far = far.map { CGRect(x: $0.0, y: $0.1, width: $0.2, height: $0.2) }
            self.near = near.map { CGRect(x: $0.0, y: $0.1, width: $0.2, height: $0.2) }
        }
    }

    static func light(of key: String) -> Light { light[key] ?? .init((255, 140, 40, 0.75), .dust, [], []) }

    private static let light: [String: Light] = [
        "class-warrior": Light((255, 140, 40, 0.75), .ember, [], [(383, 659, 140)]),
        "class-rogue": Light((120, 255, 140, 0.55), .dust, [(118, 40, 130)], []),
        "class-mage": Light((160, 90, 255, 0.7), .mote, [(140, 10, 70), (195, 10, 70), (350, 10, 70)], [(17, 641, 90), (383, 641, 90), (180, 463, 70)]),
        "class-tank": Light((255, 140, 40, 0.75), .dust, [], []),
        "cell": Light((255, 215, 120, 0.6), .dust, [], [(378, 641, 100)]),
        "barracks": Light((255, 140, 40, 0.75), .dust, [(250, 38, 150)], []),
        "chapel": Light((160, 90, 255, 0.7), .dust, [(90, 10, 100), (200, 10, 100), (310, 10, 100)], [(18, 641, 120), (385, 641, 120), (190, 459, 100), (350, 453, 120)]),
        "warcamp": Light((255, 140, 40, 0.75), .ember, [], [(365, 686, 140)]),
        "crypt": Light((80, 190, 255, 0.7), .snow, [], [(30, 611, 160), (375, 611, 160)]),
        "inferno": Light((255, 90, 20, 0.8), .ember, [(143, 68, 120), (313, 60, 120)], [(45, 691, 110), (270, 647, 170)]),
        "sanctum": Light((90, 150, 255, 0.65), .mote, [(345, 52, 100), (392, 60, 70)], [(22, 646, 140), (382, 646, 140)]),
        "war-chamber": Light((255, 140, 40, 0.75), .ember, [(108, 18, 90), (222, 18, 90), (345, 18, 90)], [(16, 651, 160), (386, 651, 160)]),
        "throne": Light((255, 215, 120, 0.6), .dust, [(115, 38, 120), (298, 38, 120)], [(14, 611, 120), (386, 611, 120)]),
        "hoard": Light((255, 215, 120, 0.6), .ember, [(80, 40, 130), (336, 40, 130)], []),
        "training-camp": Light((255, 140, 40, 0.75), .ember, [], [(380, 646, 120)]),
        "desecrated-catacombs": Light((160, 90, 255, 0.7), .dust, [(140, 14, 80), (258, 14, 80), (352, 14, 80)], [(10, 636, 100), (390, 636, 100)]),
        "volcanic-forge": Light((255, 90, 20, 0.8), .ember, [(125, 28, 80), (300, 28, 80), (372, 78, 100)], [(370, 645, 110), (290, 465, 220), (20, 465, 80)]),
        "fungal-grotto": Light((120, 255, 140, 0.55), .spore, [], []),
        "scorched-mines": Light((255, 90, 20, 0.8), .ember, [(150, 42, 80), (270, 30, 70)], [(352, 641, 100)]),
        "frozen-abyss": Light((80, 190, 255, 0.7), .snow, [], []),
        "realm-of-light": Light((255, 215, 120, 0.6), .mote, [(200, 12, 90)], [(383, 651, 120)]),
        "shadow-realm": Light((160, 90, 255, 0.7), .mote, [(215, 170, 100), (330, 170, 90)], [(20, 691, 100), (385, 691, 100), (60, 466, 90)]),
        "abyssal-depths": Light((90, 240, 210, 0.6), .bubble, [], []),
        "ribs": Light((255, 215, 120, 0.6), .mote, [(136, 12, 80), (256, 12, 80), (356, 12, 80)], [(12, 641, 110), (390, 641, 110)]),
        "clockwork-citadel": Light((110, 200, 255, 0.7), .ember, [], [(90, 651, 90), (330, 681, 90)]),
        "infernal-throne": Light((255, 90, 20, 0.8), .ember, [(120, 90, 110)], [(60, 641, 140), (325, 641, 140), (60, 481, 90)]),
        "butcher": Light((255, 215, 120, 0.6), .dust, [], []),
        "sewers": Light((120, 255, 140, 0.55), .bubble, [(70, 60, 110)], [(70, 501, 110)]),
        "tavern": Light((255, 140, 40, 0.75), .ember, [(52, 42, 110), (342, 32, 100)], [(380, 646, 110)]),
        "plague": Light((120, 255, 140, 0.55), .dust, [], [(128, 631, 90)]),
        "witch": Light((90, 240, 210, 0.6), .spore, [], [(375, 621, 160)]),
        "library": Light((255, 215, 120, 0.6), .ember, [(48, 14, 80), (122, 14, 80), (252, 14, 80), (372, 14, 80)], []),
        "spider": Light((160, 90, 255, 0.7), .dust, [], []),
        "tomb": Light((255, 215, 120, 0.6), .mote, [], []),
        "thorns": Light((90, 150, 255, 0.65), .mote, [(60, 16, 120)], []),
        "baths": Light((255, 50, 50, 0.65), .ember, [(132, 22, 100), (284, 22, 100)], [(60, 621, 110), (375, 621, 110)]),
        "storm": Light((80, 190, 255, 0.7), .mote, [(95, 70, 190)], []),
        "mirrors": Light((90, 150, 255, 0.65), .mote, [], []),
        "hides": Light((255, 215, 120, 0.6), .dust, [], []),
        "eyes": Light((225, 215, 90, 0.45), .spore, [(138, 100, 90)], [(45, 541, 90), (360, 681, 90)]),
        "dragon": Light((255, 90, 20, 0.8), .ember, [(110, 100, 150)], [(60, 541, 130)]),
        "blood-moon": Light((255, 50, 50, 0.65), .ember, [(150, 38, 200)], [(25, 641, 120), (385, 641, 120)]),
    ]
}

/// One key for each side of a fight: the two halls, or the nests round the dice.
struct DuelHallPair: Equatable {
    var foe: String
    var mine: String
}

// MARK: - Layout

/// Where a hall's bands go on this screen.
struct DuelHallLayout: Equatable, Sendable {
    let size: CGSize
    /// The slabs' leading edge.
    let slabX: CGFloat
    /// Their slab and yours, top and bottom.
    let far: ClosedRange<CGFloat>
    let near: ClosedRange<CGFloat>

    /// The picture's own size and lines: the slab's edge; the far slab, the foot of the
    /// far wall, the top of the near one, the near slab.
    static let art = CGSize(width: 402, height: 715)
    private static let xs: [CGFloat] = [0, 172, 402]
    private static let ys: [CGFloat] = [0, 46, 156, 216, 460, 516, 622, 715]

    /// Top of the near wall.
    var ledge: CGFloat { near.lowerBound - 50 }

    private var toX: [CGFloat] { [0, slabX, size.width] }
    private var toY: [CGFloat] {
        [0, far.lowerBound, far.upperBound, far.upperBound + 46, ledge, near.lowerBound, near.upperBound, size.height]
    }

    private static func map(_ value: CGFloat, _ from: [CGFloat], _ to: [CGFloat]) -> CGFloat {
        let i = max(0, min(from.count - 2, (from.lastIndex { $0 <= value } ?? 0)))
        return to[i] + (value - from[i]) / (from[i + 1] - from[i]) * (to[i + 1] - to[i])
    }

    /// A point of the picture on the screen.
    func point(_ p: CGPoint) -> CGPoint {
        CGPoint(x: Self.map(p.x, Self.xs, toX), y: Self.map(p.y, Self.ys, toY))
    }

    /// The pieces to draw: a part of the picture (0…1) and where it goes.
    var tiles: [(from: CGRect, to: CGRect)] {
        var out: [(from: CGRect, to: CGRect)] = []
        for row in 0..<(Self.ys.count - 1) {
            for column in 0..<(Self.xs.count - 1) {
                let from = CGRect(
                    x: Self.xs[column] / Self.art.width, y: Self.ys[row] / Self.art.height,
                    width: (Self.xs[column + 1] - Self.xs[column]) / Self.art.width,
                    height: (Self.ys[row + 1] - Self.ys[row]) / Self.art.height
                )
                let to = CGRect(x: toX[column], y: toY[row],
                                width: toX[column + 1] - toX[column], height: toY[row + 1] - toY[row])
                if to.width > 0, to.height > 0 { out.append((from, to)) }
            }
        }
        return out
    }
}

// MARK: - Pictures

enum DuelHallArt {
    /// The hall laid out for this screen, off the main thread; nil = not on the phone yet.
    static func room(_ key: String, layout: DuelHallLayout, scale: CGFloat) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { draw(key, layout: layout, scale: scale) }.value
    }

    private nonisolated static func draw(_ key: String, layout: DuelHallLayout, scale: CGFloat) -> UIImage? {
        guard layout.size.width > 0, layout.size.height > 0, let art = decode("duel-hall-\(key)") else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        // No wide colour: it would double the memory of a full screen.
        format.preferredRange = .standard
        let w = CGFloat(art.width), h = CGFloat(art.height)
        func snap(_ v: CGFloat) -> CGFloat { (v * scale).rounded() / scale }
        return UIGraphicsImageRenderer(size: layout.size, format: format).image { ctx in
            ctx.cgContext.interpolationQuality = .high
            for tile in layout.tiles {
                let part = CGRect(x: tile.from.minX * w, y: tile.from.minY * h,
                                  width: tile.from.width * w, height: tile.from.height * h).integral
                guard let piece = art.cropping(to: part) else { continue }
                let x = snap(tile.to.minX), y = snap(tile.to.minY)
                UIImage(cgImage: piece).draw(in: CGRect(x: x, y: y, width: snap(tile.to.maxX) - x, height: snap(tile.to.maxY) - y))
            }
        }
    }

    /// The far hall as it hangs all through the fight: cut along the tear, down to its longest tooth.
    static func torn(_ room: UIImage, at y: CGFloat) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { () -> UIImage? in
            let size = CGSize(width: room.size.width, height: min(room.size.height, y + TornEdge.reach))
            guard size.width > 0, size.height > 0 else { return nil }
            let format = UIGraphicsImageRendererFormat()
            format.scale = room.scale
            format.opaque = false
            format.preferredRange = .standard
            return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                ctx.cgContext.addPath(TornEdge(y: y).path(in: CGRect(origin: .zero, size: room.size)).cgPath)
                ctx.cgContext.clip()
                room.draw(at: .zero)
            }.preparingForDisplay()
        }.value
    }

    /// The border a hall lays round a die's place on the board. All are in the app.
    nonisolated static func nest(_ key: String) -> UIImage? {
        (decode("duel-nest-\(key)") ?? decode("duel-nest-class-warrior")).map { UIImage(cgImage: $0) }
    }

    private nonisolated static func decode(_ name: String) -> CGImage? {
        guard let data = NSDataAsset(name: name)?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}

/// The halls that are not in the app download: one On-Demand Resources tag each,
/// `duel-hall-<key>`, some 350 KB.
@MainActor
final class DuelHallPacks {
    static let shared = DuelHallPacks()

    /// Held for the session: the system may delete a pack once its request ends.
    private var held: [String: NSBundleResourceRequest] = [:]
    private var inFlight: [String: NSBundleResourceRequest] = [:]
    private var waiting: [String: [CheckedContinuation<Bool, Never>]] = [:]

    /// Brings a hall to the phone. False if it did not come (offline, no space).
    func fetch(_ key: String) async -> Bool {
        if DuelHall.inTheApp.contains(key) || held[key] != nil { return true }
        return await withCheckedContinuation { done in
            waiting[key, default: []].append(done)
            guard inFlight[key] == nil else { return }
            let request = NSBundleResourceRequest(tags: ["duel-hall-\(key)"])
            request.loadingPriority = NSBundleResourceRequestLoadingPriorityUrgent
            inFlight[key] = request
            request.beginAccessingResources { error in
                let arrived = error == nil
                Task { @MainActor in DuelHallPacks.shared.finish(key, arrived: arrived) }
            }
        }
    }

    private func finish(_ key: String, arrived: Bool) {
        let request = inFlight.removeValue(forKey: key)
        if arrived { held[key] = request }
        for done in waiting.removeValue(forKey: key) ?? [] { done.resume(returning: arrived) }
    }
}

// MARK: - The rooms behind the board

struct DuelHallsView: View {
    let halls: DuelHallPair
    /// Shown until a hall's pack lands.
    let standIns: DuelHallPair
    let layout: DuelHallLayout
    /// Where the two halls meet, under the board.
    let seam: CGFloat
    /// The fight is over: his hall fills the screen.
    let winner: DuelSide?
    /// Who has just been hit: the other one's hall flares.
    let foeHit: Bool
    let mineHit: Bool

    private struct Room: Equatable {
        let key: String
        let image: UIImage
    }

    @State private var foe: Room?
    @State private var mine: Room?
    /// The far hall cut along the tear. A mask over a room with fires and embers in it had the whole
    /// screen drawn aside in every frame; it is only needed while the halls move, at the end.
    @State private var torn: Room?
    /// The winner as the halls show him: a moment after `winner`, once the far hall is whole again.
    @State private var filling: DuelSide?
    /// Whose hall nobody sees any more: the winner's has filled the screen.
    @State private var gone: DuelSide?
    @Environment(\.displayScale) private var displayScale

    private struct Order: Equatable {
        let key: String
        let standIn: String
        let layout: DuelHallLayout
        /// The far hall is cut along it.
        var seam: CGFloat = 0
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            DarkFantasyTheme.bgAbyss
            if let mine {
                // What lies under the far hall is not drawn, while it lies there.
                let hidden = winner == nil && torn != nil ? max(0, seam - TornEdge.reach) : 0
                room(mine, flares: foeHit && winner == nil)
                    .offset(y: -hidden)
                    .frame(width: layout.size.width, height: layout.size.height - hidden, alignment: .topLeading)
                    .clipped()
                    .offset(y: hidden)
                    .opacity(gone == .player ? 0 : 1)
                    .transition(.opacity)
            }
            if let foe {
                if winner == nil, let torn {
                    room(torn, flares: mineHit, isTorn: true)
                        .transition(.opacity)
                } else {
                    room(foe, flares: mineHit && winner == nil)
                        .clipShape(TornEdge(y: edge))
                        .opacity(gone == .enemy ? 0 : 1)
                        .transition(.opacity)
                }
                TornEdge(y: edge, isLine: true)
                    .stroke(DarkFantasyTheme.bgAbyss.opacity(0.85), lineWidth: 5)
            }
            shades
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .animation(.easeOut(duration: 0.35), value: foe)
        .animation(.easeOut(duration: 0.35), value: mine)
        .animation(.timingCurve(0.6, 0, 0.2, 1, duration: 0.95).delay(0.3), value: filling)
        .task(id: winner) {
            // One frame with the far hall whole and still where it was, and it moves.
            if winner != nil { try? await Task.sleep(for: .milliseconds(50)) }
            filling = winner
            gone = nil
            guard let winner else { return }
            try? await Task.sleep(for: .seconds(1.4))
            if !Task.isCancelled { gone = winner == .player ? .enemy : .player }
        }
        .task(id: Order(key: halls.foe, standIn: standIns.foe, layout: layout, seam: seam)) {
            await hang(halls.foe, standIn: standIns.foe) { room in
                let cut = await DuelHallArt.torn(room.image, at: seam)
                guard !Task.isCancelled else { return }
                torn = cut.map { Room(key: room.key, image: $0) }
                foe = room
            }
        }
        .task(id: Order(key: halls.mine, standIn: standIns.mine, layout: layout)) {
            await hang(halls.mine, standIn: standIns.mine) { mine = $0 }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var edge: CGFloat {
        switch filling {
        case .none: seam
        case .enemy: layout.size.height + 40
        case .player: -40
        }
    }

    /// The hall if it is here, else what stands in for it, and then the hall.
    private func hang(_ key: String, standIn: String, _ put: (Room) async -> Void) async {
        if let image = await DuelHallArt.room(key, layout: layout, scale: displayScale) {
            guard !Task.isCancelled else { return }
            return await put(Room(key: key, image: image))
        }
        if let image = await DuelHallArt.room(standIn, layout: layout, scale: displayScale) {
            guard !Task.isCancelled else { return }
            await put(Room(key: standIn, image: image))
        }
        guard await DuelHallPacks.shared.fetch(key), !Task.isCancelled,
              let image = await DuelHallArt.room(key, layout: layout, scale: displayScale), !Task.isCancelled else { return }
        await put(Room(key: key, image: image))
    }

    /// `isTorn`: the far hall down to the tear, which is in its picture. Its near wall's fires burn past
    /// it, its embers are cut off there, and its flare has the tear's own shape.
    private func room(_ room: Room, flares: Bool, isTorn: Bool = false) -> some View {
        let light = DuelHall.light(of: room.key)
        return ZStack(alignment: .topLeading) {
            Image(uiImage: room.image)
            ForEach(Array((isTorn ? light.far : light.far + light.near).enumerated()), id: \.offset) { index, spot in
                HallGlow(color: light.color, width: spot.width, beat: 1.1 + Double(index % 3) * 0.35)
                    .position(layout.point(spot.origin))
            }
            HallAir(kind: light.air, ink: light.ink)
                .frame(width: layout.size.width, height: layout.size.height)
                .frame(height: isTorn ? seam : layout.size.height, alignment: .top)
                .clipped()
            Group {
                if isTorn { TornEdge(y: seam).fill(light.color) } else { light.color }
            }
            .opacity(flares ? 0.45 : 0)
            .blendMode(.plusLighter)
            .animation(.easeOut(duration: flares ? 0.06 : 0.4), value: flares)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }

    /// The clock and the buttons read over any wall.
    private var shades: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.7), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: layout.far.lowerBound + 10)
            Spacer(minLength: 0)
            LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                .frame(height: max(0, layout.size.height - layout.near.upperBound))
        }
    }
}

/// The far hall ends in a torn edge.
private struct TornEdge: Shape {
    var y: CGFloat
    /// The tear alone, not the hall over it.
    var isLine = false

    var animatableData: CGFloat {
        get { y }
        set { y = newValue }
    }

    private static let teeth: [CGFloat] = [4, -9, 6, -5, 11, -7, 3, -11, 8, -4, 9, -8, 2]
    /// The longest of them, and a hair.
    static let reach: CGFloat = 12

    func path(in rect: CGRect) -> Path {
        // Past the screen there is nothing left to tear: a plain frame needs no mask.
        if !isLine, y - Self.reach >= rect.maxY { return Path(rect) }
        var p = Path()
        let step = rect.width / CGFloat(Self.teeth.count - 1)
        let tear = Self.teeth.enumerated().map { i, tooth in
            CGPoint(x: rect.maxX - CGFloat(i) * step, y: isLine ? y + tooth : max(rect.minY, y + tooth))
        }
        p.addLines(tear)
        guard !isLine else { return p }
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

/// A fire on the wall, breathing.
private struct HallGlow: View {
    let color: Color
    let width: CGFloat
    let beat: Double
    @State private var isHigh = false

    var body: some View {
        RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: width * 0.34)
            .frame(width: width, height: width)
            .opacity(isHigh ? 0.6 : 0.28)
            .blendMode(.plusLighter)
            .onAppear { withAnimation(.easeInOut(duration: beat).repeatForever(autoreverses: true)) { isHigh = true } }
            .onDisappear { withAnimation(nil) { isHigh = false } }
    }
}

/// Embers, snow, dust, spores or bubbles over the whole hall. Core Animation moves
/// them: no view body runs per frame.
private struct HallAir: UIViewRepresentable {
    let kind: DuelHall.Air
    let ink: UIColor

    func makeUIView(context: Context) -> AirView {
        let view = AirView()
        view.fill(kind, ink: ink)
        return view
    }

    func updateUIView(_ view: AirView, context: Context) { view.fill(kind, ink: ink) }

    final class AirView: UIView {
        override class var layerClass: AnyClass { CAEmitterLayer.self }
        private var filled: DuelHall.Air?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let air = layer as? CAEmitterLayer else { return }
            air.emitterPosition = CGPoint(x: bounds.midX, y: bounds.midY)
            air.emitterSize = bounds.size
        }

        func fill(_ kind: DuelHall.Air, ink: UIColor) {
            guard filled != kind, let air = layer as? CAEmitterLayer else { return }
            filled = kind
            let cell = CAEmitterCell()
            cell.contents = Self.dot
            cell.color = (kind == .snow ? UIColor(white: 0.94, alpha: 1) : ink).withAlphaComponent(0.8).cgColor
            cell.alphaSpeed = -0.18
            cell.emissionRange = .pi / 5
            // The dot is 16 pt: scale is its size over that.
            switch kind {
            case .ember: (cell.birthRate, cell.lifetime, cell.velocity, cell.scale) = (7, 4, 34, 0.2); cell.emissionLongitude = -.pi / 2
            case .spore: (cell.birthRate, cell.lifetime, cell.velocity, cell.scale) = (5, 6, 16, 0.26); cell.emissionLongitude = -.pi / 2
            case .bubble: (cell.birthRate, cell.lifetime, cell.velocity, cell.scale) = (4, 5, 24, 0.4); cell.emissionLongitude = -.pi / 2
            case .snow: (cell.birthRate, cell.lifetime, cell.velocity, cell.scale) = (9, 6, 30, 0.24); cell.emissionLongitude = .pi / 2
            case .dust: (cell.birthRate, cell.lifetime, cell.velocity, cell.scale) = (4, 7, 5, 0.17); cell.emissionRange = .pi * 2
            case .mote: (cell.birthRate, cell.lifetime, cell.velocity, cell.scale) = (4, 6, 8, 0.22); cell.emissionRange = .pi * 2
            }
            cell.velocityRange = cell.velocity * 0.5
            cell.scaleRange = cell.scale * 0.5
            air.emitterShape = .rectangle
            air.emitterMode = .surface
            air.renderMode = kind == .snow || kind == .dust ? .unordered : .additive
            // The air is already full when the curtain parts.
            air.beginTime = CACurrentMediaTime() - 6
            air.emitterCells = [cell]
        }

        private static let dot: CGImage? = {
            let side: CGFloat = 16
            return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { ctx in
                let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
                guard let soft = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.25, 1]) else { return }
                let c = CGPoint(x: side / 2, y: side / 2)
                ctx.cgContext.drawRadialGradient(soft, startCenter: c, startRadius: 0, endCenter: c, endRadius: side / 2, options: [])
            }.cgImage
        }()
    }
}
