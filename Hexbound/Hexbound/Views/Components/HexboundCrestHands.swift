import SwiftUI

// MARK: - The bony hands
//
// The two skeletal hands that hold the crest from below (2026-12-19, Art:
// "I want the bony fingers to move"). The painted claws are cut into a rig
// (`scripts/crest_hand_rig.py`): the hand and wrist, four fingers cut at the
// knuckle and the thumb's tip, each on the hand's full canvas so the layers
// line up and every joint is a fixed point. The right hand is the left one
// mirrored.
//
// What they do (all scaled by `life`, so they hold still while the crest
// assembles):
// - drum: every 2.8 s the fingers tap the plate one after another, little
//   finger first — each lifts (straightens), strikes (curls) and settles;
// - grip: every 7.5 s the whole hand closes on the edge for a moment;
// - strain: while a hero throws himself at the slate the fingers clutch;
// - the thumb never quite rests.
// A finger "lifting" is drawn by stretching it from its knuckle and turning
// it a few degrees — a rig deformation of the sprite, not a UI scale effect.

struct CrestHands: View {
    /// Seconds on the crest's clock.
    let time: Double
    /// 0 while the crest assembles, 1 once it idles.
    let life: Double
    /// A hero straining in the stone (0…1): the hands hold on.
    var strain: Double = 0

    /// Height ÷ width of the pair (the painted claws are 600 × 399 px).
    static let aspect: CGFloat = 399.0 / 600.0

    /// The right hand runs this far behind the left, so they never tap together.
    private static let rightHandLag: Double = 1.37

    var body: some View {
        HStack(spacing: 0) {
            hand(time: time)
            hand(time: time - Self.rightHandLag)
                .scaleEffect(x: -1, y: 1)
        }
        .accessibilityHidden(true)
    }

    // MARK: Rig

    private enum Finger: CaseIterable {
        case pinky, ring, middle, index

        var asset: String {
            switch self {
            case .pinky: return "crest-hand-pinky"
            case .ring: return "crest-hand-ring"
            case .middle: return "crest-hand-middle"
            case .index: return "crest-hand-index"
            }
        }

        /// The knuckle, as a fraction of the 300 × 399 px hand canvas.
        var pivot: UnitPoint {
            switch self {
            case .pinky: return UnitPoint(x: 50.0 / 300, y: 159.0 / 399)
            case .ring: return UnitPoint(x: 89.0 / 300, y: 135.0 / 399)
            case .middle: return UnitPoint(x: 132.0 / 300, y: 123.0 / 399)
            case .index: return UnitPoint(x: 181.0 / 300, y: 131.0 / 399)
            }
        }

        /// When this finger taps in the drum roll (little finger first).
        var beat: Double {
            switch self {
            case .pinky: return 0
            case .ring: return 0.13
            case .middle: return 0.26
            case .index: return 0.39
            }
        }
    }

    private static let thumbPivot = UnitPoint(x: 263.0 / 300, y: 157.0 / 399)

    /// A finger's pose: degrees turned and how far it is stretched (1 at rest).
    private struct Pose {
        var angle: Double = 0
        var stretch: Double = 1

        static func + (a: Pose, b: Pose) -> Pose {
            Pose(angle: a.angle + b.angle, stretch: a.stretch + b.stretch - 1)
        }

        func scaled(_ k: Double) -> Pose {
            Pose(angle: angle * k, stretch: 1 + (stretch - 1) * k)
        }
    }

    private func hand(time t: Double) -> some View {
        ZStack {
            Image("crest-hand-base").resizable()
            ForEach(Finger.allCases, id: \.self) { finger in
                let pose = (Self.drum(finger, at: t) + Self.grip(at: t) + Self.clutch(strain))
                    .scaled(life)
                Image(finger.asset)
                    .resizable()
                    .scaleEffect(x: 1, y: CGFloat(pose.stretch), anchor: finger.pivot)
                    .rotationEffect(.degrees(pose.angle), anchor: finger.pivot)
            }
            let thumb = (Self.thumbIdle(at: t) + Self.grip(at: t).scaled(0.6) + Self.clutch(strain).scaled(0.6))
                .scaled(life)
            Image("crest-hand-thumb")
                .resizable()
                .scaleEffect(x: 1, y: CGFloat(thumb.stretch), anchor: Self.thumbPivot)
                .rotationEffect(.degrees(thumb.angle), anchor: Self.thumbPivot)
        }
        .aspectRatio(300.0 / 399.0, contentMode: .fit)
    }

    // MARK: Motion

    /// One tap of the drum roll: lift (straighten), strike (curl), settle.
    private static func drum(_ finger: Finger, at t: Double) -> Pose {
        let period = 2.8
        guard t >= 0 else { return Pose() }
        let u = (t - finger.beat).truncatingRemainder(dividingBy: period)
        guard u >= 0 else { return Pose() }
        let lift = Pose(angle: -4, stretch: 1.07)
        let strike = Pose(angle: 2, stretch: 0.92)
        switch u {
        case ..<0.12:
            return mix(Pose(), lift, ease(u / 0.12))
        case ..<0.20:
            return mix(lift, strike, ease((u - 0.12) / 0.08))
        case ..<0.38:
            return mix(strike, Pose(), ease((u - 0.20) / 0.18))
        default:
            return Pose()
        }
    }

    /// Every 7.5 s the hand closes on the plate's edge, holds, lets go.
    private static func grip(at t: Double) -> Pose {
        let period = 7.5
        guard t >= 0 else { return Pose() }
        let u = (t + 3.0).truncatingRemainder(dividingBy: period)
        let closed = Pose(angle: 3, stretch: 0.9)
        switch u {
        case ..<0.25:
            return mix(Pose(), closed, ease(u / 0.25))
        case ..<0.85:
            return closed
        case ..<1.25:
            return mix(closed, Pose(), ease((u - 0.85) / 0.4))
        default:
            return Pose()
        }
    }

    /// Holding on while the stone heaves.
    private static func clutch(_ strain: Double) -> Pose {
        Pose(angle: 2.5 * strain, stretch: 1 - 0.07 * strain)
    }

    /// The thumb's tip never quite rests.
    private static func thumbIdle(at t: Double) -> Pose {
        Pose(angle: 3 * sin(t * 1.7) + 1.5 * sin(t * 4.3 + 0.8), stretch: 1)
    }

    private static func mix(_ a: Pose, _ b: Pose, _ k: Double) -> Pose {
        Pose(angle: a.angle + (b.angle - a.angle) * k, stretch: a.stretch + (b.stretch - a.stretch) * k)
    }

    private static func ease(_ x: Double) -> Double {
        let k = min(max(x, 0), 1)
        return k * k * (3 - 2 * k)
    }
}
