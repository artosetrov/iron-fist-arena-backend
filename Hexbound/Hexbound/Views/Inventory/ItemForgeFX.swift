import SwiftUI

// The blacksmith on the item card (Art, 2026-12-23: the UPGRADED stamp was
// "шаблонная", sat on the art and was too heavy; "а также анимация апгрейда").
//
// While the server rolls, the hammer strikes the item: it jolts, flashes white
// and throws sparks, and heats up a little with every blow. The verdict lands
// with one last blow:
// - success: a ring of sparks, the heat runs up the metal from the bottom and
//   cools to a gold glint, then the item's own +N tab drops under it;
// - protected: the blow and a cold ring, the tab stays;
// - failed: the blow, the item shudders, dust falls, the tab turns grey.
// No scale on the item; Reduce Motion skips all of it and shows the tab.

/// What the anvil is doing with the open item.
enum ItemForgePhase: Equatable {
    case idle
    case striking
    case landed(ItemUpgradeOutcome)
}

/// One frame of the forge, read off the clock.
struct ItemForgeLook {
    var jolt: CGFloat = 0        // pt down
    var shake: CGFloat = 0       // pt sideways
    var flash: Double = 0        // white over the art
    var heat: Double = 0         // ember over the art
    var heatBand: Double = -1    // 0…1 bottom→top front of the heat sweep, <0 = none
    var glint: Double = -1       // 0…1 gold light across, <0 = none
    var sparks: Double = 0       // opacity of the spark burst
    var sparksSpread: Double = 0 // 0…1 how far they flew
    var sparksTurn: Double = 0
    var ring: Double = 0         // opacity
    var ringSpread: Double = 0   // 0…1
    var ringCold = false
    var dust: Double = 0         // opacity of the falling dust
    var dustFall: Double = 0     // 0…1
    var ashen = false

    static let blowPeriod: Double = 0.42
    /// How long the verdict plays; after it the clock stops.
    static let landDuration: Double = 1.7

    static func striking(_ s: Double) -> ItemForgeLook {
        var look = ItemForgeLook()
        let age = s.truncatingRemainder(dividingBy: blowPeriod)
        let blow = Int(s / blowPeriod)
        look.jolt = age < 0.05 ? 5 * age / 0.05 : 5 * max(0, 1 - (age - 0.05) / 0.18)
        look.flash = 0.3 * max(0, 1 - age / 0.12)
        look.heat = 0.32 * min(1, s / 1.6)
        look.sparks = max(0, 1 - age / 0.3)
        look.sparksSpread = min(1, age / 0.3)
        look.sparksTurn = Double(blow) * 47
        return look
    }

    static func landed(_ outcome: ItemUpgradeOutcome, _ l: Double) -> ItemForgeLook {
        var look = ItemForgeLook()
        // The last blow, harder.
        look.jolt = l < 0.05 ? 7 * l / 0.05 : 7 * max(0, 1 - (l - 0.05) / 0.22)
        look.flash = 0.6 * max(0, 1 - l / 0.2)
        look.sparks = max(0, 1 - l / 0.5)
        look.sparksSpread = min(1, l / 0.5)
        look.sparksTurn = 23
        switch outcome {
        case .success:
            look.ring = max(0, 1 - l / 0.6)
            look.ringSpread = min(1, l / 0.6)
            // The heat climbs the metal, holds, then cools.
            look.heatBand = min(1, max(0, (l - 0.12) / 0.7))
            look.heat = l < 0.85 ? 0.65 : 0.65 * max(0, 1 - (l - 0.85) / 0.6)
            if l > 1.05 && l < 1.55 { look.glint = (l - 1.05) / 0.5 }
        case .protected:
            look.ring = max(0, 1 - l / 0.6)
            look.ringSpread = min(1, l / 0.6)
            look.ringCold = true
        case .failed, .dropped:
            look.sparks *= 0.6
            look.shake = CGFloat(sin(l * 58) * 6 * max(0, 1 - l / 0.5))
            look.dust = l < 0.15 ? l / 0.15 : max(0, 1 - (l - 0.15) / 0.9)
            look.dustFall = min(1, l / 1.05)
            look.ashen = true
        }
        return look
    }
}

/// The sparks, ring and dust thrown off the item, centred on the art.
struct ItemForgeBurst: View {
    let look: ItemForgeLook
    let size: CGFloat

    var body: some View {
        ZStack {
            if look.ring > 0 {
                Image(decorative: "fx-ring")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size * (0.5 + 0.9 * look.ringSpread), height: size * (0.5 + 0.9 * look.ringSpread))
                    .colorMultiply(look.ringCold ? DarkFantasyTheme.itemCardStampMintTop : DarkFantasyTheme.goldBright)
                    .opacity(look.ring)
                    .blendMode(.plusLighter)
            }
            if look.sparks > 0 {
                Image(decorative: "fx-sparks")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size * (0.55 + 0.6 * look.sparksSpread), height: size * (0.55 + 0.6 * look.sparksSpread))
                    .rotationEffect(.degrees(look.sparksTurn))
                    .opacity(look.sparks)
                    .blendMode(.plusLighter)
            }
            if look.dust > 0 {
                HStack(spacing: size * 0.18) {
                    Image(decorative: "fx-dust-1").resizable().frame(width: size * 0.3, height: size * 0.3)
                    Image(decorative: "fx-dust-2").resizable().frame(width: size * 0.36, height: size * 0.36)
                    Image(decorative: "fx-dust-3").resizable().frame(width: size * 0.28, height: size * 0.28)
                }
                .offset(y: size * (0.2 + 0.25 * look.dustFall))
                .opacity(look.dust * 0.8)
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - The level tab under the art

/// The item's own +N tab — the one it wears in the bag — hanging under the
/// art after the anvil has spoken. Drops in with a clank; grey after a fail.
struct ItemForgeMark: View {
    let outcome: ItemUpgradeOutcome

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropped = false

    private static let height: CGFloat = 40

    private var level: Int { outcome.level }
    private var won: Bool { if case .success = outcome { return true } else { return false } }
    private var lost: Bool {
        switch outcome {
        case .failed, .dropped: return true
        default: return false
        }
    }

    var body: some View {
        let hot = level >= 6
        let asset = hot ? "slot-tab-level-hot" : "slot-tab-level"
        Text(level > 0 ? "+\(level)" : "+0")
            .font(DarkFantasyTheme.numeralLarge)
            .monospacedDigit()
            .foregroundStyle(lost ? DarkFantasyTheme.textSecondary
                             : hot ? DarkFantasyTheme.itemSlotLevelInkHot : DarkFantasyTheme.itemSlotLevelInk)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
            .offset(y: -1)
            .frame(width: Self.height * ItemSlotMetrics.tabAspect, height: Self.height)
            .background {
                Image(decorative: asset)
                    .resizable()
                    .interpolation(.high)
                    .saturation(lost ? 0.1 : 1)
                    .brightness(lost ? -0.15 : 0)
            }
            .shadow(color: (won ? DarkFantasyTheme.gold : DarkFantasyTheme.bgAbyss).opacity(won ? DarkFantasyTheme.opacityStrong : 0), radius: 10)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
            .opacity(dropped ? 1 : 0)
            .offset(y: dropped ? 0 : -22)
            .onAppear {
                if reduceMotion {
                    dropped = true
                } else {
                    withAnimation(MotionConstants.springBouncy.delay(0.38)) { dropped = true }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        switch outcome {
        case .success(let level): "Upgraded to plus \(level)"
        case .protected(let level): "Upgrade failed, protected at plus \(level)"
        case .dropped(let level): "Upgrade failed, dropped to plus \(level)"
        case .failed(let level): "Upgrade failed, stays at plus \(level)"
        }
    }
}

/// "+8 → +9" before and during a strike: the two tabs the item will wear.
struct ItemForgeLevelTabs: View {
    let from: Int
    let to: Int

    private static let height: CGFloat = 34

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            tab(from, dim: true)
            Image("ui-arrow-right")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2)
            tab(to, dim: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("From plus \(from) to plus \(to)")
    }

    private func tab(_ level: Int, dim: Bool) -> some View {
        let hot = level >= 6
        return Text("+\(level)")
            .font(DarkFantasyTheme.numeral)
            .monospacedDigit()
            .foregroundStyle(dim ? DarkFantasyTheme.textSecondary
                             : hot ? DarkFantasyTheme.itemSlotLevelInkHot : DarkFantasyTheme.itemSlotLevelInk)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
            .offset(y: -1)
            .frame(width: Self.height * ItemSlotMetrics.tabAspect, height: Self.height)
            .background {
                Image(decorative: hot ? "slot-tab-level-hot" : "slot-tab-level")
                    .resizable()
                    .interpolation(.high)
                    .brightness(dim ? -0.2 : 0)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
    }
}
