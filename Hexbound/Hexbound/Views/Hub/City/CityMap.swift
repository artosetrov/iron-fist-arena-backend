import CoreGraphics

// MARK: - What stands where in the city

/// A thing in the city with a story: tap it and it tells.
struct CitySpot: Identifiable {
    let id: String
    let point: CGPoint
    let radius: CGFloat
    let name: String
    let line: String
    /// Its picture runs off its lower edge and has to melt there; the rest stand whole.
    var isCutBelow = false

    /// The thing itself, close up: shown when it tells its line.
    var art: String { "city-spot-\(id)" }
}

/// The painting `city-map`, in its own units (2000 × 857, y down). A new
/// painting needs new numbers here, a new mask and a new relief
/// (`docs/08_prompts/LIVING_CITY_PROMPTS.md`).
enum CityMap {
    static let size = CGSize(width: 2000, height: 857)
    /// The way out, under the wall.
    static let gate = CGPoint(x: 1000, y: 640)
    /// The painted gate, its towers and the bridge: a tap leads out (Art,
    /// 2026-12-25). Starts below the Battle Pass sign.
    static let gateBody = CGRect(x: 838, y: 556, width: 324, height: 301)
    /// The gate's own sign, over the arch (Art, 2026-12-27: "the button to the
    /// open world is gone"): the painted gate says where it leads.
    static let gateID = "gate"
    static let gateSign = CGPoint(x: 1000, y: 580)
    /// Where the camera stands when the hub opens: the gate's sign whole at the
    /// left edge, the arena's still clear of the hub's icons. A few points of play
    /// on a narrow phone.
    static let home: CGFloat = 1124
    /// The painted bowl of the arena, for the tutorial's light.
    static let arena = CGRect(x: 1085, y: 150, width: 230, height: 235)

    /// Hanging points of the signs and the painted building around each:
    /// left and top from the sign, width, height.
    private static let places: [String: (sign: CGPoint, body: CGRect)] = [
        "gold-mine": (CGPoint(x: 215, y: 452), CGRect(x: -90, y: -175, width: 180, height: 190)),
        "guild-hall": (CGPoint(x: 577, y: 330), CGRect(x: -105, y: -170, width: 210, height: 190)),
        "achievements": (CGPoint(x: 893, y: 304), CGRect(x: -75, y: -155, width: 150, height: 180)),
        "shop": (CGPoint(x: 787, y: 486), CGRect(x: -70, y: -120, width: 140, height: 150)),
        "battlepass": (CGPoint(x: 1003, y: 488), CGRect(x: -60, y: -140, width: 120, height: 170)),
        "arena": (CGPoint(x: 1200, y: 396), CGRect(x: -110, y: -220, width: 220, height: 240)),
        "tavern": (CGPoint(x: 1414, y: 478), CGRect(x: -90, y: -170, width: 180, height: 190)),
        "ranks": (CGPoint(x: 1607, y: 305), CGRect(x: -80, y: -155, width: 160, height: 175)),
        "black-market": (CGPoint(x: 1668, y: 502), CGRect(x: -70, y: -135, width: 140, height: 160)),
        // Left of its portal: the hub's icons cover the screen's right edge.
        "dungeon": (CGPoint(x: 1846, y: 392), CGRect(x: -30, y: -150, width: 150, height: 180)),
    ]

    static func sign(of id: String) -> CGPoint? { places[id]?.sign }

    /// What the tutorial lights: the arena's painted bowl, any other place whole.
    static func guideBox(of id: String) -> CGRect? { id == "arena" ? arena : body(of: id) }

    static func body(of id: String) -> CGRect? {
        places[id].map { $0.body.offsetBy(dx: $0.sign.x, dy: $0.sign.y) }
    }

    static func veil(of id: String) -> (center: CGPoint, radius: CGFloat)? {
        body(of: id).map { (CGPoint(x: $0.midX, y: $0.midY), max($0.width, $0.height) * 0.64) }
    }

    /// The building under a finger: its walls or its sign.
    static func building(at point: CGPoint) -> String? {
        places.first { _, place in
            let sign = CGRect(x: place.sign.x - 62, y: place.sign.y - 12, width: 124, height: 50)
            return sign.contains(point) || place.body.offsetBy(dx: place.sign.x, dy: place.sign.y).contains(point)
        }?.key
    }

    static let spots: [CitySpot] = [
        CitySpot(id: "hand", point: CGPoint(x: 1480, y: 232), radius: 45,
                 name: "The Great Hand", line: "One finger is bent today. Yesterday it was not."),
        CitySpot(id: "fountain", point: CGPoint(x: 652, y: 470), radius: 36,
                 name: "The Red Fountain", line: "It ran with water until that night. Nobody has filled it since. It is full."),
        CitySpot(id: "crane", point: CGPoint(x: 152, y: 315), radius: 32,
                 name: "Hanged on the Crane", line: "He owed the mine three shifts. He is still working them off.",
                 isCutBelow: true),
        CitySpot(id: "falls", point: CGPoint(x: 958, y: 325), radius: 34,
                 name: "Under the Falls", line: "Something shines behind the water. Something else holds it."),
        CitySpot(id: "crater", point: CGPoint(x: 1064, y: 330), radius: 32,
                 name: "Bone Crater", line: "The losers of the arena end up here. So do the winners."),
    ]

    /// Torches, lanterns, windows: x, y, radius. The two big ones are the
    /// braziers on the gate towers.
    static let fires: [SIMD3<Double>] = [
        SIMD3(377, 85, 46), SIMD3(940, 430, 34), SIMD3(1498, 350, 36), SIMD3(1235, 520, 34), SIMD3(1885, 535, 36),
        SIMD3(875, 492, 74), SIMD3(1125, 492, 74), SIMD3(1165, 172, 20), SIMD3(1232, 172, 20), SIMD3(1108, 200, 20),
        SIMD3(1290, 200, 20), SIMD3(1098, 247, 20), SIMD3(1303, 247, 20), SIMD3(1152, 290, 24), SIMD3(1247, 290, 24),
        SIMD3(137, 187, 26), SIMD3(258, 213, 24), SIMD3(806, 427, 32), SIMD3(1366, 385, 26), SIMD3(1434, 395, 24),
        SIMD3(1398, 436, 30), SIMD3(1545, 272, 20), SIMD3(1590, 284, 20), SIMD3(262, 404, 26),
    ]
    static let hexLights: [SIMD3<Double>] = [SIMD3(1610, 518, 30), SIMD3(1737, 445, 26), SIMD3(993, 442, 28)]
    static let toxicLights: [SIMD3<Double>] = [SIMD3(1788, 330, 70), SIMD3(1840, 420, 60), SIMD3(1893, 290, 70)]
    /// Tavern, tent, mine, market: x, y, how wide the smoke grows.
    static let chimneys: [SIMD3<Double>] = [
        SIMD3(1463, 316, 26), SIMD3(1003, 350, 12), SIMD3(160, 430, 30), SIMD3(560, 420, 14),
    ]
}
