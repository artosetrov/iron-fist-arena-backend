import SwiftUI

// MARK: - Forged HP bars (painted frames, 2026-12-18)
//
// Art's custom bars: painted iron frames (hero / foe / boss / compact), a painted
// blood strip and painted effect strips on the rails (`Assets.xcassets/HPBars`).
// Code adds everything that moves or changes: the damage trail, the heal, what
// damage over time will take, the glow, the shake and the number. Prompts, jobs
// and process: docs/08_prompts/HP_BARS_PROMPTS.md; geometry below comes from
// `scripts/hp_bar_assets.py` — regenerate both together.

/// The painted bars and where things sit on them, in points at the art's natural size.
enum ForgedHPBarStyle: Equatable {
    case hero, foe, boss, compact

    struct Art {
        let frame: String
        let size: CGSize
        /// End caps — never stretched; the rails between them are.
        let capLeading: CGFloat
        let capTrailing: CGFloat
        /// The window the blood shows through, inset from each edge.
        let window: EdgeInsets
        /// Top and bottom edge of the rails, from the top. Effect strips sit on them.
        let railTop: CGFloat
        let railBottom: CGFloat
    }

    var art: Art {
        switch self {
        case .hero:
            Art(frame: "hp-frame-hero", size: CGSize(width: 263.33, height: 45),
                capLeading: 50.46, capTrailing: 22.19,
                window: EdgeInsets(top: 13.95, leading: 35.35, bottom: 14.39, trailing: 13.81),
                railTop: 7.37, railBottom: 37.37)
        case .foe:
            Art(frame: "hp-frame-foe", size: CGSize(width: 273.67, height: 53.33),
                capLeading: 61.52, capTrailing: 25.66,
                window: EdgeInsets(top: 18.8, leading: 41.42, bottom: 19.16, trailing: 16.84),
                railTop: 11.57, railBottom: 41.57)
        case .boss:
            Art(frame: "hp-frame-boss", size: CGSize(width: 272, height: 59.67),
                capLeading: 50.54, capTrailing: 39.42,
                window: EdgeInsets(top: 24.59, leading: 46.4, bottom: 15.61, trailing: 33.43),
                railTop: 16.89, railBottom: 50.89)
        case .compact:
            Art(frame: "hp-frame-compact", size: CGSize(width: 58.33, height: 16.33),
                capLeading: 11.76, capTrailing: 11.76,
                window: EdgeInsets(top: 3.74, leading: 7.29, bottom: 3.78, trailing: 7.29),
                railTop: 0.23, railBottom: 16.23)
        }
    }

    /// The rails plus 2 pt each side: what the bar takes in a layout when its
    /// end caps may hang over the neighbours (`ForgedHPBar.hugsRails`).
    var railBox: CGFloat { art.railBottom - art.railTop + 4 }

    /// Below this share of HP the blood darkens, cracks and the frame pulses.
    static let lowFraction = 0.25
}

/// What a fight has done to one side, as its bar shows it.
struct HPBarEffects: Equatable, Sendable {
    /// Damage over time — bleed / poison / burn, each with what it takes per round.
    var dots: [DiceDot]
    var frozen: Bool
    var stunned: Bool
    /// HP a shield will soak: steel plates past the blood.
    var shield: Int
    /// Boss: the HP share where it enrages (the iron fang on the rails).
    var enrageAt: Double?
    /// Boss: past the fang — the skull roars and the frame pulses.
    var enraged: Bool

    static let none = HPBarEffects()

    init(dots: [DiceDot] = [], frozen: Bool = false, stunned: Bool = false, shield: Int = 0,
         enrageAt: Double? = nil, enraged: Bool = false) {
        self.dots = dots
        self.frozen = frozen
        self.stunned = stunned
        self.shield = shield
        self.enrageAt = enrageAt
        self.enraged = enraged
    }

    /// One side of the dice duel, as the server last sent it.
    init(dice side: DiceSideView?, enrageAt: Double? = nil, enraged: Bool = false) {
        self.init(dots: side?.dots.filter { $0.rounds > 0 } ?? [],
                  frozen: side?.frozen ?? false,
                  stunned: side?.stunned ?? false,
                  enrageAt: enrageAt, enraged: enraged)
    }

    func has(_ kind: String) -> Bool { dots.contains { $0.kind == kind } }

    /// What one kind takes at the next tick.
    func pending(_ kind: String) -> Int {
        dots.filter { $0.kind == kind }.reduce(0) { $0 + $1.dmg }
    }

    /// Rounds the longest of one kind still runs.
    func rounds(_ kind: String) -> Int {
        dots.filter { $0.kind == kind }.map(\.rounds).max() ?? 0
    }

    /// For VoiceOver.
    var spoken: String {
        var parts: [String] = []
        if has("poison") { parts.append("poisoned") }
        if has("bleed") { parts.append("bleeding") }
        if has("burn") { parts.append("burning") }
        if frozen { parts.append("frozen") }
        if stunned { parts.append("stunned") }
        if shield > 0 { parts.append(tr("shield \(shield)", "щит \(shield)")) }
        if enraged { parts.append("enraged") }
        return parts.joined(separator: ", ")
    }
}

/// A forged HP bar: the painted frame stretched only between its end caps, the
/// painted blood cropped (never stretched) to the HP left, and the fight's
/// effects on top. A hit leaves a bone trail that drains; a heal shows its chunk
/// before the blood grows into it.
struct ForgedHPBar: View {
    let current: Int
    let maximum: Int
    var style: ForgedHPBarStyle = .hero
    var effects: HPBarEffects = .none
    var showsNumber = true
    /// Replaces "current / max".
    var text: String? = nil
    /// Grows from the trailing edge (the foe across a duel strip). The art is
    /// flipped, the number is not.
    var mirrored = false
    /// Takes only the rails' height in a layout; the end caps hang over the neighbours.
    var hugsRails = false
    /// Drawn smaller than the art (Descent's strip). The number stays 16 pt.
    var scale: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The blood on screen; nil until the bar first appears.
    @State private var shown: Double?
    /// End of the bone trail a hit leaves; never below the blood.
    @State private var trail: Double = 0
    /// End of the chunk a heal is about to fill.
    @State private var healTo: Double?
    @State private var hits = 0
    @State private var generation = 0
    /// The max HP the bar last showed: a new max (a fight loading in) snaps, it doesn't animate.
    @State private var seenMax = 0

    private var art: ForgedHPBarStyle.Art { style.art }

    private var fraction: Double {
        guard maximum > 0 else { return 0 }
        return max(0, min(1, Double(current) / Double(maximum)))
    }

    private var blood: Double { shown ?? fraction }
    private var isDead: Bool { maximum > 0 && current <= 0 }
    private var isLow: Bool { fraction > 0 && fraction < ForgedHPBarStyle.lowFraction }
    private var glows: Bool { !isDead && (isLow || (style == .boss && effects.enraged)) }
    private var topTrim: CGFloat { hugsRails ? art.railTop - 2 : 0 }
    private var layoutHeight: CGFloat { (hugsRails ? style.railBox : art.size.height) * scale }

    var body: some View {
        #if DEBUG
        let _ = BodyCount.add("hp")
        #endif
        GeometryReader { geo in
            let width = max(geo.size.width / scale, art.capLeading + art.capTrailing + 8)
            ZStack(alignment: .topLeading) {
                plate(width: width)
                    .scaleEffect(x: mirrored ? -1 : 1, y: 1)
                    .scaleEffect(scale, anchor: .topLeading)
                    .offset(y: -topTrim * scale)
                if showsNumber {
                    number(outerWidth: geo.size.width)
                }
            }
        }
        .frame(height: layoutHeight)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: hits) { content, dx in
            content.offset(x: dx)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-4, duration: 0.05)
                LinearKeyframe(3, duration: 0.06)
                LinearKeyframe(-1.5, duration: 0.06)
                LinearKeyframe(0, duration: 0.06)
            }
        }
        .onAppear {
            if shown == nil {
                shown = fraction
                trail = fraction
                seenMax = maximum
            }
        }
        .onChange(of: fraction) { _, new in react(to: new) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Health \(current) of \(maximum)")
        .accessibilityValue(effects.spoken)
    }

    // MARK: Hits and heals

    private func react(to new: Double) {
        generation += 1
        let gen = generation
        let now = blood
        guard !reduceMotion, maximum == seenMax else {
            seenMax = maximum
            shown = new
            trail = new
            healTo = nil
            return
        }
        if new < now {
            // The blood drops at once; a bone trail holds what the hit took, then drains.
            trail = max(trail, now)
            healTo = nil
            shown = new
            hits += 1
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.35))
                guard gen == generation else { return }
                withAnimation(.easeIn(duration: 0.6)) { trail = new }
            }
        } else if new > now {
            // The pale chunk shows what comes, then the blood grows into it.
            trail = now
            healTo = new
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.15))
                guard gen == generation else { return }
                withAnimation(.easeOut(duration: 0.5)) { shown = new }
                try? await Task.sleep(for: .seconds(0.55))
                guard gen == generation else { return }
                trail = new
                healTo = nil
            }
        }
    }

    // MARK: The plate (art coordinates)

    private func plate(width: CGFloat) -> some View {
        let win = art.window
        let ww = max(0, width - win.leading - win.trailing)
        let wh = art.size.height - win.top - win.bottom
        return ZStack(alignment: .topLeading) {
            windowLayers(ww: ww, wh: wh)
                .offset(x: win.leading, y: win.top)
            frameImage(width: width)
            if style == .boss, let t = effects.enrageAt, t > 0, t < 1 {
                HPEnrageFang(x: win.leading + ww * t, art: art)
            }
            if style != .compact {
                strips(ww: ww)
            }
        }
        .frame(width: width, height: art.size.height, alignment: .topLeading)
    }

    private func windowLayers(ww: CGFloat, wh: CGFloat) -> some View {
        let b = blood
        let shieldEnd = maximum > 0 ? b + Double(effects.shield) / Double(maximum) : b
        return ZStack(alignment: .topLeading) {
            HPTexture(name: "hp-fill-empty", width: ww, height: wh)
            if trail > b + 0.001 {
                HPTexture(name: "hp-fill-neutral", tint: DarkFantasyTheme.hpGhostTint, width: ww, height: wh)
                    .modifier(HPSpan(from: b, to: trail, width: ww))
            }
            if let healTo, healTo > b + 0.001 {
                HPTexture(name: "hp-fill-neutral", tint: DarkFantasyTheme.hpHealTint, width: ww, height: wh)
                    .modifier(HPSpan(from: b, to: healTo, width: ww))
            }
            HPTexture(name: isLow ? "hp-fill-blood-low" : "hp-fill-blood", width: ww, height: wh)
                .modifier(HPSpan(from: 0, to: b, width: ww))
            dotChunks(ww: ww, wh: wh)
            if effects.frozen {
                HPTexture(name: "hp-fill-neutral", tint: DarkFantasyTheme.hpFrostTint, width: ww, height: wh)
                    .opacity(0.55)
                    .modifier(HPSpan(from: 0, to: b, width: ww))
            }
            if effects.shield > 0 {
                HPTexture(name: "hp-fill-steel", width: ww, height: wh)
                    .modifier(HPSpan(from: b, to: shieldEnd, width: ww))
            }
            if trail > b + 0.001 {
                inkEdge(at: trail, ww: ww, wh: wh, color: DarkFantasyTheme.hpBarInkSoft, width: 1.5)
            }
            if let healTo, healTo > b + 0.001 {
                inkEdge(at: healTo, ww: ww, wh: wh, color: DarkFantasyTheme.hpBarInkSoft, width: 1.5)
            }
            inkEdge(at: b, ww: ww, wh: wh, color: DarkFantasyTheme.hpBarInk, width: 2)
            if isLow {
                HPTexture(name: "hp-cracks", width: ww, height: wh)
                    .opacity(0.8)
            }
        }
        .frame(width: ww, height: wh, alignment: .topLeading)
        .clipped()
    }

    /// What damage over time takes next round, counted back from the end of the
    /// blood: poison, then burning, then bleeding.
    @ViewBuilder
    private func dotChunks(ww: CGFloat, wh: CGFloat) -> some View {
        if maximum > 0 && !effects.dots.isEmpty {
            let b = blood
            let poison = Double(effects.pending("poison")) / Double(maximum)
            let burn = Double(effects.pending("burn")) / Double(maximum)
            let bleed = Double(effects.pending("bleed")) / Double(maximum)
            let poisonFrom = max(0, b - poison)
            let burnFrom = max(0, poisonFrom - burn)
            let bleedFrom = max(0, burnFrom - bleed)
            if poison > 0 {
                HPTexture(name: "hp-fill-neutral", tint: DarkFantasyTheme.hpPoisonTint, width: ww, height: wh)
                    .modifier(HPSpan(from: poisonFrom, to: b, width: ww))
            }
            if burn > 0 {
                HPTexture(name: "hp-fill-neutral", tint: DarkFantasyTheme.hpBurnTint, width: ww, height: wh)
                    .modifier(HPSpan(from: burnFrom, to: poisonFrom, width: ww))
            }
            if bleed > 0 {
                HPTexture(name: "hp-fill-neutral", tint: DarkFantasyTheme.hpBleedTint, width: ww, height: wh)
                    .modifier(HPSpan(from: bleedFrom, to: burnFrom, width: ww))
            }
        }
    }

    @ViewBuilder
    private func inkEdge(at f: Double, ww: CGFloat, wh: CGFloat, color: Color, width: CGFloat) -> some View {
        if f > 0.001 && f < 0.999 {
            Rectangle()
                .fill(color)
                .frame(width: width, height: wh)
                .offset(x: ww * f - width / 2)
        }
    }

    private func frameImage(width: CGFloat) -> some View {
        Image(style == .boss && effects.enraged ? "hp-frame-boss-enraged" : art.frame)
            .resizable(capInsets: EdgeInsets(top: 0, leading: art.capLeading, bottom: 0, trailing: art.capTrailing),
                       resizingMode: .stretch)
            .frame(width: width, height: art.size.height)
            .grayscale(isDead ? 0.85 : 0)
            .brightness(isDead ? -0.3 : 0)
            .modifier(HPGlow(active: glows, still: reduceMotion))
    }

    /// Painted strips on the rails: frost, ooze, flames, blood drips. Top strips
    /// sit on the top rail, bottom strips hang from the bottom rail — the window
    /// stays clear for the number.
    @ViewBuilder
    private func strips(ww: CGFloat) -> some View {
        let x0 = art.window.leading - 6
        let span = ww + 12
        if effects.frozen {
            HPStrip(name: "hp-fx-frost-top", aspect: 16.53, height: 12, width: span)
                .offset(x: x0, y: art.railTop + 2.5 - 12)
            HPStrip(name: "hp-fx-frost-bottom", aspect: 14.87, height: 12, width: span)
                .offset(x: x0, y: art.railBottom - 3)
        }
        if effects.has("poison") {
            HPStrip(name: "hp-fx-ooze-top", aspect: 14.55, height: 11, width: span)
                .offset(x: x0, y: art.railTop + 3 - 11)
            HPStrip(name: "hp-fx-ooze-bottom", aspect: 12.77, height: 13, width: span)
                .offset(x: x0, y: art.railBottom - 3)
        }
        if effects.has("burn") {
            // The char covers the top rail, the flames rise over it.
            HPStrip(name: "hp-fx-burn-top", aspect: 10.7, height: 14, width: span)
                .modifier(HPFlicker(still: reduceMotion))
                .offset(x: x0, y: art.window.top + 1 - 14)
        }
        if effects.has("bleed") {
            HPStrip(name: "hp-fx-bleed-bottom", aspect: 11.8, height: 12, width: span)
                .offset(x: x0, y: art.railBottom - 3.6)
            if !reduceMotion {
                HPBleedDrops(width: span)
                    .offset(x: x0, y: art.railBottom + 5)
            }
        }
    }

    // MARK: The number (layout coordinates, never scaled below 16 pt)

    private func number(outerWidth: CGFloat) -> some View {
        let win = art.window
        let lead = (mirrored ? win.trailing : win.leading) * scale
        let trailing = (mirrored ? win.leading : win.trailing) * scale
        let top = (win.top - topTrim) * scale
        let height = (art.size.height - win.top - win.bottom) * scale
        let ink = DarkFantasyTheme.hpBarInk
        return Text(text ?? "\(current) / \(maximum)")
            .font(DarkFantasyTheme.numeral)
            .monospacedDigit()
            .foregroundStyle(isDead ? DarkFantasyTheme.hpBarDeadText : DarkFantasyTheme.hpBarText)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .shadow(color: ink, radius: 0, x: 1, y: 0)
            .shadow(color: ink, radius: 0, x: -1, y: 0)
            .shadow(color: ink, radius: 0, x: 0, y: 1)
            .shadow(color: ink, radius: 0, x: 0, y: -1)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
            .contentTransition(.numericText())
            .animation(MotionConstants.smooth, value: current)
            .frame(width: max(0, outerWidth - lead - trailing), height: height)
            .offset(x: lead, y: top)
            .allowsHitTesting(false)
    }
}

// MARK: - Pieces

/// A painted strip filling its box: scaled to the height and cropped on the right,
/// never stretched — the blood stays put while the bar empties.
private struct HPTexture: View {
    let name: String
    var tint: Color? = nil
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        DuelArt.image(name)
            .resizable()
            .scaledToFill()
            .frame(width: width, height: height, alignment: .leading)
            .clipped()
            .colorMultiply(tint ?? .white)
    }
}

/// Shows only the part of a window-wide layer between two shares of the window.
private struct HPSpan: ViewModifier {
    let from: Double
    let to: Double
    let width: CGFloat

    func body(content: Content) -> some View {
        let a = max(0, min(1, from))
        let b = max(a, min(1, to))
        return content.mask(alignment: .leading) {
            Rectangle()
                .frame(width: width * CGFloat(b - a))
                .offset(x: width * CGFloat(a))
        }
    }
}

/// An effect strip repeated along the rails, cut to the bar's length.
private struct HPStrip: View {
    let name: String
    let aspect: CGFloat
    let height: CGFloat
    let width: CGFloat

    var body: some View {
        let tile = height * aspect
        let count = max(1, Int((width / tile).rounded(.up)))
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { _ in
                DuelArt.image(name)
                    .resizable()
                    .frame(width: tile, height: height)
            }
        }
        .frame(width: width, height: height, alignment: .leading)
        .clipped()
        .allowsHitTesting(false)
    }
}

/// Low HP or an enraged boss: the frame pulses red (still under Reduce Motion).
private struct HPGlow: ViewModifier {
    let active: Bool
    let still: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if !active {
            content
        } else if still {
            content
                .shadow(color: DarkFantasyTheme.danger.opacity(0.75), radius: 6)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
        } else {
            content
                .phaseAnimator([false, true]) { view, lit in
                    view.shadow(color: DarkFantasyTheme.danger.opacity(lit ? 0.95 : 0.45), radius: lit ? 9 : 4)
                } animation: { _ in
                    .easeInOut(duration: 0.55)
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
        }
    }
}

/// Burning: the painted flames waver (opacity only).
private struct HPFlicker: ViewModifier {
    let still: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if still {
            content
        } else {
            content
                .phaseAnimator([1.0, 0.72]) { view, alpha in
                    view.opacity(alpha)
                } animation: { _ in
                    .easeInOut(duration: 0.45)
                }
        }
    }
}

/// Bleeding: drops come loose from the painted drips under the bar, one by one.
private struct HPBleedDrops: View {
    let width: CGFloat

    private static let spots: [CGFloat] = [0.18, 0.42, 0.66, 0.88]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(Self.spots.enumerated()), id: \.offset) { index, spot in
                Ellipse()
                    .fill(DarkFantasyTheme.hpBloodFill)
                    .overlay(Ellipse().stroke(DarkFantasyTheme.hpBarInk, lineWidth: 0.8))
                    .frame(width: 4, height: 6)
                    .keyframeAnimator(initialValue: 0.0, repeating: true) { drop, fall in
                        drop
                            .offset(y: fall * 22)
                            .opacity(fall < 0.02 ? 0 : 1 - fall)
                    } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(0, duration: 0.05 + 0.35 * Double(index))
                            CubicKeyframe(1, duration: 1.2)
                            MoveKeyframe(0)
                        }
                    }
                    .offset(x: width * spot)
            }
        }
        .frame(width: width, height: 30, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}

/// The boss's enrage mark: the fang's skull clasp sits on the top rail, its tip
/// hangs under the bottom rail, two short crimson ticks mark the window's edges —
/// the number stays clear.
private struct HPEnrageFang: View {
    /// Centre of the mark, in the plate's coordinates.
    let x: CGFloat
    let art: ForgedHPBarStyle.Art

    private let fangHeight: CGFloat = 46

    var body: some View {
        let fangWidth = fangHeight / 3
        let clasp = fangHeight * 0.36
        let tip = fangHeight * 0.30
        ZStack(alignment: .topLeading) {
            tick.offset(x: x - 1.5, y: art.window.top)
            tick.offset(x: x - 1.5, y: art.size.height - art.window.bottom - 4)
            Image("hp-boss-notch")
                .resizable()
                .frame(width: fangWidth, height: fangHeight)
                .frame(width: fangWidth, height: clasp, alignment: .top)
                .clipped()
                .offset(x: x - fangWidth / 2, y: art.railTop + 4 - clasp)
            Image("hp-boss-notch")
                .resizable()
                .frame(width: fangWidth, height: fangHeight)
                .frame(width: fangWidth, height: tip, alignment: .bottom)
                .clipped()
                .offset(x: x - fangWidth / 2, y: art.railBottom - 3)
        }
        .allowsHitTesting(false)
    }

    private var tick: some View {
        Rectangle()
            .fill(DarkFantasyTheme.danger)
            .frame(width: 3, height: 4)
            .overlay(Rectangle().stroke(DarkFantasyTheme.hpBarInk, lineWidth: 1))
    }
}

/// Grotmund's drink beside the hero's Focus: what it still does (`DiceDrink`).
struct DuelDrink: Equatable {
    let art: String
    let word: String
    /// On the picture while the word does not fit.
    var mark: String?
    let spoken: String

    init?(_ match: DiceMatchView?) {
        guard let match, let drink = match.drink, let kind = TavernDrink(rawValue: drink.id) else { return nil }
        art = kind.art
        switch kind {
        case .beer1, .beer2:
            word = kind == .beer1 ? tr("1 Mug", "1 кружка") : tr("2 Mugs", "2 кружки")
            spoken = tr("You came drunk: you started with Focus", "Ты под хмелем: бой начат с фокусом")
        case .beer3:
            let left = max(0, drink.headRounds - match.round + 1)
            word = left > 0 ? tr("Flooded \(left)", "Залит \(left)") : tr("Flooded", "Залит")
            mark = left > 0 ? "\(left)" : nil
            spoken = left > 0 ? tr("Flooded: for \(left) more rounds you strike only the head", "Залит: ещё \(left) \(ruPlural(left, "раунд", "раунда", "раундов")) бьёшь только в голову") : tr("Flooded: the boss hits harder", "Залит: босс бьёт сильнее")
        case .water:
            // It has done its work once the foe has woken.
            guard match.round == 1 else { return nil }
            word = tr("No Scent", "Без запаха")
            spoken = tr("The boss does not smell you and misses this round", "Босс тебя не чует и в этом раунде промажет")
        case .blood:
            word = drink.scar.map { "\($0.label) −50%" } ?? tr("Remembers", "Помнит")
            mark = drink.scar == nil ? nil : "−50%"
            spoken = drink.scar.map { tr("He hits your \($0.label.lowercased()) half as hard", "Сюда он бьёт вдвое слабее: \($0.label.lowercased())") } ?? tr("You will remember where he wounds you first", "Ты запомнишь, куда он ранит тебя первым")
        }
    }
}

/// What is on one side of a duel, over its HP bar (2026-12-23, Art's canvas): each
/// status is its painted coin and a forged tag. When the tags don't fit, only the
/// first keeps its words, then none does; the coins always stay.
struct DuelStatusRow: View {
    var effects: HPBarEffects = .none
    /// A boss: where it strikes next round.
    var next: String? = nil
    /// A boss past its fang: it strikes twice.
    var enraged = false
    /// He called out a stronger hero: percent on his blows (`CourageLine`).
    var courage: Int? = nil
    /// What he drank at Grotmund's before this fight.
    var drink: DuelDrink? = nil

    static let height: CGFloat = 30

    private struct Status: Identifiable, Equatable {
        let id: String
        let text: String
        /// On the coin itself while its tag does not fit: the rounds left, the bonus.
        var mark: String? = nil
        let ink: Color
        /// For VoiceOver, where the tag leaves the word to the coin.
        var spoken: String? = nil
        /// Another picture than the coin of its id.
        var art: String? = nil
    }

    private var statuses: [Status] {
        var list: [Status] = []
        if let next { list.append(Status(id: "next", text: tr("Next: \(next)", "Дальше: \(next)"), ink: DarkFantasyTheme.diceSheetRuneText)) }
        if enraged { list.append(Status(id: "rage", text: tr("+1 Strike", "+1 удар"), ink: DarkFantasyTheme.diceSheetHitText)) }
        // The seal with the war mask, `hp-status-taunt`. Only the number: "Courage +28%" never
        // fits beside five crystals, and the comparison before the fight has said the word.
        if let courage {
            list.append(Status(id: "taunt", text: "+\(courage)%", mark: "+\(courage)", ink: DarkFantasyTheme.goldBright,
                               spoken: tr("Courage, your blows \(courage) percent harder", "Кураж: твои удары сильнее на \(courage) процентов")))
        }
        if let drink {
            list.append(Status(id: "drink", text: drink.word, mark: drink.mark, ink: DarkFantasyTheme.cyan, spoken: drink.spoken, art: drink.art))
        }
        for (kind, word) in [("poison", tr("Poison", "Яд")), ("bleed", tr("Bleed", "Кровотечение")), ("burn", tr("Burn", "Ожог"))] where effects.has(kind) {
            let rounds = effects.rounds(kind)
            list.append(Status(id: kind, text: "\(word) \(rounds)", mark: "\(rounds)", ink: DarkFantasyTheme.diceSheetHitText))
        }
        if effects.frozen { list.append(Status(id: "freeze", text: tr("Frozen", "Заморожен"), ink: DarkFantasyTheme.cyan)) }
        if effects.stunned { list.append(Status(id: "stun", text: tr("Stunned", "Оглушён"), ink: DarkFantasyTheme.gold)) }
        return list
    }

    var body: some View {
        let list = statuses
        ViewThatFits(in: .horizontal) {
            row(list, worded: list.count)
            row(list, worded: 1)
            row(list, worded: 0)
        }
        .frame(height: Self.height, alignment: .leading)
        .animation(.easeInOut(duration: MotionConstants.fast), value: list)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(list.map { $0.spoken ?? $0.text }.joined(separator: ", ")))
        .accessibilityHidden(list.isEmpty)
    }

    private func row(_ list: [Status], worded: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            ForEach(Array(list.enumerated()), id: \.element.id) { index, status in
                HStack(spacing: -9) {
                    Image(status.art ?? "hp-status-\(status.id)")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: Self.height, height: Self.height)
                        .zIndex(1)
                        .overlay(alignment: .bottomTrailing) {
                            if index >= worded, let mark = status.mark { counter(mark) }
                        }
                    if index < worded {
                        ForgedTag(text: status.text.uppercased(), ink: status.ink)
                    }
                }
                .transition(.opacity)
            }
        }
        .fixedSize()
    }

    private func counter(_ mark: String) -> some View {
        Text(mark)
            .font(DarkFantasyTheme.itemSlotTab)
            .monospacedDigit()
            .foregroundStyle(DarkFantasyTheme.hpBarText)
            .shadow(color: DarkFantasyTheme.hpBarInk, radius: 0, x: 1, y: 1)
            .shadow(color: DarkFantasyTheme.hpBarInk, radius: 0, x: -1, y: -1)
    }
}

// MARK: - HPBarView (callers' API)

/// Unified HP bar used across Hub, Combat, and Hero screens — the forged bars
/// since 2026-12-18. `.compact` is the slim iron bar (lists, under a portrait);
/// `.widget` and `.large` are the hero's forged bar. Pass `style` for a foe or a boss.
struct HPBarView: View {
    let currentHp: Int
    let maxHp: Int

    /// Display size preset.
    var size: BarSize = .compact

    /// `.compact`: the number beside the bar while HP is not full. The forged
    /// bars always carry their number.
    var showTextInside: Bool = false

    /// Kept for callers: a forged bar pulses below 25 % on its own.
    var pulseOnCritical: Bool = false

    /// Kept for callers: the heart on the frame says HP.
    var label: String = tr("HP", "Здоровье")

    var style: ForgedHPBarStyle? = nil
    var effects: HPBarEffects = .none

    enum BarSize {
        case compact   // the slim iron bar — lists, small cards
        case widget    // the hero's forged bar
        case large     // the hero's forged bar — hero card footers
    }

    var body: some View {
        if size == .compact && (style == nil || style == .compact) {
            HStack(spacing: LayoutConstants.spaceXS) {
                ForgedHPBar(current: currentHp, maximum: maxHp, style: .compact, effects: effects, showsNumber: false)
                if showTextInside && currentHp < maxHp {
                    Text("\(currentHp) / \(maxHp)")
                        .font(DarkFantasyTheme.numeral)
                        .monospacedDigit()
                        .foregroundStyle(DarkFantasyTheme.hpBarText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .fixedSize()
                        .contentTransition(.numericText())
                        .animation(MotionConstants.smooth, value: currentHp)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Health: \(currentHp) of \(maxHp)")
        } else {
            ForgedHPBar(current: currentHp, maximum: maxHp, style: style ?? .hero, effects: effects, hugsRails: true)
        }
    }
}
