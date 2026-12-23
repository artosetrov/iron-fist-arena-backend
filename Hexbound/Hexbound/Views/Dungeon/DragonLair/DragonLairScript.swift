import CoreGraphics
import Foundation

// MARK: - The clock of the lair

/// Everything in the lair is read off one clock, in seconds since the player
/// came in: he wakes (0…4), the party runs in (4.1), then the fight goes round
/// in ten-second loops. Pure functions, so the painting, the party and the
/// sign can each redraw at their own pace and still agree.
enum LairScript {
    static let roarAt = 3.5
    static let partyAt = 4.1
    static let fightAt = 5.6
    static let signAt = 6.4
    static let loop = 10.0
    /// When he breathes, inside the loop.
    static let breathAt = 5.0
    /// Reduce Motion: a moment when he is awake and nothing is going on.
    static let stillTime = 60.0

    static func ease(_ from: Double, _ to: Double, _ x: Double) -> Double {
        let p = min(1, max(0, (x - from) / (to - from)))
        return p * p * (3 - 2 * p)
    }

    /// Where the fight stands in its loop, or nil before it starts.
    static func beat(at time: Double) -> Double? {
        let f = time - fightAt
        return f < 0 ? nil : f.truncatingRemainder(dividingBy: loop)
    }

    static func roar(at time: Double, tappedAt: Double?) -> Double {
        func one(_ since: Double) -> Double {
            since < 0 ? 0 : ease(0, 0.16, since) * (1 - ease(1.1, 2.1, since))
        }
        var level = one(time - roarAt)
        if let beat = beat(at: time) { level = max(level, one(beat - breathAt)) }
        if let tappedAt { level = max(level, one(time - tappedAt)) }
        return level
    }

    // MARK: Throws

    enum Hero: Int, CaseIterable {
        case guardian, warrior, warlock, assassin
    }

    /// A die: raised over the hero's head, let go, and where on him it lands.
    struct Throw {
        let hero: Hero
        let raise: Double
        let release: Double
        let land: Double
        let target: CGPoint
    }

    static let throwList: [Throw] = [
        Throw(hero: .warlock, raise: 0.1, release: 0.75, land: 1.12, target: CGPoint(x: 214, y: 392)),
        Throw(hero: .warrior, raise: 0.95, release: 1.7, land: 2.05, target: CGPoint(x: 172, y: 470)),
        Throw(hero: .assassin, raise: 1.95, release: 2.65, land: 3.0, target: CGPoint(x: 240, y: 462)),
        Throw(hero: .warlock, raise: 3.05, release: 3.7, land: 4.07, target: CGPoint(x: 196, y: 408)),
        // He has breathed: all four answer.
        Throw(hero: .warrior, raise: 7.0, release: 7.7, land: 8.05, target: CGPoint(x: 166, y: 452)),
        Throw(hero: .assassin, raise: 7.1, release: 7.9, land: 8.25, target: CGPoint(x: 242, y: 448)),
        Throw(hero: .guardian, raise: 7.1, release: 8.1, land: 8.45, target: CGPoint(x: 190, y: 486)),
        Throw(hero: .warlock, raise: 7.2, release: 8.3, land: 8.66, target: CGPoint(x: 206, y: 392)),
    ]
}

// MARK: - The dragon

/// How the dragon looks at one moment: the shader's inputs.
struct LairDragonPose {
    var eyes = CGPoint(x: 1, y: 1)
    var runes = 1.5
    var jaw = 1.0
    var light = 1.0
    var lightning = 0.0
    var roar = 0.0
    var hit = 0.0

    /// Awake and still.
    static let still = LairDragonPose()

    init() {}

    init(time: Double, tappedAt: Double?) {
        roar = LairScript.roar(at: time, tappedAt: tappedAt)
        lightning = Self.bolt(time - 0.35, 0.5) + Self.bolt(time - 1.15, 0.9) + Self.bolt(time - 3.55, 1)
        if time > 8 {
            let since = (time - 8).truncatingRemainder(dividingBy: 9.7)
            if since < 0.7 { lightning += 0.45 * exp(-since * 8) }
        }

        // The two pairs of eyes blink apart.
        var lids = 1.0
        var lidsAbove = 1.0
        if time > 7 {
            let blink = time.truncatingRemainder(dividingBy: 5.3)
            if blink < 0.16 { lids = abs(blink - 0.08) / 0.08 }
            if (time + 2.1).truncatingRemainder(dividingBy: 4.1) < 0.16 { lidsAbove = 0 }
        }
        eyes = CGPoint(x: LairScript.ease(1.75, 1.95, time) * lids,
                       y: LairScript.ease(2.5, 2.62, time) * lidsAbove)
        runes = 1.5 * LairScript.ease(2.1, 3.9, time)
        jaw = LairScript.ease(3.45, 3.62, time)
        light = 0.05 + 0.28 * LairScript.ease(2.2, 3.4, time) + 0.67 * LairScript.ease(3.45, 3.8, time)
        if time < 2.2 { light += lightning * 0.16 }

        if let beat = LairScript.beat(at: time) {
            for die in LairScript.throwList {
                let since = beat - die.land
                if since >= 0, since < 0.4 { hit = max(hit, exp(-since * 9)) }
            }
        }
    }

    private static func bolt(_ since: Double, _ power: Double) -> Double {
        guard since >= 0, since < 0.7 else { return 0 }
        let second = since > 0.16 ? 0.8 * exp(-(since - 0.16) * 11) : 0
        return power * (exp(-since * 9) + second)
    }
}
