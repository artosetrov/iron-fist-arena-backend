//
//  DiceVersusSlam.swift
//  Hexbound
//
//  The duel's opening beat (latency pass 2026-12-17): VS slams onto the
//  table the moment the battle screen opens, while /pvp/match/start runs
//  underneath, so the first second reads as a ceremony instead of a wait.
//  The letters and the shade are code, nothing is baked; the dice stay live
//  under it (the overlay takes no touches).
//

import SwiftUI

struct DiceVersusSlam: View {
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false
    @State private var fading = false

    var body: some View {
        ZStack {
            // A dark pool under the letters, not a full-screen dim: the
            // portraits and the dice stay readable.
            RadialGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.6), .clear],
                center: .center,
                startRadius: 0,
                endRadius: 170
            )
            Text("VS")
                .font(DarkFantasyTheme.combatCalloutLarge)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .shadow(color: DarkFantasyTheme.goldBright.opacity(0.5), radius: 14)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 2)
                .scaleEffect(landed || reduceMotion ? 1 : 2.4)
        }
        .opacity(fading ? 0 : (landed ? 1 : 0))
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: MotionConstants.fast) : MotionConstants.springBouncy) {
                landed = true
            }
            HapticManager.heavy()
            DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.reward) {
                withAnimation(.easeIn(duration: MotionConstants.fast)) { fading = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.fast) { onDone() }
            }
        }
    }
}
