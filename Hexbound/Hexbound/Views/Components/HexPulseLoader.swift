import SwiftUI

// MARK: - HexPulseLoader
/// Unified loading indicator for the entire app.
/// Replaces ProgressView(), LoadingOverlay diamonds, and SplashView spinner.
///
/// Since 2026-12-18 it is the forged seal (`ForgedSeal`): the gear ticks behind
/// the hex frame, the dial turns like a lock, the stone breathes light. The
/// sizes and the footprint are the old ones, so no screen moved.
///
/// Usage:
///   HexPulseLoader()                       // .standard — section loading
///   HexPulseLoader(.micro)                 // 18 pt — the smallest spot
///   HexPulseLoader(.compact)               // inline placeholders
///   HexPulseLoader(.large)                 // full-screen overlay
///   HexPulseLoader(.large, message: "LOADING")  // with text and a forged rule under it
///
/// A busy button does not swap its caption for a loader any more — keep the
/// caption and add `.buttonLoading(isBusy)` (cogs turn at the ends of the plate).

struct HexPulseLoader: View {
    let size: Size
    let message: String?
    /// Kept for its call sites: the seal is painted and takes no tint.
    let tintColor: Color

    enum Size {
        case micro      // 18 pt
        case compact    // 32 pt spot — small placeholders
        case standard   // 50 pt spot — section loading
        case large      // 100 pt spot — overlay / splash

        var dimension: CGFloat {
            switch self {
            case .micro: return 18
            case .compact: return 32
            case .standard: return 50
            case .large: return 100
            }
        }

        /// The space the loader takes, as before the seal (the old glow's box).
        var footprint: CGFloat { self == .micro ? dimension : dimension * 1.6 }

        /// The seal's height inside that space.
        var sealSize: CGFloat { self == .micro ? dimension : dimension * 1.28 }
    }

    init(_ size: Size = .standard, message: String? = nil, tintColor: Color = DarkFantasyTheme.gold) {
        self.size = size
        self.message = message
        self.tintColor = tintColor
    }

    var body: some View {
        VStack(spacing: size == .large ? LayoutConstants.spaceLG : LayoutConstants.spaceMS) {
            ForgedSeal(size: size.sealSize)
                .frame(width: size.footprint, height: size.footprint)

            if let message {
                Text(message)
                    .font(size == .large ? DarkFantasyTheme.section : DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .tracking(size == .large ? 4 : 2)
                    .textCase(nil) // Pirata One: title case, never capitals (2026-12-21)
                    .shadow(color: DarkFantasyTheme.goldBright.opacity(0.3), radius: 12)
            }

            if size == .large {
                ForgedDivider()
                    .frame(width: 140)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(message ?? "Loading"))
    }
}

// MARK: - Convenience for the old in-button loader

extension HexPulseLoader {
    /// Was the dark loader inside gold buttons. Prefer `.buttonLoading(_:)` on
    /// the button; this stays for the spots that are not buttons.
    static func onGold() -> HexPulseLoader {
        HexPulseLoader(.micro, tintColor: DarkFantasyTheme.textOnGold)
    }
}
