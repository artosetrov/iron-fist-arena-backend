import SwiftUI

// MARK: - What stands where in the open world
//
// Points are world units: 1500 × 2000 over the painting, from its top-left.
// Art + prompts: docs/08_prompts/OPEN_WORLD_PROMPTS.md.

/// A dungeon on the map, or the dragon.
struct WorldPlace: Identifiable {
    /// The dungeon's id; `WorldMap.dragonId` for the lair.
    let id: String
    let name: String
    /// Under the doorstep: the name hangs here, the building stands above.
    let foot: CGPoint
    /// Where the mist lies while the land is closed: centre and radius.
    let veil: (center: CGPoint, radius: CGFloat)
    /// Where the hero stops, a node of `WorldMap.roads`.
    let stand: String
}

/// A thing painted on the land with a story to it: a gold stud from afar, a
/// marker with its picture up close, a tap tells the story. Room for events
/// and mini-games later.
struct WorldSpot: Identifiable {
    let name: String
    /// Its picture: `spot-<art>` on the card, `spot-icon-<art>` in the marker.
    let art: String
    let point: CGPoint
    let line: String

    var id: String { name }
    /// Its entry in the Book: the Book's ids are made from the same English names.
    var bookEntry: String { LoreKnown.entryId(title: name) }
    var iconAsset: String { "spot-icon-" + art }
    /// The wreck's chest is the one from the Descent.
    var figureAsset: String { art == "chest" ? "rush-ui-treasure-chest" : "spot-" + art }

    /// The same thing while its place is closed, if it looks different: the
    /// watchtower's torch is out.
    var closedFigureAsset: String { art == "tower" ? "spot-tower-cold" : figureAsset }
    /// The place behind it, in the card's window.
    var windowAsset: String { "spot-window-" + art }

    init(_ name: String, _ art: String, _ x: CGFloat, _ y: CGFloat, _ line: String) {
        self.name = name
        self.art = art
        point = CGPoint(x: x, y: y)
        self.line = line
    }
}

enum WorldMap {
    static let size = CGSize(width: 1500, height: 2000)
    static let dragonId = "dragon"
    /// The road's end at the city wall.
    static let gate = CGPoint(x: 752, y: 288)
    /// The painted gate, its towers and the bridge: a tap leads into the city.
    static let gateBody = CGRect(x: 625, y: 0, width: 250, height: 252)
    /// Under the arch, where the camera goes in.
    static let gateArch = CGPoint(x: 750, y: 120)

    /// In the order they open.
    static let dungeons: [WorldPlace] = [
        place("training_camp", "Training Camp", (300, 530), (300, 440, 200), "camp"),
        place("desecrated_catacombs", "Desecrated Catacombs", (1212, 508), (1212, 420, 235), "catacombs"),
        place("volcanic_forge", "Volcanic Forge", (838, 1322), (838, 1240, 200), "forge"),
        place("fungal_grotto", "Fungal Grotto", (188, 1042), (188, 960, 215), "grotto"),
        place("scorched_mines", "Scorched Mines", (1318, 938), (1318, 850, 225), "mines"),
        place("frozen_abyss", "Frozen Abyss", (612, 925), (612, 800, 240), "frozen"),
        place("realm_of_light", "Realm of Light", (212, 1458), (212, 1370, 205), "light"),
        place("shadow_realm", "Shadow Realm", (1322, 1362), (1322, 1250, 200), "shadow"),
        place("clockwork_citadel", "Clockwork Citadel", (262, 1832), (262, 1740, 235), "citadel"),
        place("abyssal_depths", "Abyssal Depths", (880, 1930), (880, 1880, 150), "throne"),
        place("infernal_throne", "Infernal Throne", (718, 1888), (718, 1790, 205), "throne"),
    ]

    static let dragon = place(dragonId, "The Dragon's Lair", (1232, 1900), (1232, 1800, 0), "dragon")

    /// Painted on the map whether or not the server has them open.
    static let landmarks: Set<String> = ["clockwork_citadel", "infernal_throne"]

    /// Who waits at the end of a landmark, which the server sends no bosses for.
    static let landmarkBosses: [String: (name: String, asset: String)] = [
        "clockwork_citadel": ("Gyrrax, the Grand Engine", "boss-the-grand-engine-full"),
        "infernal_throne": ("Archfiend Malachar", "boss-archfiend-malachar-full"),
    ]

    /// The hall in the card's window; nil for a dungeon without a painted pit.
    static func windowAsset(for id: String) -> String? {
        let name = "world-window-" + id.replacingOccurrences(of: "_", with: "-")
        return UIImage(named: name) != nil ? name : nil
    }

    /// What the land remembers. Two short sentences at most, like all lore here.
    static let lore: [String: String] = [
        "training_camp": "Here they hit you so that you understand how it is done.",
        "desecrated_catacombs": "A whole people lies here whose death was taken. It is damp and very crowded.",
        "volcanic_forge": "The first bones were cut here, from the forearm of the Remembering. The fire has not gone out since.",
        "fungal_grotto": "The torn-off hand lay here for a week, and it dripped. What grew from it breathes.",
        "scorched_mines": "The orcs dug for clean water and struck fire. The carts still run. Nobody pushes them.",
        "frozen_abyss": "The king sent here those who refused to fight. The ice kept every one of them.",
        "realm_of_light": "The temple of the Remembering. The priests are gone, the lamp still burns. It does not care whom.",
        "shadow_realm": "His scream stopped here, because there is nothing further. It has learned to whisper.",
        "clockwork_citadel": "It was built to add up every blow of the Remembering. The gears still turn. Nobody asked them to.",
        "abyssal_depths": "The sea here is one of the First. The Remembering did not finish her off.",
        "infernal_throne": "Here sits the one who showed them where his joint was. The seat is still warm.",
    ]

    static let spots: [WorldSpot] = [
        WorldSpot("Standing Stones", "stones", 525, 325, "Five stones, one for each people, and a sixth, fallen. He came here for the best."),
        WorldSpot("The Giant's Sword", "sword", 918, 312, "Nobody has pulled it out. Nobody has found the hand it fell from."),
        WorldSpot("The Fallen Colossus", "colossus", 742, 486, "It walked for nine days to reach the wall. It fell on the tenth."),
        WorldSpot("Beast Bones", "bones", 1000, 662, "Hunters camp inside the ribs. Nothing that is still alive comes near them."),
        WorldSpot("The Wreck", "chest", 522, 1246, "She carried dice to the far shore. The captain threw against the tide."),
        WorldSpot("The Old Mill", "mill", 1452, 912, "It grinds bones now. The grain ran out long ago."),
        WorldSpot("The Bridge Camp", "camp", 868, 1590, "The guards let you cross for one throw. Most people walk back."),
        WorldSpot("The Watchtower", "tower", 1392, 1470, "One watchman, one bell, one way to look: at the cave."),
        // By the lower pines: at 392 the whole-world view held it under Back
        // on every iPhone, and the land does not pull down past its edge.
        WorldSpot("Pine Trail", "pines", 92, 570, "The trees were planted to hide the road. The road moved."),
        WorldSpot("The Lost Cart", "cart", 1172, 880, "It comes back up full every morning. Nobody is left down there to load it."),
        WorldSpot("Horned Skull", "skull", 905, 948, "Too small for a dragon. Too big for anything else."),
        WorldSpot("The Lone Rock", "rock", 570, 1382, "Sailors swear it stood on the other bank last winter."),
        WorldSpot("Buried Bell", "bell", 66, 1492, "It rings by itself in a storm. The name of whoever lied lights up on it."),
        WorldSpot("The Great Wheel", "wheel", 96, 1836, "It turns the wrong way while the dragon sleeps."),
        WorldSpot("Glacier Edge", "ice", 716, 640, "There are faces in the ice. Each spring there are more."),
        WorldSpot("The Drowned Yard", "graves", 1372, 440, "The graves flooded first. The dead moved uphill."),
        // On the beach: out at sea the plate of the Infernal Throne lay over it.
        WorldSpot("The Shallows", "shallows", 915, 1770, "You can walk out to the skull at low tide. Mind the tide."),
        WorldSpot("Glow Pool", "pool", 398, 1034, "Drink, and you will see in the dark. You will not want to."),
        WorldSpot("The Hanged Lantern", "lantern", 72, 846, "Whoever lit it never came back for it."),
        WorldSpot("The Crossroads", "dice", 1062, 1128, "Debts are settled here. Look at the ground before you sit down."),
        WorldSpot("Cracked Shore", "shore", 1172, 1420, "The land broke off here when he screamed."),
        WorldSpot("The Old Gallery", "gallery", 1152, 778, "The first miners sealed it from the inside."),
        WorldSpot("Root Burrow", "burrow", 292, 1112, "The roots grow toward footsteps."),
    ]

    private static func place(_ id: String, _ name: String, _ foot: (CGFloat, CGFloat),
                              _ veil: (CGFloat, CGFloat, CGFloat), _ stand: String) -> WorldPlace {
        WorldPlace(id: id, name: name, foot: CGPoint(x: foot.0, y: foot.1),
                   veil: (CGPoint(x: veil.0, y: veil.1), veil.2), stand: stand)
    }

    static func place(for id: String) -> WorldPlace? {
        id == dragonId ? dragon : dungeons.first { $0.id == id }
    }

    /// Dungeons in the order they open. Unknown ones (added on the server
    /// later) go last, by level. Use it wherever "the next dungeon" matters.
    static func sorted(_ list: [DungeonInfo]) -> [DungeonInfo] {
        func rank(_ dungeon: DungeonInfo) -> Int {
            dungeons.firstIndex { $0.id == dungeon.id } ?? dungeons.count
        }
        return list.sorted { a, b in
            let (ra, rb) = (rank(a), rank(b))
            return ra == rb ? a.minLevel < b.minLevel : ra < rb
        }
    }

    /// Where each dungeon of the list stands. One the painting has no building
    /// for takes a free landmark instead of vanishing.
    static func places(for list: [DungeonInfo]) -> [String: WorldPlace] {
        var spare = ["The Watchtower", "The Fallen Colossus", "Standing Stones", "The Lone Rock"]
            .compactMap { name in spots.first { $0.name == name } }
        var result: [String: WorldPlace] = [:]
        for dungeon in list {
            if let known = dungeons.first(where: { $0.id == dungeon.id }) {
                result[dungeon.id] = known
            } else if !spare.isEmpty {
                let spot = spare.removeFirst()
                result[dungeon.id] = WorldPlace(
                    id: dungeon.id, name: dungeon.name,
                    foot: CGPoint(x: spot.point.x, y: spot.point.y + 46),
                    veil: (spot.point, 130), stand: "gate"
                )
            }
        }
        return result
    }

    // MARK: - Roads

    private struct Road {
        let from: String
        let to: String
        let bends: [CGPoint]
    }

    private static let nodes: [String: CGPoint] = [
        "gate": CGPoint(x: 745, y: 288), "camp": CGPoint(x: 424, y: 504), "f1": CGPoint(x: 906, y: 545),
        "catacombs": CGPoint(x: 1052, y: 522), "f2": CGPoint(x: 868, y: 672), "frozen": CGPoint(x: 742, y: 838),
        "f3": CGPoint(x: 902, y: 832), "mines": CGPoint(x: 1172, y: 908), "f4": CGPoint(x: 992, y: 962),
        "f5": CGPoint(x: 1050, y: 1040), "f7": CGPoint(x: 1058, y: 1240), "shadow": CGPoint(x: 1186, y: 1275),
        "f6": CGPoint(x: 1080, y: 1345), "forge": CGPoint(x: 948, y: 1330), "grotto": CGPoint(x: 290, y: 1003),
        "light": CGPoint(x: 262, y: 1482), "bridge": CGPoint(x: 1030, y: 1440), "camps": CGPoint(x: 968, y: 1598),
        "dragon": CGPoint(x: 1050, y: 1708), "citadel": CGPoint(x: 300, y: 1640), "throne": CGPoint(x: 850, y: 1700),
    ]

    private static let roads: [Road] = [
        road("gate", "camp", [(690, 340), (590, 408), (545, 430), (500, 417), (468, 430), (444, 470)]), road("gate", "f1", [(778, 346), (842, 412), (888, 478)]),
        road("f1", "catacombs", [(990, 540)]), road("f1", "f2", [(886, 610)]), road("f2", "frozen", [(812, 768)]),
        road("f2", "f3", [(880, 750)]), road("f3", "mines", [(1000, 850), (1085, 866)]), road("f3", "f4", [(942, 895)]),
        road("f4", "f5", [(1032, 1010)]), road("f5", "f7", [(1052, 1140)]), road("f7", "shadow", [(1120, 1260)]),
        road("f7", "f6", []), road("f6", "forge", [(1000, 1352)]),
        road("frozen", "grotto", [(650, 935), (555, 932), (440, 950), (350, 978)]),
        road("grotto", "light", [(215, 1052), (160, 1105), (158, 1160), (196, 1212), (90, 1290), (70, 1400), (140, 1478)]),
        road("f6", "bridge", [(1072, 1400)]), road("bridge", "camps", [(982, 1530)]),
        road("camps", "dragon", [(985, 1655)]), road("camps", "throne", [(930, 1640)]), road("light", "citadel", [(290, 1560)]),
    ]

    private static func road(_ from: String, _ to: String, _ bends: [(CGFloat, CGFloat)]) -> Road {
        Road(from: from, to: to, bends: bends.map { CGPoint(x: $0.0, y: $0.1) })
    }

    static func stand(of place: WorldPlace) -> CGPoint { nodes[place.stand] ?? gate }

    /// The way along the roads, both ends included. The map's road net is a
    /// tree, so the first way found is the only one.
    static func route(from start: String, to end: String) -> [CGPoint] {
        guard start != end, nodes[start] != nil, nodes[end] != nil else { return nodes[end].map { [$0] } ?? [] }
        var queue: [(node: String, path: [CGPoint])] = [(start, [nodes[start] ?? gate])]
        var seen: Set<String> = [start]
        while !queue.isEmpty {
            let (node, path) = queue.removeFirst()
            if node == end { return path }
            for road in roads {
                let next: String, bends: [CGPoint]
                if road.from == node {
                    (next, bends) = (road.to, road.bends)
                } else if road.to == node {
                    (next, bends) = (road.from, road.bends.reversed())
                } else { continue }
                guard seen.insert(next).inserted, let point = nodes[next] else { continue }
                queue.append((next, path + bends + [point]))
            }
        }
        return nodes[end].map { [$0] } ?? []
    }
}

// MARK: - A walk

/// A road as one length, so a walk along it keeps an even pace.
struct WorldRoute: Equatable {
    let points: [CGPoint]
    private let marks: [CGFloat]

    init(_ points: [CGPoint]) {
        self.points = points
        var total: CGFloat = 0
        var marks: [CGFloat] = [0]
        for (a, b) in zip(points, points.dropFirst()) {
            total += hypot(b.x - a.x, b.y - a.y)
            marks.append(total)
        }
        self.marks = marks
    }

    var length: CGFloat { marks.last ?? 0 }

    /// Where a walker is, 0…1 of the way, and which way the road goes there.
    func step(at progress: CGFloat) -> (point: CGPoint, heading: CGVector) {
        guard points.count > 1, length > 0 else { return (points.first ?? WorldMap.gate, .zero) }
        let target = length * min(1, max(0, progress))
        let index = max(1, marks.firstIndex { $0 >= target } ?? marks.count - 1)
        let (a, b) = (points[index - 1], points[index])
        let span = marks[index] - marks[index - 1]
        let part = span > 0 ? (target - marks[index - 1]) / span : 1
        return (CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part), CGVector(dx: b.x - a.x, dy: b.y - a.y))
    }
}
