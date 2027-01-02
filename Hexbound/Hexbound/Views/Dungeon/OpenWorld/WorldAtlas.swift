import CoreGraphics
import Foundation

// MARK: - What is on the map of the whole world

/// The atlas: the city, the open world, and the lands no road leads to yet
/// (2026-12-27, Art: "a tap opens a map of the whole world, only the hub and the
/// adventures are open on it; at least four more places are closed"; canvas
/// "Hexbound: карта мира и плашка места"). It is drawn on the flayed skin of one of
/// the First, and he still screams (Art's yes, the same day). The game never says so:
/// the Book only hints. Closed lands are pictures with a story, no promise and no date.
enum WorldAtlas {
    /// Map points per unit of the drawing the places were measured in.
    static let unit: CGFloat = 0.44467
    /// The hide with the hand over it and the mouth under it: always on screen.
    static let top: CGFloat = 18
    static let bottom: CGFloat = 775
    static let middle: CGFloat = 225
    static let width: CGFloat = 450

    /// The road between the two open lands, city first.
    static let road: [CGPoint] = [
        point(505, 812), point(510, 900), point(555, 965), point(530, 1040), point(560, 1120), point(575, 1262),
    ]

    fileprivate static func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * unit, y: y * unit) }

    /// The middle of the way at `share` of it, point by point.
    static func onRoad(_ share: CGFloat) -> CGPoint {
        let at = min(max(share, 0), 1) * CGFloat(road.count - 1)
        let index = min(Int(at), road.count - 2)
        let part = at - CGFloat(index)
        let a = road[index], b = road[index + 1]
        return CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part)
    }

    static func land(at point: CGPoint) -> AtlasLand? { AtlasLand.allCases.first { $0.holds(point) } }
}

enum AtlasLand: String, CaseIterable, Identifiable {
    case city, wild, sky, spine, dry, wood, scream, hand

    var id: String { rawValue }

    /// A land one can go to.
    var place: HeroPlace? {
        switch self {
        case .city: .city
        case .wild: .map
        default: nil
        }
    }

    init(_ place: HeroPlace) { self = place == .city ? .city : .wild }

    var name: String {
        switch self {
        case .city: tr("The City", "Город")
        case .wild: tr("Adventures", "Приключения")
        case .sky: tr("Fallen Sky", "Павшее небо")
        case .spine: tr("The Spine", "Хребет")
        case .dry: tr("Dry Cities", "Сухие города")
        case .wood: tr("Listening Wood", "Слушающий лес")
        case .scream: tr("The Scream", "Крик")
        case .hand: tr("Someone Else", "Кто-то ещё")
        }
    }

    /// Its name in the language of the game, the same as its page's title in the Book.
    func name(in language: GameLanguage) -> String {
        switch self {
        case .city: language(name, "Город")
        case .wild: language(name, "Приключения")
        case .sky: language(name, "Павшее небо")
        case .spine: language(name, "Хребет")
        case .dry: language(name, "Сухие города")
        case .wood: language(name, "Слушающий лес")
        case .scream: language(name, "Крик")
        case .hand: language(name, "Кто-то ещё")
        }
    }

    /// What the card of a closed land says.
    func line(in language: GameLanguage) -> String {
        switch self {
        case .city, .wild:
            ""
        case .sky:
            language("He threw the demons out of it. Some of it is still coming down.",
                     "Он сбросил оттуда демонов. Кое-что падает до сих пор.")
        case .spine:
            language("One of the First, face down. The king drinks what runs out of his back.",
                     "Один из Первых, лицом вниз. Король пьёт то, что течёт у него из спины.")
        case .dry:
            language("Five cities, drunk in one night. The plates are still on the tables. So are the people.",
                     "Пять городов, выпитых за одну ночь. Посуда ещё на столах. Люди ещё за столами.")
        case .wood:
            language("The beastfolk lost it to him. It hears steps. You may stand here.",
                     "Зверолюды его проиграли. Он слышит шаги. Стоять здесь можно.")
        case .scream:
            language("Where the shore went when he screamed. Shout, and nothing comes back.",
                     "Сюда ушёл берег, когда он закричал. Крикнешь, и ничего не вернётся.")
        case .hand:
            language("The map ends here. Nobody drew the hand.",
                     "Здесь карта кончается. Руку никто не рисовал.")
        }
    }

    /// The Book's page about it and the volume the page stands in. Its own page, never a
    /// neighbour's (Art, 2026-12-28: "I tap a region and another one's story opens").
    var page: (id: String, volume: Int)? {
        switch self {
        case .city, .wild: nil
        case .sky: ("fallen-sky", 5)
        case .spine: ("the-spine", 5)
        case .dry: ("the-dry-cities", 5)
        case .wood: ("listening-wood", 5)
        case .scream: ("the-scream", 5)
        // Whose skin it is drawn on: hinted there, never said here.
        case .hand: ("the-map-nobody-drew", 6)
        }
    }

    /// Where its plate hangs; the hand has none.
    var plate: CGPoint? {
        switch self {
        case .city: WorldAtlas.point(505, 912)
        case .wild: WorldAtlas.point(505, 1352)
        case .sky: WorldAtlas.point(232, 648)
        case .spine: WorldAtlas.point(648, 592)
        case .dry: WorldAtlas.point(225, 1012)
        case .wood: WorldAtlas.point(790, 1045)
        case .scream: WorldAtlas.point(512, 1690)
        case .hand: nil
        }
    }

    /// Where the camera looks when it comes close.
    var center: CGPoint {
        switch self {
        case .city: WorldAtlas.point(505, 735)
        case .wild: WorldAtlas.point(510, 1190)
        case .sky: WorldAtlas.point(260, 480)
        case .spine: WorldAtlas.point(740, 470)
        case .dry: WorldAtlas.point(220, 910)
        case .wood: WorldAtlas.point(805, 905)
        case .scream: WorldAtlas.point(510, 1555)
        case .hand: WorldAtlas.point(510, 215)
        }
    }

    private var border: [(CGFloat, CGFloat)] {
        switch self {
        case .city: [(320, 590), (690, 590), (700, 800), (600, 890), (400, 890), (310, 790)]
        case .wild: [(460, 890), (600, 890), (860, 1130), (830, 1400), (500, 1420), (180, 1330), (190, 1160), (400, 1010)]
        case .sky: [(75, 310), (400, 310), (430, 540), (300, 690), (90, 670)]
        case .spine: [(425, 330), (780, 240), (940, 330), (930, 730), (700, 600), (430, 430)]
        case .dry: [(60, 690), (260, 710), (430, 950), (240, 1130), (60, 1170)]
        case .wood: [(650, 870), (940, 740), (950, 1060), (840, 1080), (640, 945)]
        case .scream: [(180, 1435), (810, 1435), (790, 1680), (600, 1770), (240, 1680)]
        case .hand: [(240, 40), (720, 40), (720, 300), (320, 300)]
        }
    }

    func holds(_ point: CGPoint) -> Bool {
        let corners = border.map { WorldAtlas.point($0.0, $0.1) }
        var isInside = false
        var last = corners[corners.count - 1]
        for corner in corners {
            if (corner.y > point.y) != (last.y > point.y),
               point.x < (last.x - corner.x) * (point.y - corner.y) / (last.y - corner.y) + corner.x {
                isInside.toggle()
            }
            last = corner
        }
        return isInside
    }
}

// MARK: - Where it stands on this phone

struct AtlasCamera: Equatable {
    var center: CGPoint
    /// Screen points per map point.
    var zoom: CGFloat
}

struct AtlasLayout: Equatable {
    var size: CGSize = .zero
    /// Lower edge of the hero's header: the hand holds the hide right under it.
    var top: CGFloat = 0
    /// The circles at the side.
    var rail: CGRect = .zero

    /// About how tall the card of a closed land stands.
    static let cardHeight: CGFloat = 300
    static let foot: CGFloat = 12

    var isReady: Bool { size.width > 0 && size.height > top && top > 0 }

    /// The whole hide between the header and the lower edge.
    var home: AtlasCamera {
        let zoom = min(size.width / 437, (size.height - top - Self.foot) / (WorldAtlas.bottom - WorldAtlas.top))
        return AtlasCamera(center: CGPoint(x: WorldAtlas.middle, y: WorldAtlas.top + (size.height / 2 - top) / zoom), zoom: zoom)
    }

    /// A closed land over its card.
    func close(to land: AtlasLand) -> AtlasCamera {
        let zoom = (land == .hand ? 1.35 : 1.62) * size.width / 402
        let half = size.width / 2 / zoom + LayoutConstants.spaceMS
        // The circles stand over the right edge.
        let shift: CGFloat = land.center.x > 310 ? 16 : 0
        let x = min(max(land.center.x + shift, half), WorldAtlas.width - half)
        let clear = (top + max(top, size.height - Self.cardHeight)) / 2
        return AtlasCamera(center: CGPoint(x: x, y: land.center.y + (size.height / 2 - clear) / zoom), zoom: zoom)
    }

    /// Right into a land, where its own screen takes over.
    func inside(_ land: AtlasLand) -> AtlasCamera { AtlasCamera(center: land.center, zoom: 3.5 * size.width / 402) }

    func screen(_ point: CGPoint, by camera: AtlasCamera) -> CGPoint {
        CGPoint(x: (point.x - camera.center.x) * camera.zoom + size.width / 2,
                y: (point.y - camera.center.y) * camera.zoom + size.height / 2)
    }

    func map(_ point: CGPoint, by camera: AtlasCamera) -> CGPoint {
        CGPoint(x: (point.x - size.width / 2) / camera.zoom + camera.center.x,
                y: (point.y - size.height / 2) / camera.zoom + camera.center.y)
    }

    /// Plates shrink with the hide on a short phone, or they would lie on each other.
    var plateScale: CGFloat { min(1, max(0.8, home.zoom / 0.92)) }

    /// The middle of a plate so wide on screen: on its land, clear of the edges and of the circles.
    func plate(_ land: AtlasLand, width: CGFloat) -> CGPoint {
        guard let foot = land.plate else { return .zero }
        var at = screen(foot, by: home)
        var right = size.width - LayoutConstants.spaceSM
        let reach = LayoutConstants.touchMin / 2
        if rail.width > 0, at.y + reach > rail.minY, at.y - reach < rail.maxY { right = rail.minX - LayoutConstants.spaceXS }
        at.x = max(min(at.x, right - width / 2), LayoutConstants.spaceSM + width / 2)
        return at
    }

    /// The middle of the land's quests (`AtlasQuests`): the city's stand on its plate, the rest hang under it.
    func quests(_ land: AtlasLand, count: Int) -> CGPoint {
        if land == .city {
            let at = plate(land, width: 0)
            return CGPoint(x: at.x, y: at.y - 20 * plateScale - AtlasQuests.cityHeight(count) / 2)
        }
        let at = plate(land, width: CGFloat(min(count, AtlasQuests.limit)) * AtlasQuests.side)
        return CGPoint(x: at.x, y: at.y + 42 * plateScale)
    }

    /// The common circles would stand on the card: they step away.
    var cardMeetsRail: Bool { rail.maxY > size.height - Self.cardHeight - LayoutConstants.spaceLG }
}
