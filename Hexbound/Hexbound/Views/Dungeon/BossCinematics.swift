import SwiftUI

// MARK: - Boss flow: shared pieces
//
// 2026-12-20, canvas "кит v2 и экраны", boards Б1–Б6 (Art: "the new boss
// reveal should be a cool animation like the hero forge, not just circles";
// "a short destruction animation before the victory modal, not a crossed-out
// boss"). The dungeon screen and the dossier stand the boss in its pit; three
// cinematics play around a fight:
//
//   • `BossIntroOverlay`     — before the fight: out of the dark, the name slams
//                               onto a gold plate, FIGHT!
//   • the boss's finale      — after the killing blow: his card blows up before the
//                               stands, SLAIN stamps down (`BossShatterOverlay.swift`).
//   • `BossAwakeningOverlay` — the next boss: it rams its seal from behind, the
//                               chains snap, the light goes, eyes, it lands.
//
// Each cinematic runs on one clock (`TimelineView`) and reads every piece's
// state off the time since it started, so a tap skips to its last frame and
// Reduce Motion shows that frame. AI paints, code rules: cracks, glow, the
// letterbox, the shake and every flash are code over painted sprites
// (`Assets.xcassets/FX`, the seals, the chain, the SLAIN stamp).

/// Small maths for the cinematics' clocks.
enum Cine {
    enum Ease { case linear, easeIn, easeOut, easeInOut }

    /// 0 → 1 while `t` runs from `a` to `b`: clamped, eased.
    static func ramp(_ t: Double, _ a: Double, _ b: Double, _ ease: Ease = .easeOut) -> Double {
        guard b > a else { return t >= b ? 1 : 0 }
        let x = min(1, max(0, (t - a) / (b - a)))
        switch ease {
        case .linear: return x
        case .easeIn: return x * x * x
        case .easeOut: return 1 - pow(1 - x, 3)
        case .easeInOut: return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
        }
    }

    /// Up and down again: 0 before `a`, 1 at `peak`, 0 from `b` on.
    static func pulse(_ t: Double, _ a: Double, _ peak: Double, _ b: Double) -> Double {
        if t <= a || t >= b { return 0 }
        return t < peak ? ramp(t, a, peak, .easeOut) : 1 - ramp(t, peak, b, .easeIn)
    }

    static func mix(_ from: CGFloat, _ to: CGFloat, _ p: Double) -> CGFloat {
        from + (to - from) * CGFloat(p)
    }

    /// A blow's shake, dying out over `length` seconds after `at`.
    static func shake(_ t: Double, at: Double, length: Double, amplitude: CGFloat) -> CGSize {
        let dt = t - at
        guard GraphicsLoad.shakes, dt >= 0, dt < length else { return .zero }
        let fade = CGFloat(1 - dt / length)
        return CGSize(width: CGFloat(sin(dt * 91)) * amplitude * fade,
                      height: CGFloat(cos(dt * 77)) * amplitude * 0.6 * fade)
    }

    static func sum(_ shakes: CGSize...) -> CGSize {
        shakes.reduce(.zero) { CGSize(width: $0.width + $1.width, height: $0.height + $1.height) }
    }
}

// MARK: - The pit

/// The dungeon's boss pit: a painted night arena behind the boss screens and
/// cinematics (`bg-pit-<dungeon id, hyphens>`; prompts in
/// `docs/08_prompts/BOSS_FLOW_PROMPTS.md`). A dungeon without one yet falls
/// back to the boss's corner of its trail map (`BossLairBackdrop`).
enum BossPit {
    static func asset(for dungeonId: String?) -> String? {
        guard let dungeonId else { return nil }
        let name = "bg-pit-" + dungeonId.replacingOccurrences(of: "_", with: "-")
        return UIImage(named: name) != nil ? name : nil
    }
}

struct BossPitBackdrop: View {
    let dungeonId: String?
    /// Boss number 1…10 (`BossInfo.id`): frames the fallback lair.
    let bossIndex: Int
    /// Motes in the dungeon's colour; nil = still air.
    var embers: Color? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(dungeonId: String?, bossIndex: Int, embers: Color? = nil) {
        self.dungeonId = dungeonId
        self.bossIndex = bossIndex
        self.embers = embers
    }

    var body: some View {
        if let pit = BossPit.asset(for: dungeonId) {
            GeometryReader { geo in
                ZStack {
                    Image(pit)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                    if let embers, !reduceMotion {
                        LairEmbers(color: embers)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else {
            BossLairBackdrop(dungeonId: dungeonId, bossIndex: bossIndex, zoom: 1.25, embers: embers)
        }
    }
}

// MARK: - The figure

/// A boss's full-body cutout as the boss flow draws it: facing left, as in
/// the fight, bottom-aligned in its box so it stands on the floor.
struct CineBoss: View {
    let boss: BossInfo
    var style: BossArtStyle = .lit

    var body: some View {
        BossArtImage(boss: boss, kind: .full, style: style)
            .scaleEffect(x: -1, y: 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}

/// The contact shadow a boss stands in.
struct CineFloorShadow: View {
    var body: some View {
        Ellipse()
            .fill(RadialGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), .clear],
                                 center: .center, startRadius: 0, endRadius: 110))
            .accessibilityHidden(true)
    }
}

/// A piece of the boss when it breaks: a polygon in unit coordinates.
struct ShardShape: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: CGPoint(x: rect.minX + first.x * rect.width, y: rect.minY + first.y * rect.height))
        for p in points.dropFirst() {
            path.addLine(to: CGPoint(x: rect.minX + p.x * rect.width, y: rect.minY + p.y * rect.height))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Lettering

/// The boss's name on a gold plate of the kit — the cinematics' title card.
struct CineNamePlate: View {
    let name: String

    var body: some View {
        Text(name)
            .font(DarkFantasyTheme.cinematicTitle)
            .tracking(0.5)
            .foregroundStyle(ForgedPlateFamily.gold.ink)
            .shadow(color: ForgedPlateFamily.gold.inkShadow, radius: 0, y: 1)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 34)
            .frame(height: 66)
            .frame(maxWidth: .infinity)
            .background(ForgedPlate(family: .gold))
            .shadow(color: DarkFantasyTheme.goldGlow, radius: 16)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 6, y: 4)
    }
}

/// SPARRING / BOSS on a crimson plate, the level and HP on tags beside it.
struct CineBossTags: View {
    let boss: BossInfo
    var stage: Int? = nil

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(boss.isRealBoss ? tr("BOSS", "БОСС") : tr("SPARRING", "СПАРРИНГ"))
                .font(DarkFantasyTheme.diceRibbon)
                .tracking(2)
                .foregroundStyle(ForgedPlateFamily.crimson.ink)
                .shadow(color: ForgedPlateFamily.crimson.inkShadow, radius: 0, y: 1)
                .padding(.horizontal, LayoutConstants.spaceMD)
                .frame(height: 30)
                .background(ForgedPlate(family: .crimson))
                .fixedSize()
            if let stage {
                ForgedTag(text: tr("STAGE \(stage)", "ЭТАП \(stage)"), ink: DarkFantasyTheme.gold, height: 30)
            }
            ForgedTag(text: tr("LV \(boss.level)", "УР \(boss.level)"), ink: DarkFantasyTheme.gold, height: 30)
            ForgedTag(text: tr("\(boss.hp) HP", "\(boss.hp) ХП"), ink: DarkFantasyTheme.diceSheetHitText, height: 30)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(boss.isRealBoss ? "Boss" : "Sparring"), level \(boss.level), \(boss.hp) HP"))
    }
}

// MARK: - Letterbox

/// Cinema bars over the top and bottom of the screen, a caption in each.
/// `amount` 0…1 grows them in and out. `insets` are the screen's safe area.
struct CineLetterbox: View {
    let amount: Double
    let insets: EdgeInsets
    var top: String? = nil
    var bottom: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            bar(top, edge: insets.top + 46, isTop: true)
            Spacer(minLength: 0)
            bar(bottom, edge: insets.bottom + 54, isTop: false)
        }
        .allowsHitTesting(false)
    }

    private func bar(_ text: String?, edge: CGFloat, isTop: Bool) -> some View {
        DarkFantasyTheme.bgAbyss
            .frame(height: edge * CGFloat(amount))
            .overlay(alignment: isTop ? .bottom : .top) {
                VStack(spacing: 0) {
                    if !isTop { hairline }
                    if let text {
                        Text(text)
                            .font(isTop ? DarkFantasyTheme.cardTitle : DarkFantasyTheme.body)
                            .tracking(isTop ? 4 : 0)
                            .foregroundStyle(isTop ? DarkFantasyTheme.gold : DarkFantasyTheme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, LayoutConstants.screenPadding)
                            .padding(.vertical, LayoutConstants.spaceMS)
                    }
                    if isTop { hairline }
                }
                .opacity(amount)
            }
            .clipped()
    }

    private var hairline: some View {
        Rectangle()
            .fill(DarkFantasyTheme.gold.opacity(DarkFantasyTheme.opacityStrong))
            .frame(height: 1)
    }
}

// MARK: - FX

/// A painted FX sprite (`Assets.xcassets/FX`) at a point, sized and faded.
struct CineSprite: View {
    let asset: String
    let size: CGFloat
    var opacity: Double = 1
    var scale: CGFloat = 1
    var rotation: Double = 0
    var tint: Color? = nil

    var body: some View {
        Image(asset)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .colorMultiply(tint ?? .white)
            .frame(width: size, height: size)
            .scaleEffect(scale)          // VFX: exempt from the no-scale rule
            .rotationEffect(.degrees(rotation))
            .opacity(opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
