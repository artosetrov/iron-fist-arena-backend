import SwiftUI

// MARK: - The hall

/// The tavern is one painted hall (`tavern-hall`, 4672 × 3504) swiped sideways like the hub;
/// what moves in it is in `TavernHallLife.swift`. Upstairs those who drink, and one who does not;
/// below them Mort on the stairs, the Thief on his sacks, Grotmund behind the bar, Gretta with her lantern,
/// Thorgul at his table, Sir Osric by the fire. All coordinates are hall pixels.
enum TavernScene {
    struct Host: Identifiable {
        let id: String
        let box: CGRect
        /// Where his name hangs, and where his remarks are said.
        let tab: CGPoint
        let mouth: CGPoint
        /// Up on the balcony: he has no talk, a tap gives his next line. It hangs under him,
        /// because over him is the title.
        var isUpstairs = false
    }

    static let hosts: [Host] = [
        Host(id: "mort", box: box(30, 2015, 612, 3037), tab: CGPoint(x: 409, y: 1985), mouth: CGPoint(x: 409, y: 1945)),
        Host(id: "thief", box: box(900, 2110, 1330, 2780), tab: CGPoint(x: 1150, y: 2070), mouth: CGPoint(x: 1150, y: 2030)),
        Host(id: "groth", box: box(1640, 1530, 2010, 2060), tab: CGPoint(x: 1830, y: 1478), mouth: CGPoint(x: 1830, y: 1440)),
        Host(id: "gretta", box: box(2250, 1930, 2720, 2700), tab: CGPoint(x: 2480, y: 1890), mouth: CGPoint(x: 2480, y: 1850)),
        Host(id: "thorgul", box: box(2960, 1790, 3600, 2620), tab: CGPoint(x: 3300, y: 1712), mouth: CGPoint(x: 3300, y: 1672)),
        Host(id: "osric", box: box(3690, 1960, 4560, 3300), tab: CGPoint(x: 4190, y: 1890), mouth: CGPoint(x: 4190, y: 1850)),
        Host(id: "skeleton", box: box(1845, 700, 2056, 1241), tab: .zero, mouth: CGPoint(x: 1986, y: 1040), isUpstairs: true),
        Host(id: "orc", box: box(2062, 730, 2313, 1241), tab: .zero, mouth: CGPoint(x: 2210, y: 1040), isUpstairs: true),
        Host(id: "wolf", box: box(2324, 818, 2543, 1241), tab: .zero, mouth: CGPoint(x: 2424, y: 1080), isUpstairs: true),
        Host(id: "smoker", box: box(2710, 870, 2908, 1308), tab: .zero, mouth: CGPoint(x: 2791, y: 1130), isUpstairs: true),
    ]

    struct Thing: Identifiable {
        let id: String
        let box: CGRect
        /// The small gold stud that says it can be touched.
        let stud: CGPoint?
    }

    static let things: [Thing] = [
        Thing(id: "rat", box: box(770, 1950, 990, 2115), stud: nil),
        Thing(id: "box", box: box(0, 2715, 275, 2925), stud: CGPoint(x: 160, y: 2770)),
        Thing(id: "helm", box: box(615, 2255, 840, 2420), stud: CGPoint(x: 725, y: 2275)),
        Thing(id: "portrait", box: box(585, 215, 965, 765), stud: CGPoint(x: 775, y: 240)),
        Thing(id: "tapestry", box: box(55, 165, 390, 1030), stud: CGPoint(x: 220, y: 200)),
        Thing(id: "handmap", box: box(1435, 465, 1760, 910), stud: CGPoint(x: 1600, y: 490)),
        Thing(id: "mug", box: box(1360, 1305, 1545, 1460), stud: CGPoint(x: 1452, y: 1338)),
        Thing(id: "ledger", box: box(1385, 1985, 1725, 2180), stud: CGPoint(x: 1560, y: 2010)),
        Thing(id: "basin", box: box(2035, 1385, 2325, 1775), stud: CGPoint(x: 2180, y: 1415)),
        Thing(id: "barrels", box: box(2330, 1505, 2935, 2020), stud: CGPoint(x: 2640, y: 1530)),
        Thing(id: "vials", box: box(2085, 1912, 2375, 2078), stud: CGPoint(x: 2240, y: 1925)),
        Thing(id: "slab", box: box(2060, 2610, 3560, 3150), stud: CGPoint(x: 2810, y: 2700)),
        Thing(id: "shards", box: box(2375, 2415, 2875, 2600), stud: CGPoint(x: 2600, y: 2440)),
        Thing(id: "gold", box: box(2965, 2325, 3335, 2495), stud: CGPoint(x: 3150, y: 2350)),
    ]

    /// The door up to the rented rooms, and its plate.
    static let door = box(1000, 455, 1405, 1165)
    static let doorTab = CGPoint(x: 1238, y: 880)
    /// The hall opens on the bar.
    static let start: CGFloat = 2180

    /// Hosts first: their boxes overlap the things they sit by. Only Mort's box is in front of him.
    static func target(at p: CGPoint) -> String? {
        if let box = things.first(where: { $0.id == "box" }), box.box.contains(p) { return box.id }
        if let host = hosts.first(where: { $0.box.contains(p) }) { return host.id }
        if let thing = things.first(where: { $0.box.contains(p) }) { return thing.id }
        return door.contains(p) ? "door" : nil
    }

    static let lighting = TavernLighting(
        ambient: (120, 125, 158),
        lights: [
            TavernLight(id: "chandelier", x: 3200, y: 800, r: 1700, color: (255, 214, 160), alpha: 0.75, falloff: 1.3, amp: 0.06, hz: (1.1, 2.7, 6.1)),
            TavernLight(id: "fire", x: 3930, y: 1980, r: 1900, color: (255, 172, 96), alpha: 1, falloff: 1.4, amp: 0.18, hz: (1.7, 3.9, 8.3), gust: true),
            TavernLight(id: "lantern", x: 2795, y: 2290, r: 900, color: (255, 200, 120), alpha: 0.9, falloff: 1.5, amp: 0.09, hz: (1.3, 3.1, 7.7)),
            TavernLight(id: "helmet", x: 3272, y: 1840, r: 650, color: (255, 205, 140), alpha: 0.7, falloff: 1.5, amp: 0.12, hz: (1.9, 4.6, 9.4)),
            TavernLight(id: "bar", x: 2066, y: 1981, r: 1350, color: (255, 200, 130), alpha: 0.9, falloff: 1.5, amp: 0.11, hz: (1.5, 4.2, 8.9)),
            TavernLight(id: "fill", x: 1120, y: 2330, r: 950, color: (235, 190, 140), alpha: 0.68, falloff: 1.3),
            TavernLight(id: "fill2", x: 380, y: 2480, r: 1050, color: (244, 200, 150), alpha: 0.82, falloff: 1.3),
            TavernLight(id: "fill3", x: 560, y: 600, r: 900, color: (225, 195, 160), alpha: 0.45, falloff: 1.2),
            TavernLight(id: "balcony", x: 2330, y: 900, r: 900, color: (235, 200, 160), alpha: 0.62, falloff: 1.3, amp: 0.04, hz: (1, 2.2, 5)),
            TavernLight(id: "doorlamp", x: 1510, y: 640, r: 620, color: (255, 198, 110), alpha: 0.95, falloff: 1.4, amp: 0.12, hz: (1.3, 3.7, 8.1)),
        ],
        blooms: [
            TavernBloom(x: 3930, y: 1960, r: 620, color: (255, 150, 60), alpha: 0.34, follow: "fire"),
            TavernBloom(x: 3200, y: 750, r: 520, color: (255, 200, 120), alpha: 0.16, follow: "chandelier"),
            TavernBloom(x: 2795, y: 2262, r: 210, color: (255, 190, 100), alpha: 0.42, follow: "lantern"),
            TavernBloom(x: 3272, y: 1826, r: 150, color: (255, 200, 120), alpha: 0.42, follow: "helmet"),
            TavernBloom(x: 2066, y: 1972, r: 150, color: (255, 200, 120), alpha: 0.48, follow: "bar"),
        ]
    )

    static func box(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
        CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }
}

// MARK: - The rented rooms

/// The room grows with the chest (Art, 2026-12-27: "растёт вместе с сундуком"): one painted
/// room per chest size, the mannequin in its corner dressed in the set of the hero's level.
/// Room pixels (1530 × 2720).
struct TavernRoom {
    let tier: Int
    let name: String
    let chest: CGRect
    let bed: CGRect
    /// The trophy board, from the large room up.
    let board: CGRect?
    let lighting: TavernLighting

    var picture: String { "tavern-room-\(tier)" }
    var mannequin: CGRect { TavernArt.mannequin[tier] ?? .zero }
    var patch: CGRect { TavernArt.mannequinPatch[tier] ?? .zero }

    static func of(_ tier: Int) -> TavernRoom {
        all[max(1, min(4, tier)) - 1]
    }

    private static func candle(_ id: String, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, alpha: Double = 0.95,
                               color: (Double, Double, Double) = (255, 196, 128), amp: Double = 0.11, gust: Bool = false) -> TavernLight {
        TavernLight(id: id, x: x, y: y, r: r, color: color, alpha: alpha, falloff: 1.45, amp: amp,
                    hz: (1.4 + Double(id.count % 5) * 0.21, 3.7, 8.6), gust: gust)
    }

    private static func moon(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> TavernLight {
        TavernLight(id: "moon", x: x, y: y, r: r, color: (150, 172, 225), alpha: 0.45, falloff: 1.6)
    }

    private static let ambient: (Double, Double, Double) = (92, 100, 136)

    static let all: [TavernRoom] = [
        TavernRoom(tier: 1, name: TavernTalk.t("The garret", "Каморка"),
                   chest: TavernScene.box(855, 2115, 1335, 2550), bed: TavernScene.box(640, 1280, 1530, 2000), board: nil,
                   lighting: TavernLighting(ambient: ambient,
                                            lights: [candle("c", 600, 1530, 1150), moon(585, 885, 760)],
                                            blooms: [TavernBloom(x: 600, y: 1538, r: 120, color: (255, 196, 110), alpha: 0.5, follow: "c")])),
        TavernRoom(tier: 2, name: TavernTalk.t("The room", "Комната"),
                   chest: TavernScene.box(1035, 1935, 1530, 2340), bed: TavernScene.box(760, 1320, 1450, 1900), board: nil,
                   lighting: TavernLighting(ambient: ambient,
                                            lights: [candle("c", 1194, 1536, 1100), moon(810, 870, 700)],
                                            blooms: [TavernBloom(x: 1194, y: 1530, r: 110, color: (255, 196, 110), alpha: 0.5, follow: "c")])),
        TavernRoom(tier: 3, name: TavernTalk.t("The large room", "Большая комната"),
                   chest: TavernScene.box(945, 1800, 1530, 2280), bed: TavernScene.box(800, 1400, 1530, 1780),
                   board: TavernScene.box(730, 1200, 1190, 1380),
                   lighting: TavernLighting(ambient: ambient,
                                            lights: [candle("c", 1254, 1335, 1250), moon(555, 870, 700)],
                                            blooms: [TavernBloom(x: 1254, y: 1320, r: 160, color: (255, 196, 110), alpha: 0.45, follow: "c")])),
        TavernRoom(tier: 4, name: TavernTalk.t("The upper chambers", "Верхние покои"),
                   chest: TavernScene.box(1020, 1755, 1500, 2235), bed: TavernScene.box(960, 1000, 1530, 1650),
                   board: TavernScene.box(370, 900, 770, 1140),
                   lighting: TavernLighting(ambient: ambient,
                                            lights: [candle("fire", 486, 1790, 1500, alpha: 1, color: (255, 168, 92), amp: 0.16, gust: true),
                                                     candle("sconce", 632, 1222, 700, alpha: 0.8),
                                                     candle("bed", 1155, 1500, 650, alpha: 0.8),
                                                     moon(924, 1140, 600)],
                                            blooms: [TavernBloom(x: 486, y: 1780, r: 380, color: (255, 150, 60), alpha: 0.32, follow: "fire"),
                                                     TavernBloom(x: 632, y: 1218, r: 110, color: (255, 196, 110), alpha: 0.45, follow: "sconce"),
                                                     TavernBloom(x: 1155, y: 1495, r: 110, color: (255, 196, 110), alpha: 0.45, follow: "bed")])),
    ]
}

/// The mannequin's clothes: what the hero wore by his level.
struct TavernSet {
    let key: String
    let minLevel: Int
    /// Sets of the Book speak through their page; the first two have their own words.
    let name: String?
    let line: String?
    let book: String

    var portrait: String { "tavern-set-\(key)" }
    func patch(tier: Int) -> String { "tavern-mannequin-\(max(1, min(4, tier)))-\(key)" }

    static let all: [TavernSet] = [
        TavernSet(key: "sand", minLevel: 1, name: TavernTalk.t("Sand rags", "Тряпьё с песка"),
                  line: TavernTalk.t("What you first walked onto the sand in. It will not shake out: the sand there is blue a palm deep.",
                                     "В этом ты первый раз вышел на песок. Вытряхивать бесполезно: песок там синий на ладонь вглубь."),
                  book: "arena"),
        TavernSet(key: "city", minLevel: 10, name: TavernTalk.t("City steel", "Городская сталь"),
                  line: TavernTalk.t("Iron and leather from the shop. Snirk sells what the previous owners left. They have not complained.",
                                     "Железо и кожа из лавки. Шнырк торгует тем, что осталось от прежних хозяев. Жалоб от них не поступало."),
                  book: "shop"),
        TavernSet(key: "rot", minLevel: 30, name: nil, line: nil, book: "the-rot-sets"),
        TavernSet(key: "frost", minLevel: 40, name: nil, line: nil, book: "the-frost-sets"),
        TavernSet(key: "eclipse", minLevel: 50, name: nil, line: nil, book: "the-eclipse-sets"),
    ]

    static func of(level: Int) -> TavernSet {
        all.last { level >= $0.minLevel } ?? all[0]
    }
}

/// The keepers of the eleven trials, in the order of the trials: each one slain hangs his
/// trophy on the hero's wall (Art: "трофеи = Хранители").
struct TavernKeeper {
    let id: String
    let dungeon: String
    let trophy: String
    let line: String

    var index: Int { TavernKeeper.all.firstIndex { $0.id == id } ?? 0 }
    var trophyArt: String { "tavern-trophy-\(index + 1)" }

    static let all: [TavernKeeper] = [
        TavernKeeper(id: "bragg-bonebreaker", dungeon: "training_camp", trophy: TavernTalk.t("Bragg's knuckle-duster", "Кастет Брагга"),
                     line: TavernTalk.t("Bragg explained the rules with this. Painfully. Now you do.", "Этим Брагг объяснял правила. Больно. Теперь объясняешь ты.")),
        TavernKeeper(id: "lich-king-verath", dungeon: "desecrated_catacombs", trophy: TavernTalk.t("Verath's bone crown", "Костяная корона Верата"),
                     line: TavernTalk.t("Verath lay under the Remembering's feet and waited for thanks. He got you.", "Верат лёг под ноги Помнящему и ждал благодарности. Дождался тебя.")),
        TavernKeeper(id: "pyrox-the-eternal", dungeon: "volcanic_forge", trophy: TavernTalk.t("Pyrox's unfinished bone", "Недорезанная кость Пирокса"),
                     line: TavernTalk.t("Forty years Pyrox carved a bone with the Hand face. The Hand never came out.", "Сорок лет Пирокс резал кость с гранью Руки. Рука так и не вышла.")),
        TavernKeeper(id: "mycora-the-overgrowth", dungeon: "fungal_grotto", trophy: TavernTalk.t("A piece of Mycora", "Кусок Микоры"),
                     line: TavernTalk.t("Mycora is not a body but a place. You took a piece of the place. It is still growing.", "Микора не тело, а место. Ты унёс кусок места. Он всё ещё растёт.")),
        TavernKeeper(id: "magroth-the-molten-king", dungeon: "scorched_mines", trophy: TavernTalk.t("Magroth's helmet", "Каска Магрота"),
                     line: TavernTalk.t("Magroth stepped into the melt and never signed off. The helmet gave up first.", "Магрот шагнул в расплав и так и не сдал смену. Каска сдалась раньше.")),
        TavernKeeper(id: "iskarn-the-eternal", dungeon: "frozen_abyss", trophy: TavernTalk.t("Iskarn's ice", "Лёд Искарна"),
                     line: TavernTalk.t("Iskarn kept those who refused to bleed. There is someone in this piece of ice.", "Искарн хранил тех, кто отказался проливать кровь. В этом куске льда кто-то есть.")),
        TavernKeeper(id: "gyrrax-the-grand-engine", dungeon: "clockwork_citadel", trophy: TavernTalk.t("Gyrrax's cog", "Шестерня Гирракса"),
                     line: TavernTalk.t("Every turn of Gyrrax was one more day on the sand. This cog turns no more.", "Каждый оборот Гирракса был ещё одним днём на песке. Эта шестерня больше не крутится.")),
        TavernKeeper(id: "lumenar-the-heart-of-the-ray", dungeon: "realm_of_light", trophy: TavernTalk.t("Lumenar's lens", "Линза Люменара"),
                     line: TavernTalk.t("In Lumenar's light the past looks as it was. The lens cracked. The past did not.", "В свете Люменара прошлое видно таким, каким было. Линза треснула. Прошлое нет.")),
        TavernKeeper(id: "ulghara-the-devourer", dungeon: "abyssal_depths", trophy: TavernTalk.t("Ulghara's fang", "Клык Ульгары"),
                     line: TavernTalk.t("Ulghara is not taking revenge, she is training. Training is over.", "Ульгара не мстит, она тренируется. Тренировка окончена.")),
        TavernKeeper(id: "nyxul-the-whispering-dark", dungeon: "shadow_realm", trophy: TavernTalk.t("Nyxul's whisper", "Шёпот Никзула"),
                     line: TavernTalk.t("Nyxul is a scream that learned to whisper. Better leave the cork in.", "Никзул: крик, который научился шептать. Пробку лучше не вынимать.")),
        TavernKeeper(id: "archfiend-malachar", dungeon: "infernal_throne", trophy: TavernTalk.t("Malachar's goblet", "Кубок Малахара"),
                     line: TavernTalk.t("Malachar held this goblet with the Remembering's thumb. He gave it up only with his hand.",
                                        "Малахар держал этот кубок большим пальцем Помнящего. Отдал только вместе с рукой.")),
    ]
}

// MARK: - Light

/// A warm source screened into the cool dark that lies over the painting.
struct TavernLight: Identifiable {
    let id: String
    let center: CGPoint
    let radius: CGFloat
    let color: (Double, Double, Double)
    let alpha: Double
    /// How fast it fades out: the stops are (1 − d)^falloff.
    let falloff: Double
    /// How much it flickers, and at which three rates.
    let amp: Double
    let hz: (Double, Double, Double)
    /// The fire bows when a draught comes.
    let gust: Bool

    init(id: String, x: CGFloat, y: CGFloat, r: CGFloat, color: (Double, Double, Double), alpha: Double, falloff: Double,
         amp: Double = 0, hz: (Double, Double, Double) = (1, 1, 1), gust: Bool = false) {
        self.id = id
        center = CGPoint(x: x, y: y)
        radius = r
        self.color = color
        self.alpha = alpha
        self.falloff = falloff
        self.amp = amp
        self.hz = hz
        self.gust = gust
    }
}

/// A small glow at a flame, screened over everything.
struct TavernBloom {
    let center: CGPoint
    let radius: CGFloat
    let color: (Double, Double, Double)
    let alpha: Double
    /// The light whose flicker it follows.
    let follow: String

    init(x: CGFloat, y: CGFloat, r: CGFloat, color: (Double, Double, Double), alpha: Double, follow: String) {
        center = CGPoint(x: x, y: y)
        radius = r
        self.color = color
        self.alpha = alpha
        self.follow = follow
    }
}

struct TavernLighting {
    let ambient: (Double, Double, Double)
    let lights: [TavernLight]
    let blooms: [TavernBloom]
}

/// The light of a painted place: a cool dark multiplied over it with the warm sources screened
/// into that dark, then small glows at the flames. Drawn at a quarter of the picture's size and
/// stretched (light has no edges), so a flicker costs little.
struct TavernLightLayer: View {
    let lighting: TavernLighting
    /// The painting's own size in pixels, and how many points a pixel is.
    let artSize: CGSize
    let scale: CGFloat
    /// Light id → how bright it is now (1 = steady).
    let strength: [String: Double]

    private static let shrink: CGFloat = 0.25

    var body: some View {
        let k = scale * Self.shrink
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                tint(lighting.ambient)
                ForEach(lighting.lights) { light in
                    glow(light.color, falloff: light.falloff, radius: light.radius * k)
                        .frame(width: light.radius * 2 * k, height: light.radius * 2 * k)
                        .position(x: light.center.x * k, y: light.center.y * k)
                        .opacity(min(1, light.alpha * (strength[light.id] ?? 1)))
                        .blendMode(.screen)
                }
            }
            .frame(width: artSize.width * k, height: artSize.height * k, alignment: .topLeading)
            .drawingGroup()
            .scaleEffect(1 / Self.shrink, anchor: .topLeading)
            .frame(width: artSize.width * scale, height: artSize.height * scale, alignment: .topLeading)
            .blendMode(.multiply)

            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(lighting.blooms.indices, id: \.self) { index in
                    let bloom = lighting.blooms[index]
                    glow(bloom.color, falloff: 1.6, radius: bloom.radius * k)
                        .frame(width: bloom.radius * 2 * k, height: bloom.radius * 2 * k)
                        .position(x: bloom.center.x * k, y: bloom.center.y * k)
                        .opacity(min(1, bloom.alpha * (strength[bloom.follow] ?? 1)))
                }
            }
            .frame(width: artSize.width * k, height: artSize.height * k, alignment: .topLeading)
            .drawingGroup()
            .scaleEffect(1 / Self.shrink, anchor: .topLeading)
            .frame(width: artSize.width * scale, height: artSize.height * scale, alignment: .topLeading)
            .blendMode(.screen)
        }
        .frame(width: artSize.width * scale, height: artSize.height * scale, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func tint(_ c: (Double, Double, Double)) -> Color {
        Color(red: c.0 / 255, green: c.1 / 255, blue: c.2 / 255)
    }

    private func glow(_ c: (Double, Double, Double), falloff: Double, radius: CGFloat) -> some View {
        // Typed on purpose: Xcode 16's compiler can't tell Double from CGFloat in `1 - d` here.
        let steps: [Double] = [0, 0.2, 0.4, 0.6, 0.8, 1]
        let stops: [Gradient.Stop] = steps.map { d in
            Gradient.Stop(color: tint(c).opacity(pow(1 - d, falloff)), location: CGFloat(d))
        }
        return Circle().fill(RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: radius))
    }
}

// MARK: - Life

/// One moment of the hall's life: who has his eyes shut, how far Grotmund's rag and Osric's mug
/// have gone, how bright each flame is.
struct TavernFrame {
    var blinks: [String: Bool] = [:]
    var groth: Double = 0
    var osric: Double = 0
    var light: [String: Double] = [:]
}

/// The clock of the hall and the room. A reference, so the schedules survive redraws; it is read
/// only from the timeline (prototype v3, 2026-12-27).
final class TavernLife {
    let epoch = Date.timeIntervalSinceReferenceDate
    private var nextBlink: [String: Double] = [:]
    private var blinkUntil: [String: Double] = [:]
    private var wipeAt = Double.random(in: 1.5...3)
    private var wipeStart = -1.0
    private var sipAt = Double.random(in: 3...6)
    private var sipStart = -1.0
    private var gustStart = -10.0
    private var gustAt = Double.random(in: 3...8)
    private var phases: [String: (Double, Double, Double)] = [:]

    func now() -> Double { Date.timeIntervalSinceReferenceDate - epoch }

    func frame(at t: Double, lighting: TavernLighting, still: Bool) -> TavernFrame {
        var f = TavernFrame()
        // A draught now and then: the fire bows and comes back.
        if t >= gustAt {
            gustStart = t
            gustAt = t + Double.random(in: 4...9)
        }
        let gust = max(0, 1 - (t - gustStart) / 0.9)
        for light in lighting.lights {
            guard !still, light.amp > 0 else {
                f.light[light.id] = 1
                continue
            }
            let p = phase(light.id)
            var v = 1 + light.amp * (0.55 * sin(t * light.hz.0 * 2 * .pi + p.0)
                                     + 0.3 * sin(t * light.hz.1 * 2 * .pi + p.1)
                                     + 0.15 * sin(t * light.hz.2 * 2 * .pi + p.2))
            if light.gust { v -= gust * 0.18 }
            f.light[light.id] = v
        }
        guard !still else { return f }

        for id in TavernArt.blinks.keys {
            let next = nextBlink[id] ?? (t + Double.random(in: 1...4))
            if nextBlink[id] == nil { nextBlink[id] = next }
            if t >= next {
                blinkUntil[id] = t + 0.13
                nextBlink[id] = t + (Double.random(in: 0...1) < 0.18 ? 0.3 : Double.random(in: 2.4...6.2))
            }
            f.blinks[id] = t < (blinkUntil[id] ?? 0)
        }

        // Grotmund wipes the bar.
        if wipeStart < 0, t > wipeAt { wipeStart = t }
        if wipeStart >= 0 {
            let u = t - wipeStart
            if u < 1.9 {
                f.groth = -3.2 * sin(u / 1.9 * .pi * 3) * sin(u / 1.9 * .pi)
            } else {
                wipeStart = -1
                wipeAt = t + Double.random(in: 2.5...5.5)
            }
        }

        // Osric lifts his mug, holds it trembling, puts it down.
        if sipStart < 0, t > sipAt { sipStart = t }
        if sipStart >= 0 {
            let u = t - sipStart, up = 0.55, hold = 1.5, down = 0.7
            if u < up {
                f.osric = 6.5 * ease(u / up)
            } else if u < up + hold {
                f.osric = 6.5 + 0.7 * sin((u - up) * 22) * (1 - (u - up) / hold)
            } else if u < up + hold + down {
                f.osric = 6.5 * (1 - ease((u - up - hold) / down))
            } else {
                sipStart = -1
                sipAt = t + Double.random(in: 5...10)
            }
        }
        return f
    }

    private func phase(_ id: String) -> (Double, Double, Double) {
        if let p = phases[id] { return p }
        let p = (Double.random(in: 0...6), Double.random(in: 0...6), Double.random(in: 0...6))
        phases[id] = p
        return p
    }

    private func ease(_ x: Double) -> Double {
        x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2
    }
}
