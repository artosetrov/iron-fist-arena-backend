//
//  RoundChoiceArt.swift
//  Hexbound
//
//  The painted pieces of the round's choice window (`DiceChoiceModal`,
//  2026-12-25, canvas "Твоё слева, его справа"): the fighter in two halves, the
//  brush strokes on the struck and the guarded zone, the chalk round what can be
//  tapped, the swords and the shield behind the dice, the last three seconds.
//  Art: Assets.xcassets/RoundChoice, prompts in docs/08_prompts/ROUND_CHOICE_PROMPTS.md.
//

import SwiftUI

// MARK: - The body's three zones

/// Where each zone lies on the standing figure, as shares of its height. All
/// twenty fighters share these lines.
enum RoundZone {
    /// The strip a stroke, a chalk ring and a finger get.
    static func band(_ z: DiceZone) -> (top: CGFloat, height: CGFloat) {
        switch z {
        case .head: return (0, 0.232)
        case .chest: return (0.242, 0.384)
        case .legs: return (0.637, 0.363)
        }
    }

    /// Where the arrow, the shield and the wound sit.
    static func mid(_ z: DiceZone) -> CGFloat {
        switch z {
        case .head: return 0.126
        case .chest: return 0.432
        case .legs: return 0.81
        }
    }
}

// MARK: - The fighter

/// One side of the figure: your race and class on the left, theirs on the right.
struct RoundFighterLook: Equatable {
    let asset: String
    /// A monster has no half of its own yet: a dark figure stands in for it.
    let isShade: Bool

    init(profile: FighterProfile?, isMonster: Bool) {
        let kind = profile?.characterClass ?? .warrior
        let origin = profile?.origin ?? Self.origin(inSkin: profile?.avatar) ?? .human
        asset = "round-fighter-\((isMonster ? .human : origin).rawValue)-\(kind.rawValue)"
        isShade = isMonster
    }

    /// Training bots come without a race; their skin's key starts with it ("orc_m_…").
    private static func origin(inSkin key: String?) -> CharacterOrigin? {
        guard let key else { return nil }
        return CharacterOrigin.allCases.first { key.contains($0.rawValue) }
    }
}

/// Half a fighter, washed red where it is hit and blue where it is covered.
struct RoundFighterHalf: View {
    let look: RoundFighterLook
    /// Your half: the art is the right one, so it is mirrored.
    let left: Bool
    let height: CGFloat
    /// The one who takes the blow stands in the light.
    let lit: Bool
    let struck: Set<DiceZone>
    let guarded: DiceZone?

    static let aspect: CGFloat = 56.0 / 190.0
    private var size: CGSize { CGSize(width: height * Self.aspect, height: height) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            figure
            if lit {
                washes { tint($0) }.blendMode(.color)
                washes { light($0) }.blendMode(.overlay)
            }
        }
        .frame(width: size.width, height: size.height)
        .compositingGroup()
        .saturation(lit ? 1 : 0.8)
        .brightness(lit ? 0 : -0.17)
        .scaleEffect(x: left ? -1 : 1)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var figure: some View {
        let art = Image(decorative: look.asset).resizable().interpolation(.high)
        if look.isShade {
            art.saturation(0).brightness(0.22).colorMultiply(DarkFantasyTheme.diceSheetFaceDim)
        } else {
            art
        }
    }

    private func washes(_ fill: @escaping (DiceZone) -> Color) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(DiceZone.allCases, id: \.self) { z in
                let band = RoundZone.band(z)
                fill(z)
                    .frame(width: size.width, height: size.height * band.height)
                    .offset(y: size.height * band.top)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .mask(Image(decorative: look.asset).resizable())
    }

    private func tint(_ z: DiceZone) -> Color {
        if struck.contains(z) { return DarkFantasyTheme.diceSheetHitTint.opacity(0.7) }
        if z == guarded { return DarkFantasyTheme.diceSheetGuardTint.opacity(0.65) }
        return .clear
    }

    private func light(_ z: DiceZone) -> Color {
        if struck.contains(z) { return DarkFantasyTheme.diceSplatHot.opacity(0.25) }
        if z == guarded { return DarkFantasyTheme.diceSheetGuardGlow.opacity(0.18) }
        return .clear
    }
}

// MARK: - Paint and chalk

/// A brush stroke that runs in from its owner's side. Red strikes, blue guards.
/// Where both sides chose one zone each keeps half of it: that is a block.
struct RoundStroke: View {
    let strikes: Bool
    /// Runs in from the left (yours) or from the right (theirs).
    let fromLeft: Bool
    let half: Bool
    /// The whole stroke; a half shows its owner's side of it.
    let size: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    init(strikes: Bool, fromLeft: Bool, half: Bool, size: CGSize) {
        self.strikes = strikes
        self.fromLeft = fromLeft
        self.half = half
        self.size = size
    }

    var body: some View {
        let edge: Alignment = fromLeft ? .leading : .trailing
        Image(decorative: strikes ? "round-stroke-strike" : "round-stroke-guard")
            .resizable()
            .interpolation(.high)
            .scaleEffect(x: fromLeft ? 1 : -1)
            .frame(width: size.width, height: size.height)
            // The painting is cut straight on its owner's side: that edge dissolves.
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14)],
                               startPoint: fromLeft ? .leading : .trailing, endPoint: fromLeft ? .trailing : .leading)
            }
            .mask(alignment: edge) {
                Rectangle().frame(width: drawn ? size.width * (half ? 0.5 : 1) : 0)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.fast), value: half)
            .onAppear {
                withAnimation(reduceMotion ? nil : .easeOut(duration: MotionConstants.fast)) { drawn = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The chalk ring round a part of the body that can be tapped.
struct RoundChalk: View {
    /// Refused for want of Focus: the ring burns.
    var burning = false

    var body: some View {
        Image(decorative: "round-chalk")
            .resizable()
            .interpolation(.high)
            .colorMultiply(burning ? DarkFantasyTheme.danger : DarkFantasyTheme.diceLetterBone)
            .shadow(color: DarkFantasyTheme.danger.opacity(burning ? 0.8 : 0), radius: 6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - The sign behind a die

/// What a die does, without a word: it lies on crossed swords or on a shield; a
/// broken guard's shield is split.
struct RoundSign: View {
    enum Kind { case strike, guardUp, guardBroken }
    let kind: Kind
    /// The room it takes at a die of 84 pt is 140 pt; this is its height.
    let height: CGFloat
    /// Stunned: the swords mean nothing this round.
    var dead = false

    private var asset: String {
        switch kind {
        case .strike: return "round-swords"
        case .guardUp: return "round-shield"
        case .guardBroken: return "round-shield-broken"
        }
    }

    var body: some View {
        Image(decorative: asset)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: height)
            .saturation(dead ? 0 : 1)
            .brightness(dead ? -0.2 : 0)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 5, y: 5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - The last three seconds

/// A digit on a splash of blood over the middle of the window, the edges going red.
struct RoundCountdown: View {
    let seconds: Int

    var body: some View {
        ZStack {
            // Past the window's own edges, so it reads as the screen going red.
            Rectangle()
                .fill(RadialGradient(colors: [.clear, DarkFantasyTheme.danger.opacity(0.42)],
                                     center: .center, startRadius: 150, endRadius: 420))
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .padding(.horizontal, -40)
                .padding(.bottom, -160)
            RoundCountdownDigit(seconds: seconds)
                .id(seconds)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One digit slams in and holds until the next (the slam overlay pattern).
private struct RoundCountdownDigit: View {
    let seconds: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    init(seconds: Int) { self.seconds = seconds }

    var body: some View {
        ZStack {
            Image(decorative: "round-count-blot")
                .resizable()
                .scaledToFit()
                .frame(width: 180, height: 180)
                .rotationEffect(.degrees(Double(seconds) * 47))
            Text("\(seconds)")
                .font(DarkFantasyTheme.roundCountdown)
                .foregroundStyle(DarkFantasyTheme.diceLetterBone)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, x: 2, y: 2)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 6, y: 5)
        }
        .scaleEffect(landed || reduceMotion ? 1 : 1.7)
        .opacity(landed ? 1 : 0)
        .onAppear {
            withAnimation(.easeIn(duration: MotionConstants.instant)) { landed = true }
        }
    }
}
