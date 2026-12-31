//
//  RoundGoblin.swift
//  Hexbound
//
//  The goblin who takes a broken guard die (2026-12-25, Art: "not cut off,
//  funnier: let him dangle, and when you tap him he jerks and snorts"). He hangs
//  whole from the die's top edge and the two sway together; his legs swing on
//  their own. Three painted layers on one canvas, everything else is this clock:
//  `round-goblin` (calm), `round-goblin-snort` (the same body, another face) and
//  `round-goblin-legs`.
//

import SwiftUI

/// A die with the goblin on it. `die` is drawn `size` wide and sways with him.
struct RoundGoblinDie<Die: View>: View {
    let size: CGFloat
    /// The rival's: he looks the other way.
    let mirrored: Bool
    /// The die is in the air: he kicks.
    let kicking: Bool
    /// He comes down from above and grabs the die (on the table).
    let leaps: Bool
    let die: Die

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pokes = 0
    @State private var pokedAt = Date.distantPast
    @State private var isSnorting = false
    @State private var drop: CGFloat

    init(size: CGFloat, mirrored: Bool = false, kicking: Bool = false, leaps: Bool = false,
         @ViewBuilder die: () -> Die) {
        self.size = size
        self.mirrored = mirrored
        self.kicking = kicking
        self.leaps = leaps
        self.die = die()
        _drop = State(initialValue: leaps && !UIAccessibility.isReduceMotionEnabled ? -Self.leapHeight : 0)
    }

    private static var leapHeight: CGFloat { 620 }
    private static var snortTime: Double { 0.68 }
    /// The layers' canvas at a die of 84 pt, and where it hangs from the die's top edge.
    private static var canvas: CGSize { CGSize(width: 107.1, height: 163.2) }
    private static var hip: UnitPoint { UnitPoint(x: 275.0 / 558.0, y: 597.0 / 850.0) }

    /// On a small die he stays big enough to be a goblin.
    private var scale: CGFloat { max(0.72, size / 84) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let pose = pose(at: timeline.date)
            ZStack {
                die
                goblin(legs: pose.legs)
                    .offset(x: (mirrored ? -0.75 : 0.75) * scale, y: -size / 2 + 73 * scale)
                    .offset(y: drop)
            }
            .frame(width: size, height: size)
            .rotationEffect(.degrees(pose.sway), anchor: .top)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .top) {
            Button(action: poke) {
                Color.clear
                    .frame(width: 112 * scale, height: 162 * scale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(y: -8 * scale)
            .accessibilityLabel(Text(mirrored ? "A goblin hangs on their broken guard die. Poke him"
                                     : tr("A goblin hangs on your broken guard die. Poke him", "На твоей сломанной кости защиты висит гоблин. Ткни его")))
        }
        .onAppear {
            guard drop != 0 else { return }
            withAnimation(.timingCurve(0.5, 0, 0.8, 0.6, duration: 0.32)) { drop = 9 }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.45).delay(0.32)) { drop = 0 }
        }
        .task(id: pokes) {
            guard pokes > 0 else { return }
            try? await Task.sleep(for: .seconds(Self.snortTime))
            if !Task.isCancelled { isSnorting = false }
        }
    }

    private func poke() {
        pokes += 1
        pokedAt = Date()
        isSnorting = true
        SFXManager.shared.play(.goblinSnort)
    }

    /// The left hand of the pendulum is the clock; a poke shakes it, dying out.
    private func pose(at date: Date) -> (sway: Double, legs: Double) {
        guard !reduceMotion else { return (0, 0) }
        let t = date.timeIntervalSinceReferenceDate
        if kicking { return (0, 26 * sin(t * 2 * .pi / 0.22)) }
        let since = date.timeIntervalSince(pokedAt)
        if since >= 0, since < Self.snortTime {
            let dying = 1 - since / Self.snortTime
            let side: Double = pokes % 2 == 0 ? 1 : -1
            return (side * 15 * dying * sin(since * 2 * .pi / 0.19), 26 * sin(since * 2 * .pi / 0.22))
        }
        let turn = t * 2 * .pi / 2.1
        return (3.5 * sin(turn), 13 * sin(turn - 0.9))
    }

    private func goblin(legs: Double) -> some View {
        ZStack {
            layer("round-goblin-legs")
                .rotationEffect(.degrees(legs), anchor: Self.hip)
            layer(isSnorting ? "round-goblin-snort" : "round-goblin")
        }
        .frame(width: Self.canvas.width * scale, height: Self.canvas.height * scale)
        .scaleEffect(x: mirrored ? -1 : 1)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func layer(_ asset: String) -> some View {
        Image(decorative: asset)
            .resizable()
            .interpolation(.high)
    }
}
