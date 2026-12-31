import SwiftUI

/// The Gold Mine's bonus round since 2026-12-24 (Art: "something really cool,
/// a deep background that moves too … maybe hold a balance, or not take
/// everything"): a runaway cart in a 3D tunnel.
///
/// Gold on the left loads the left side, gold on the right the right one; a
/// cart that leans too far tips and half the load is gone. After each depth a
/// lift asks: haul up, or go deeper for more. A secret wall holds a chest.
/// Rules: `CartRideEngine`; what they look and sound like: `CartRideStage`;
/// the tunnel: `CartRideRenderer`; what a ride is worth: the server.
struct CartRideView: View {
    let session: CartRideSession
    let terms: CartRideTerms?
    /// Settles the ride on the server; safe to call again after a failure.
    let onSettle: (CartRideReport) async throws -> CartRidePayout
    let onUnavailable: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage: CartRideStage?
    @State private var askToLeave = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let stage {
                CartCanvasView(stage: stage) {
                    dismiss()
                    onUnavailable()
                }
                .ignoresSafeArea()
                CartRideOverlay(stage: stage, maxGold: session.maxGold, tipKeepPercent: tipKeepPercent) {
                    askToLeave = true
                }
                if stage.phase == .over {
                    CartRideResultView(report: stage.report, maxGold: session.maxGold, tipKeepPercent: tipKeepPercent,
                                       pieces: stage.engine.pieces, boulders: stage.engine.boulders,
                                       bestBefore: terms?.bestGold ?? 0, pity: terms?.chestPity, onSettle: onSettle) {
                        dismiss()
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(MotionConstants.smooth, value: stage?.phase)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .interactiveDismissDisabled()
        .onAppear {
            if stage == nil {
                stage = CartRideStage(session: session, tipKeepPercent: tipKeepPercent, isStill: reduceMotion)
            }
        }
        .onChange(of: scenePhase) { _, _ in pauseIfNeeded() }
        .onChange(of: askToLeave) { _, _ in pauseIfNeeded() }
        .forgedDialog(
            tr("Jump Off the Cart?", "Спрыгнуть с вагонетки?"),
            isPresented: $askToLeave,
            medal: .flag,
            message: tr("It tips without you: \(tipKeepPercent)% of the load is yours. The gold you sent this cart for is safe.", "Без тебя она перевернётся: \(tipKeepPercent)% груза твои. Золото, за которым посылали эту вагонетку, в безопасности."),
            actions: [
                ForgedDialogAction(title: tr("Jump Off", "Спрыгнуть"), role: .destructive) { stage?.jumpOff() },
                .cancel(tr("Keep Riding", "Ехать дальше")),
            ]
        )
    }

    private var tipKeepPercent: Int { terms?.tipKeepPercent ?? 50 }

    private func pauseIfNeeded() {
        stage?.isPaused = askToLeave || scenePhase != .active
    }
}

// MARK: - Over the tunnel

private struct CartRideOverlay: View {
    let stage: CartRideStage
    let maxGold: Int
    let tipKeepPercent: Int
    let onLeave: () -> Void

    var body: some View {
        ZStack {
            edge
            ForEach(stage.words) { word in
                CartWordView(word: word)
            }
            .ignoresSafeArea()
            if stage.phase == .riding || stage.phase == .tipping {
                VStack(spacing: LayoutConstants.spaceSM) {
                    top
                    vein
                    calloutLine
                        .padding(.top, LayoutConstants.spaceLG)
                    Spacer(minLength: 0)
                    CartBalanceBeam(stage: stage)
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.vertical, LayoutConstants.spaceSM)
                .transition(.opacity)
            }
            if stage.phase == .lift {
                lift.transition(.opacity)
            }
        }
    }

    /// The screen's edge reddens as the cart goes over.
    private var edge: some View {
        Rectangle()
            .fill(RadialGradient(
                colors: [.clear, DarkFantasyTheme.danger.opacity(0.85)],
                center: .center, startRadius: 190, endRadius: 520
            ))
            .opacity(stage.danger)
            .animation(MotionConstants.snappy, value: stage.danger)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var top: some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceSM) {
            HubLogoButton(action: onLeave)
            Image(decorative: "icon-gold")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 34, height: 34)
            Text("\(stage.gold)")
                .font(DarkFantasyTheme.numeralHuge)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .monospacedDigit()
                .accessibilityLabel("\(stage.gold) gold in the cart")
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                Text(CartRideStage.names[stage.depth])
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(tr("Gold ×\(CartTuning.worth[stage.depth].formatted())", "Золото ×\(CartTuning.worth[stage.depth].formatted())"))
                    .font(DarkFantasyTheme.itemSlotTab)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4, y: 2)
        .background(alignment: .top) {
            LinearGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
                .padding(.horizontal, -LayoutConstants.space2XL)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    private var vein: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            ForgedProgressBar(fraction: stage.veinFill, height: 20)
                .animation(MotionConstants.snappy, value: stage.veinFill)
            HStack {
                Text(stage.isVein ? tr("Golden Vein: gold weighs nothing", "Золотая жила: золото ничего не весит") : tr("Golden Vein", "Золотая жила"))
                    .foregroundStyle(stage.isVein ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary)
                Spacer(minLength: LayoutConstants.spaceSM)
                Text(tr("Lift in \(stage.secondsLeft)", "Подъём через \(stage.secondsLeft)"))
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .monospacedDigit()
            }
            .font(DarkFantasyTheme.itemSlotTab)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
        }
        .allowsHitTesting(false)
    }

    private var calloutLine: some View {
        ZStack {
            if let callout = stage.callout {
                CartCalloutView(callout: callout)
                    .id(callout.id)
            }
        }
        .frame(height: 84)
        .allowsHitTesting(false)
    }

    // MARK: Lift

    private var lift: some View {
        let kept = Int((Double(stage.gold) * Double(tipKeepPercent) / 100).rounded(.down))
        let next = min(stage.depth + 1, CartTuning.depthCount - 1)
        let isFull = stage.gold >= maxGold
        return VStack(spacing: LayoutConstants.spaceMS) {
            Text(tr("Lift \(stage.depth + 1)", "Подъём \(stage.depth + 1)"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(isFull
                ? tr("\(maxGold) gold is all a ride can pay. Below there is only a chance of a gem or a secret wall.", "Больше \(maxGold) золота за заезд не платят. Ниже только шанс на камень или тайную стену.")
                : tr("Below: \(CartRideStage.names[next]). Gold ×\(CartTuning.worth[next].formatted()), but the cart tips sooner.", "Ниже: \(CartRideStage.names[next]). Золото ×\(CartTuning.worth[next].formatted()), но вагонетка опрокидывается раньше."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top) {
                figure(tr("You carry", "Везёшь"), stage.gold, DarkFantasyTheme.goldBright)
                Spacer()
                figure(tr("If she tips", "Если опрокинется"), kept, DarkFantasyTheme.textDanger)
            }
            Button { stage.goDeeper() } label: { Text(tr("Go Deeper", "Глубже")).frame(maxWidth: .infinity) }
                .buttonStyle(.primary)
            Button { stage.haulUp() } label: {
                Text(stage.gold > 0 ? tr("Haul Up \(min(stage.gold, maxGold))", "Поднять \(min(stage.gold, maxGold))") : tr("Haul Up", "Поднять")).frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
        }
        .padding(LayoutConstants.spaceLG)
        .forgedPanel()
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    private func figure(_ label: String, _ value: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Text("\(value)")
                .font(DarkFantasyTheme.numeralHuge)
                .foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pieces

/// "+5" rising off what was taken.
private struct CartWordView: View {
    let word: CartRideStage.FloatingWord
    @State private var isUp = false

    var body: some View {
        Text(word.text)
            .font(.custom("Oswald-Regular", size: word.size))
            .foregroundStyle(word.color)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 2)
            .fixedSize()
            .position(word.at)
            .offset(y: isUp ? -56 : 0)
            .opacity(isUp ? 0 : 1)
            .onAppear {
                withAnimation(.easeIn(duration: 0.95)) { isUp = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// One line over the tunnel; the next one replaces it.
private struct CartCalloutView: View {
    let callout: CartRideStage.Callout
    @State private var isShown = false

    var body: some View {
        Text(callout.text)
            .font(DarkFantasyTheme.gateTitle)
            .foregroundStyle(callout.color)
            .multilineTextAlignment(.center)
            // "Bends Throw the Load Outwards" is wider than the line
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 8)
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown ? 0 : 10)
            .task {
                withAnimation(MotionConstants.springBouncy) { isShown = true }
                try? await Task.sleep(for: .seconds(1.7))
                guard !Task.isCancelled else { return }
                withAnimation(MotionConstants.smooth) { isShown = false }
            }
    }
}

/// The scale under the cart: a forged beam that leans with it, a coin rolling
/// to the heavy side, the weight of each side at its ends.
private struct CartBalanceBeam: View {
    let stage: CartRideStage

    var body: some View {
        TimelineView(.animation) { _ in
            let tilt = CGFloat(max(-1, min(1, stage.engine.tilt)))
            HStack(spacing: LayoutConstants.spaceSM) {
                weight(stage.weightLeft)
                GeometryReader { geo in
                    let run = geo.size.width / 2 - 26
                    ZStack {
                        ForgedProgressBar(fraction: 0, height: 26)
                        zones
                            .padding(.horizontal, 12)
                            .frame(height: 9)
                        Image(decorative: "rush2-fx-coin")
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 34, height: 34)
                            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 2)
                            .rotationEffect(.degrees(Double(tilt) * 260))
                            .offset(x: tilt * run)
                    }
                    .frame(maxHeight: .infinity)
                }
                .rotationEffect(.degrees(Double(tilt) * 7))
                weight(stage.weightRight)
            }
        }
        .frame(height: 54)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Left \(stage.weightLeft), right \(stage.weightRight)")
    }

    private var zones: some View {
        HStack(spacing: 0) {
            DarkFantasyTheme.danger.frame(width: 38)
            Spacer(minLength: 0)
            DarkFantasyTheme.gold.opacity(0.7).frame(width: 46)
            Spacer(minLength: 0)
            DarkFantasyTheme.danger.frame(width: 38)
        }
    }

    private func weight(_ value: Int) -> some View {
        Text("\(value)")
            .font(DarkFantasyTheme.numeral)
            .foregroundStyle(DarkFantasyTheme.textPrimary)
            .monospacedDigit()
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
            .frame(width: 34)
    }
}
