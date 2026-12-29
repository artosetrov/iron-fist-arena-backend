import Foundation
import simd

// MARK: - Weather over the city and the land outside its wall

/// Five skies. The hour picks one, the same for everybody; a tap on the moon
/// turns to the next; Settings → Graphics can keep one (`GraphicsLoad.Choice.sky`).
enum CityWeather: Int, CaseIterable {
    case skullMoon, storm, bloodMoon, hexFog, boneAsh

    var name: String {
        switch self {
        case .skullMoon: return "Skull Moon"
        case .storm: return "Storm"
        case .bloodMoon: return "Blood Moon"
        case .hexFog: return "Hex Fog"
        case .boneAsh: return "Bone Ash"
        }
    }

    var line: String {
        switch self {
        case .skullMoon: return "He is watching. He has been dead for ages and still he is watching."
        case .storm: return "The city gets its wash. The blood stays."
        case .bloodMoon: return "The dead god has opened one eye."
        case .hexFog: return "Breathe through your nose. Better, don't."
        case .boneAsh: return "Somewhere a graveyard is on fire."
        }
    }

    var next: CityWeather { Self(rawValue: (rawValue + 1) % Self.allCases.count) ?? .skullMoon }

    /// Clear nights between the bad ones.
    private static let order: [CityWeather] = [.skullMoon, .storm, .skullMoon, .bloodMoon, .skullMoon, .hexFog, .skullMoon, .boneAsh]
    /// Three minutes each: a visit or two to the city sees a change.
    private static let turn: TimeInterval = 180

    static func slot(at date: Date) -> Int { Int(date.timeIntervalSince1970 / turn) }
    static func at(slot: Int) -> CityWeather { order[slot % order.count] }
}

/// Everything a weather changes, as plain numbers, so one sky can turn into
/// another. Light and matter of the painting, not interface colours.
struct CitySky: Equatable {
    var top: SIMD3<Float>
    var low: SIMD3<Float>
    /// Haze over the horizon: colour, strength.
    var horizon: SIMD4<Float>
    /// Light on the ground.
    var tint: SIMD3<Float>
    var moon: SIMD3<Float>
    var glow: SIMD3<Float>
    var cloud: Float
    var rain: Float = 0
    var ash: Float = 0
    var fog: Float
    var fogColor: SIMD3<Float>
    var ember: Float
    /// How awake the dead god is.
    var eyes: Float
    var wind: Float
    var hex: Float = 0

    private static func rgb(_ r: Float, _ g: Float, _ b: Float) -> SIMD3<Float> { SIMD3(r, g, b) / 255 }
    private static func haze(_ r: Float, _ g: Float, _ b: Float, _ a: Float) -> SIMD4<Float> { SIMD4(rgb(r, g, b), a) }

    init(_ weather: CityWeather) {
        switch weather {
        case .skullMoon:
            top = Self.rgb(10, 14, 30); low = Self.rgb(52, 60, 84); horizon = Self.haze(30, 40, 66, 0.42)
            tint = SIMD3(1, 1, 1); moon = Self.rgb(255, 244, 214); glow = Self.rgb(190, 200, 230); cloud = 0.75
            fog = 0.16; fogColor = SIMD3(0.30, 0.35, 0.42); ember = 0.5; eyes = 0.15; wind = 0.35
        case .storm:
            top = Self.rgb(8, 11, 18); low = Self.rgb(34, 42, 54); horizon = Self.haze(16, 22, 34, 0.66)
            tint = SIMD3(0.68, 0.76, 0.9); moon = Self.rgb(120, 130, 150); glow = Self.rgb(70, 84, 110); cloud = 1
            rain = 1
            fog = 0.3; fogColor = SIMD3(0.24, 0.29, 0.36); ember = 0.15; eyes = 0.1; wind = 1
        case .bloodMoon:
            top = Self.rgb(24, 5, 8); low = Self.rgb(112, 26, 20); horizon = Self.haze(58, 10, 14, 0.55)
            tint = SIMD3(1.12, 0.76, 0.7); moon = Self.rgb(255, 74, 48); glow = Self.rgb(255, 60, 34); cloud = 0.8
            ash = 0.12
            fog = 0.16; fogColor = SIMD3(0.34, 0.09, 0.08); ember = 1.6; eyes = 1; wind = 0.5
        case .hexFog:
            top = Self.rgb(8, 18, 16); low = Self.rgb(38, 72, 48); horizon = Self.haze(18, 44, 34, 0.6)
            tint = SIMD3(0.8, 0.98, 0.84); moon = Self.rgb(170, 255, 170); glow = Self.rgb(90, 220, 110); cloud = 0.6
            hex = 1
            fog = 1; fogColor = SIMD3(0.17, 0.33, 0.22); ember = 0.2; eyes = 0.5; wind = 0.15
        case .boneAsh:
            top = Self.rgb(22, 22, 26); low = Self.rgb(92, 88, 88); horizon = Self.haze(66, 64, 70, 0.6)
            tint = SIMD3(0.92, 0.93, 0.97); moon = Self.rgb(230, 226, 220); glow = Self.rgb(150, 146, 146); cloud = 0.9
            ash = 1
            fog = 0.34; fogColor = SIMD3(0.44, 0.43, 0.44); ember = 0.3; eyes = 0.1; wind = 0.6
        }
    }

    /// `k` of the way from this sky to another.
    func turned(to other: CitySky, by k: Float) -> CitySky {
        func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * k }
        var sky = self
        sky.top = simd_mix(top, other.top, SIMD3(repeating: k))
        sky.low = simd_mix(low, other.low, SIMD3(repeating: k))
        sky.horizon = simd_mix(horizon, other.horizon, SIMD4(repeating: k))
        sky.tint = simd_mix(tint, other.tint, SIMD3(repeating: k))
        sky.moon = simd_mix(moon, other.moon, SIMD3(repeating: k))
        sky.glow = simd_mix(glow, other.glow, SIMD3(repeating: k))
        sky.fogColor = simd_mix(fogColor, other.fogColor, SIMD3(repeating: k))
        sky.cloud = mix(cloud, other.cloud)
        sky.rain = mix(rain, other.rain)
        sky.ash = mix(ash, other.ash)
        sky.fog = mix(fog, other.fog)
        sky.ember = mix(ember, other.ember)
        sky.eyes = mix(eyes, other.eyes)
        sky.wind = mix(wind, other.wind)
        sky.hex = mix(hex, other.hex)
        return sky
    }
}

// MARK: - One sky for the city and the land

/// The sky of this moment. The hub and the open world both ask here, so the
/// storm over the city is the storm on the road. Whoever is on screen winds
/// it: `sky(step:isStill:)` once a frame.
@MainActor
final class WeatherClock {
    static let shared = WeatherClock()
    private init() {}

    private var slot = -1
    private(set) var weather = CityWeather.skullMoon
    private var from = CitySky(.skullMoon)
    private var turned: Float = 1
    /// The first sky is simply there; the ones after it roll in.
    private var hasBegun = false

    /// The next sky, until the hour brings its own. A sky kept in Settings stays.
    func turnNext(isStill: Bool) {
        guard GraphicsLoad.drawsWeather, GraphicsLoad.choice.sky == nil else { return }
        turn(to: weather.next, isStill: isStill)
    }

    private func turn(to next: CityWeather, isStill: Bool) {
        guard next != weather else { return }
        from = sky
        weather = next
        turned = isStill ? 1 : 0
    }

    private var sky: CitySky {
        let to = CitySky(weather)
        guard turned < 1 else { return to }
        return from.turned(to: to, by: turned * turned * (3 - 2 * turned))
    }

    /// `step`: seconds since the frame before.
    func sky(step: Double, isStill: Bool) -> CitySky {
        guard GraphicsLoad.drawsWeather else {
            // Weather is off in Settings: one clear night. The hour picks the sky when it is back.
            weather = .skullMoon
            slot = -1
            turned = 1
            hasBegun = false
            var clear = CitySky(.skullMoon)
            clear.fog = 0
            clear.ember = 0
            return clear
        }
        var wanted = weather
        if let kept = GraphicsLoad.choice.sky {
            wanted = kept
            // Let go of in Settings, the hour picks again.
            slot = -1
        } else {
            let now = CityWeather.slot(at: Date())
            if now != slot {
                slot = now
                wanted = CityWeather.at(slot: now)
            }
        }
        turn(to: wanted, isStill: isStill || !hasBegun)
        hasBegun = true
        turned = min(1, turned + Float(step / 3))
        return sky
    }
}

// MARK: - The omen

/// In a storm, once in a great while, a strike shows He Who Remembers standing over the
/// land: his shadow across the open world, the sockets blazing on the hub's horizon. The
/// king's herald says he is dead. Art, 2026-12-26: "very rarely the lord of this world looks out,
/// in the worst weather, with lightning", then "sew a secret into the omen".
///
/// The secret is in the shadow itself: his right arm ends in a stump, his left hand is
/// whole. So the left hand the Night Feeders keep under the city is not his. Whoever saw
/// the shadow carries the rumour into the city (`CityTalk`: the cultist, then Old Umber).
enum Omen {
    /// One strike in this many is his. A storm watched to its end has about seventeen.
    static let odds = 40
    /// Seconds before he can be seen again.
    static let rest: Double = 120
    /// What a witness has to ask about.
    static let rumour = "shadow"

    /// Whether the strike that begins now is his. `quiet`: seconds since he was last seen.
    static func shows(after quiet: Double) -> Bool {
        #if DEBUG
        if test != nil { return true }
        #endif
        return quiet >= rest && Int.random(in: 0..<odds) == 0
    }

    /// 0…1 of a strike's light while `bolt` burns from 1 down to 0. His strike beats
    /// three times: long enough to be sure of what was seen.
    static func flash(bolt: Double, isHis: Bool) -> Double {
        guard bolt > 0 else { return 0 }
        guard isHis else {
            if bolt > 0.86 { return 1 }
            return bolt > 0.74 ? 0.15 : bolt * 0.9
        }
        if bolt > 0.93 { return 1 }
        if bolt > 0.87 { return 0.15 }
        if bolt > 0.74 { return 0.95 }
        if bolt > 0.69 { return 0.2 }
        return min(0.8, bolt * 1.2)
    }

    /// How much of a strike burns out in a second.
    static func fade(isHis: Bool) -> Double { isHis ? 0.9 : 1.9 }

    /// How much of him the strike still shows.
    static func presence(bolt: Double) -> Double { min(1, bolt * 4) }

    /// What is left of a strike after `step` seconds.
    static func burn(_ bolt: Double, step: Double, isHis: Bool) -> Double {
        let left = max(0, bolt - step * fade(isHis: isHis))
        #if DEBUG
        if isHis, test == .held { return max(left, 0.8) }
        #endif
        return left
    }

    #if DEBUG
    enum Test { case every, held }
    /// `.every`: each strike is his (`OMEN_TEST=1`, to look at him on a phone). `.held`:
    /// and it does not burn out, for the pictures (`WeatherPreviewView`).
    nonisolated(unsafe) static var test: Test? = ProcessInfo.processInfo.environment["OMEN_TEST"] == nil ? nil : .every
    #endif
}
