import SwiftUI

// MARK: - The card of a small place

// 2026-12-27, Art: "the hero on the chain, and do it so for all of them"; canvas
// "Hexbound: карточка Watchtower". A place has its own window, the thing stands on
// the left and what is going on there is seen on the right. While its task is
// closed by level, a chain lies across the sill and the hero walks it to that level.

/// The place itself behind the thing, painted without it (`spot-window-<art>`,
/// `scripts/world_spot_windows.py`).
struct WorldPlaceWindow: View {
    let spot: WorldSpot
    /// The place's task is not open to this hero yet: a colder light.
    var isClosed = false
    /// Words stand over its left side.
    var isUnderWords = false
    /// The card is up: only then anything in the window moves.
    let isUp: Bool

    /// The painting is a little wider than the window; its right edge stays.
    private static let width: CGFloat = 380.0 / 354.0
    private static let aspect: CGFloat = 1530.0 / 2720.0
    /// How much of what does not fit is cut from the top.
    private static let topShare: CGFloat = 0.25

    var body: some View {
        if UIImage(named: spot.windowAsset) != nil {
            GeometryReader { proxy in
                let width = proxy.size.width * Self.width
                let height = width * Self.aspect
                Image(decorative: spot.windowAsset)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: width, height: height)
                    .overlay {
                        if spot.art == "tower" { WorldCaveEyes(isUp: isUp) }
                    }
                    .offset(x: proxy.size.width - width, y: min(0, (proxy.size.height - height) * Self.topShare))
            }
            .background(DarkFantasyTheme.worldSocket)
            .overlay { DarkFantasyTheme.worldDock.opacity(isClosed ? DarkFantasyTheme.opacityMedium : 0) }
            .overlay {
                if isUnderWords {
                    LinearGradient(colors: [DarkFantasyTheme.worldDock.opacity(DarkFantasyTheme.opacityOpaque), DarkFantasyTheme.worldDock.opacity(0)],
                                   startPoint: .leading, endPoint: UnitPoint(x: 0.62, y: 0.5))
                }
            }
            .clipped()
        } else {
            WorldLandWindow(point: spot.point)
        }
    }
}

/// Whoever sleeps in the cave the watchman looks at opens his eyes now and then:
/// the tower's task is to ring when he does.
private struct WorldCaveEyes: View {
    let isUp: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Seconds from one look to the next, and how long the eyes stay open.
    private static let turn: Double = 6
    private static let look: Double = 2

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(minimumInterval: 1 / 15, paused: reduceMotion || !isUp)) { timeline in
                let open = reduceMotion ? 1 : Self.openness(at: timeline.date.timeIntervalSinceReferenceDate)
                Image(decorative: "spot-tower-eyes")
                    .resizable()
                    .scaledToFit()
                    .frame(width: proxy.size.width * 0.145)
                    .brightness(0.15)
                    .shadow(color: DarkFantasyTheme.worldTint("shadow_realm"), radius: 5)
                    .scaleEffect(y: max(0.04, open))
                    .opacity(open > 0.02 ? 1 : 0)
                    .position(x: proxy.size.width * 0.796, y: proxy.size.height * 0.553)
            }
        }
    }

    /// 0 shut, 1 open; one blink in the middle of the look.
    private static func openness(at time: Double) -> CGFloat {
        let age = time.truncatingRemainder(dividingBy: turn) - (turn - look)
        guard age > 0 else { return 0 }
        let lids = min(1, age / 0.25, (look - age) / 0.25)
        let blink = min(1, abs(age - look * 0.45) / 0.12)
        return CGFloat(max(0, min(lids, blink)))
    }
}

// MARK: - The chain

/// Across the sill of a place closed by level: red-hot as far as the hero has
/// come, his face on the last hot link, the level he needs on the iron at its end.
/// He walks there every time the card comes up.
struct WorldLevelChain: View {
    let hero: Character
    let opensAt: Int

    static let height: CGFloat = 26
    /// How far it hangs under the middle of the sill.
    static let hang: CGFloat = 34
    private static let seal: CGFloat = 68
    private static let token: CGFloat = 44
    /// A tile of the painted chain, width ÷ height.
    private static let link: CGFloat = 127.0 / 84.0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasWalked = false

    private var share: CGFloat { min(1, CGFloat(hero.level) / CGFloat(max(1, opensAt))) }

    var body: some View {
        GeometryReader { proxy in
            let start = Self.token / 2
            // The last step before the seal still leaves both to be read.
            let end = proxy.size.width - Self.seal - Self.token / 2 - LayoutConstants.spaceXS
            let stand = hasWalked ? start + (end - start) * share : start
            let middle = proxy.size.height / 2

            chain("world-chain")
                .frame(height: Self.height)
                .position(x: proxy.size.width / 2, y: middle)
            chain("world-chain-hot")
                .frame(height: Self.height)
                .mask(alignment: .leading) { Rectangle().frame(width: stand) }
                .position(x: proxy.size.width / 2, y: middle)

            face
                .position(x: stand, y: middle)
            iron
                .position(x: proxy.size.width - Self.seal / 2, y: middle)
        }
        .frame(height: Self.hang * 2)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityDense), radius: 2, y: 3)
        .onAppear {
            guard !reduceMotion else { return hasWalked = true }
            withAnimation(.easeInOut(duration: MotionConstants.epic).delay(MotionConstants.fast)) { hasWalked = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Locked. Your level is \(hero.level), this place opens at \(opensAt)")
    }

    private func chain(_ name: String) -> some View {
        Canvas { context, size in
            ForgedThreePart.tile(name, aspect: Self.link, in: CGRect(origin: .zero, size: size), context: &context)
        }
    }

    private var face: some View {
        ForgedIconPlate(kind: .round)
            .frame(width: Self.token, height: Self.token)
            .overlay {
                AvatarImageView(skinKey: hero.avatar, characterClass: hero.characterClass,
                                size: Self.token - LayoutConstants.spaceSM, deterministicSeed: hero.id)
                    .clipShape(Circle())
            }
            .shadow(color: DarkFantasyTheme.worldLantern, radius: 7)
            .overlay(alignment: .bottom) {
                ForgedTag(text: "\(hero.level)", ink: DarkFantasyTheme.worldInk, height: 22)
                    .offset(y: 13)
            }
    }

    private var iron: some View {
        ForgedIconPlate(kind: .round)
            .frame(width: Self.seal, height: Self.seal)
            .overlay {
                Text("\(opensAt)")
                    .font(DarkFantasyTheme.worldSealLevel)
                    .foregroundStyle(DarkFantasyTheme.worldLine)
                    .shadow(color: DarkFantasyTheme.forgeLavaLight, radius: 7)
            }
    }
}

// MARK: - The task

/// What is to be done here and what for: the task's name, its rule in a line, the
/// pay. Grey while the place is closed, gone once it has paid today.
struct WorldDeedPlate: View {
    let deed: WorldDeed
    let offer: WorldDeedOffer?
    /// The notch it would be played on: the pay is that one's.
    var notch: Int?

    static let height: CGFloat = 64
    private static let coin: CGFloat = 30
    private static let nameCap = DarkFantasyTheme.worldPlateSize * DarkFantasyTheme.displayCapHeight
    private static let ruleCap = DarkFantasyTheme.worldPinLineSize * DarkFantasyTheme.numeralCapHeight

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                Text(deed.task.name)
                    .font(DarkFantasyTheme.worldPlate)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .minimumScaleFactor(0.7)
                    .inkLine(Self.nameCap)
                Text(deed.task.rule)
                    .font(DarkFantasyTheme.worldPinLine)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                    .minimumScaleFactor(0.7)
                    .inkLine(Self.ruleCap)
            }
            Spacer(minLength: 0)
            if let offer, !offer.paidToday {
                HStack(spacing: LayoutConstants.spaceSM) {
                    if offer.gold(at: notch) > 0 { prize("icon-gold", offer.gold(at: notch)) }
                    if offer.xp > 0 { prize("icon-xp", offer.xp) }
                }
                .fixedSize()
                .saturation(offer.unlocked ? 1 : 0.35)
                .opacity(offer.unlocked ? 1 : DarkFantasyTheme.opacityOpaque)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .frame(height: Self.height)
        .background { ForgedPlate(family: .smoke) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func prize(_ icon: String, _ amount: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: icon)
                .resizable()
                .scaledToFit()
                .frame(width: Self.coin, height: Self.coin)
            Text("\(amount)")
                .font(DarkFantasyTheme.worldLevel)
                .foregroundStyle(DarkFantasyTheme.worldInk)
        }
    }

    private var spoken: String {
        let task = "\(deed.task.name). \(deed.task.rule)"
        guard let offer, !offer.paidToday else { return task }
        return tr("\(task) Pays up to \(offer.gold(at: notch)) gold and \(offer.xp) XP once a day", "\(task) Платит до \(offer.gold(at: notch)) золота и \(offer.xp) опыта раз в день")
    }
}

/// The ten notches of a place's task (Art, 2026-12-27: "the mini-games must get
/// harder, say ten levels"): the open ones are iron, the one it will be played on
/// is lit, the rest are empty sockets. A tap picks any that is open.
struct WorldNotchRow: View {
    let open: Int
    let shown: Int
    let onPick: (Int) -> Void

    static let count = 10
    static let height = LayoutConstants.touchMin
    private static let side: CGFloat = 30

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...Self.count, id: \.self) { notch in
                let isOpen = notch <= open
                Button { onPick(notch) } label: {
                    socket(notch, isOpen: isOpen, isShown: notch == shown)
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!isOpen)
                .accessibilityLabel("Notch \(notch) of \(Self.count)")
                .accessibilityValue(isOpen ? "Open" : "Closed")
                .accessibilityAddTraits(notch == shown ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private func socket(_ notch: Int, isOpen: Bool, isShown: Bool) -> some View {
        ZStack {
            if isOpen {
                ForgedIconPlate(kind: .round)
            } else {
                Circle().fill(DarkFantasyTheme.worldSocket)
                    .overlay(Circle().strokeBorder(DarkFantasyTheme.worldSocketRim, lineWidth: 1))
            }
            Text("\(notch)")
                .font(DarkFantasyTheme.worldPinLine)
                .foregroundStyle(isShown ? DarkFantasyTheme.goldBright : isOpen ? DarkFantasyTheme.worldInk : DarkFantasyTheme.worldInkClosed)
                .opacity(isOpen ? 1 : DarkFantasyTheme.opacityMedium)
        }
        .frame(width: Self.side, height: Self.side)
        .overlay { if isShown { Circle().strokeBorder(DarkFantasyTheme.gold, lineWidth: 2) } }
        .shadow(color: isShown ? DarkFantasyTheme.gold.opacity(DarkFantasyTheme.opacityDense) : .clear, radius: 6)
    }
}

/// The last line of the card: what stands in the way or what it takes, and one
/// button with one word on it.
struct WorldPlaceAction<Act: View>: View {
    let title: String
    let line: String?
    var icon: String?
    @ViewBuilder let button: Act

    static var buttonWidth: CGFloat { 144 }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    if let icon {
                        Image(decorative: icon)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                    }
                    Text(title)
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(DarkFantasyTheme.worldLine)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                if let line {
                    Text(line)
                        .font(DarkFantasyTheme.worldPinLine)
                        .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            button
                .frame(width: Self.buttonWidth)
        }
    }
}
