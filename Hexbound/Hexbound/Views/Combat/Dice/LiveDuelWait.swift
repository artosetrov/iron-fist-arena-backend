//
//  LiveDuelWait.swift
//  Hexbound
//
//  Live duels (docs/06_game_systems/LIVE_DUELS.md): the fuse a wait burns down
//  on. The call under the hero's widget has one (`LiveCallBanner`), and so has
//  the hall where a rival is awaited and Ready is said (`LiveDuelHall`).
//
//  The panel that stood on the shut curtain until 2026-12-29 is gone: the hall
//  took its place.
//

import SwiftUI

// MARK: - The fuse

/// A call's time burning down: the kit's bar uncovered from full to nothing,
/// the seconds beside it. Red for the last five.
struct LiveFuse: View {
    /// When it burns out, by this device's clock.
    let ends: Date
    /// The whole length, in seconds.
    let span: Double
    var height: CGFloat = 16

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: reduceMotion ? 1 : 0.1)) { context in
            let left = max(0, ends.timeIntervalSince(context.date))
            let isLast = left <= 5
            HStack(spacing: LayoutConstants.spaceSM) {
                ForgedProgressBar(
                    fraction: span > 0 ? min(1, left / span) : 0,
                    height: height,
                    tint: isLast ? DarkFantasyTheme.danger : DarkFantasyTheme.btnOrangePrimary
                )
                Text("\(Int(left.rounded(.up)))")
                    .font(DarkFantasyTheme.numeral)
                    .monospacedDigit()
                    .foregroundStyle(isLast ? DarkFantasyTheme.danger : DarkFantasyTheme.goldBright)
                    .frame(minWidth: 28, alignment: .trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time left")
        .accessibilityValue("\(Int(max(0, ends.timeIntervalSinceNow).rounded(.up))) seconds")
    }
}
