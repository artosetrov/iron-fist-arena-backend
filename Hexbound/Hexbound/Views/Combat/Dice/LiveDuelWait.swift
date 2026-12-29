//
//  LiveDuelWait.swift
//  Hexbound
//
//  Live duels (docs/06_game_systems/LIVE_DUELS.md): what stands on the shut
//  curtain while somebody is awaited. The curtain is the duel's own
//  (`DuelCurtainIntro` holds it, `DiceBattleViewModel.curtainHolds`): the
//  player's card is already out, the rival's seat is his card in the shade,
//  and under them the wait says whom it is for, burns down on a fuse and has
//  one way out. When he sits down this layer goes and his card flies in.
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

// MARK: - On the curtain

struct LiveDuelWaitOverlay: View {
    let vm: DiceBattleViewModel
    /// No curtain hangs behind it (the 2D lanes): it brings its own dark.
    var onBareScreen = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rival: FighterProfile? { vm.defenderProfile }

    private var title: String {
        if vm.callAnswered { return "\(vm.enemyName) Takes It Up" }
        return vm.liveWait == .answer ? "Calling \(vm.enemyName)" : "Waiting for \(vm.enemyName)"
    }

    private var line: String {
        if vm.callAnswered { return "Sitting down at the table." }
        if vm.liveWait == .answer {
            return "Your call rings on their screen. If they take it up, you both fight live."
        }
        return "They are in the city. If they don't sit down, their shadow fights for them."
    }

    var body: some View {
        ZStack {
            // Swallows what is meant for the table behind the curtain.
            DarkFantasyTheme.bgAbyss.opacity(onBareScreen ? 0.92 : 0.001)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)

            if !onBareScreen {
                GeometryReader { geo in emptySeat(geo.size) }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            panel
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.spaceMD)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityAddTraits(.isModal)
    }

    /// The rival's card where it will land on the curtain, in the shade until he comes.
    /// Same place, size and tilt as `DuelCurtainIntro` gives the card that flies in.
    private func emptySeat(_ size: CGSize) -> some View {
        let width = min(size.width * 0.44, 190)
        return DuelFighterCard(
            side: .enemy,
            profile: rival,
            currentHp: 1,
            maxHp: 1,
            tileSizeOverride: width,
            nameInside: true,
            nameAside: true,
            arched: true,
            tileAspect: DiceBattleView.portraitAspect,
            showsHPBar: false
        )
        .frame(width: width)
        .saturation(0.1)
        .brightness(-0.3)
        .opacity(0.6)
        .breathing(isActive: !reduceMotion)
        .rotationEffect(.degrees(6))
        .position(x: size.width * 0.66, y: size.height * 0.36)
        .accessibilityHidden(true)
    }

    private var panel: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            HStack(spacing: LayoutConstants.spaceMS) {
                AvatarImageView(
                    skinKey: rival?.avatar,
                    characterClass: rival?.characterClass ?? .warrior,
                    size: 36,
                    deterministicSeed: rival?.id
                )
                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS))
                .frame(width: 44, height: 44)
                .background(ForgedIconPlate(kind: .iron))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(title)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(line)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if let ends = vm.liveWaitEnds {
                LiveFuse(ends: ends, span: vm.liveWaitSpan)
            }

            if !vm.callAnswered {
                if vm.liveWait == .answer {
                    Button("Stop Waiting") { vm.stopCalling() }
                        .buttonStyle(.secondary)
                        .accessibilityHint("The challenge stays in their mail for 24 hours")
                } else {
                    Button("Fight the Shadow Now") { vm.fightTheShadow() }
                        .buttonStyle(.secondary)
                        .accessibilityHint("Stops waiting. Their shadow takes the seat.")
                }
            }
        }
        .padding(LayoutConstants.spaceMD)
        .frame(maxWidth: .infinity)
        .forgedPanel()
        .accessibilityElement(children: .contain)
    }
}
