import SwiftUI

// MARK: - Boss art primitives
//
// Every boss has two pieces of art (see `EnemyPortraitResolver`): a portrait
// (head & shoulders) for medallions and result cards, and a full-body cutout
// for anything that puts the boss on a stage. These views are the shared
// building blocks of the dungeon flow — the dungeon screen, the pre-fight
// intro, the dossier, dice combat, the killing blow and the victory screen
// all stand the same boss on the same lit floor.
//
// This file used to hold `DungeonBossCard`, the 2-column grid cell the
// dungeon stage replaced (2026-10-15).

/// How a boss is drawn: lit, dimmed after defeat, a silhouette while
/// locked, or `hit` — the boss's shape in solid red, laid over the lit art
/// for the hit flash in combat.
enum BossArtStyle {
    case lit
    case defeated
    case silhouette
    case hit

    init(_ state: BossState) {
        switch state {
        case .current: self = .lit
        case .defeated: self = .defeated
        case .locked: self = .silhouette
        }
    }
}

/// One piece of boss art in a given style. The art is a transparent cutout,
/// so a template render of it is a clean silhouette.
struct BossArtImage: View {
    enum Kind { case full, portrait }

    let boss: BossInfo
    var kind: Kind = .full
    var style: BossArtStyle = .lit
    var contentMode: ContentMode = .fit

    private var asset: String? {
        kind == .full
            ? EnemyPortraitResolver.fullBodyAsset(boss)
            : EnemyPortraitResolver.portraitAsset(boss)
    }

    var body: some View {
        if let asset {
            switch style {
            case .lit:
                Image(asset)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: contentMode)
            case .defeated:
                Image(asset)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: contentMode)
                    .grayscale(1)
                    .brightness(-0.2)
            case .silhouette:
                Image(asset)
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: contentMode)
                    .foregroundStyle(DarkFantasyTheme.bgTertiary)
            case .hit:
                Image(asset)
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: contentMode)
                    .foregroundStyle(DarkFantasyTheme.danger)
            }
        } else {
            // The boss's art pack is still downloading: someone stands in the
            // dark, never an icon on a square (Art, 2026-12-24).
            Image(kind == .full ? "boss-arena-warden-full" : "boss-arena-warden-portrait")
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: contentMode)
                .foregroundStyle(style == .hit ? DarkFantasyTheme.danger : DarkFantasyTheme.bgTertiary)
        }
    }
}

/// Full-body boss standing in a pool of light on a dark floor. Static light
/// only — no idle glow, no pulsing.
/// The boss's own corner of its dungeon: the painted trail map, framed on
/// the clearing where this boss stands (`DungeonTrailConfig.stands`). Every
/// boss gets a different slice of the same art, so no extra paintings ship
/// (Art, 2026-12-16: "каждому боссу атмосферный фон").
struct BossLairBackdrop: View {
    let dungeonId: String?
    /// Boss number 1…10, the same as `BossInfo.id`.
    let bossIndex: Int
    /// How much of the map's height the frame shows: 1 / zoom.
    var zoom: CGFloat = 2.4
    /// Drifting motes in the dungeon's colour; nil = still air.
    var embers: Color? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Explicit: the private environment value must not narrow the memberwise init.
    init(dungeonId: String?, bossIndex: Int, zoom: CGFloat = 2.4, embers: Color? = nil) {
        self.dungeonId = dungeonId
        self.bossIndex = bossIndex
        self.zoom = zoom
        self.embers = embers
    }

    var body: some View {
        GeometryReader { geo in
            if let config = DungeonTrailConfig.config(for: dungeonId),
               config.stands.indices.contains(bossIndex - 1),
               UIImage(named: config.background) != nil {
                let stand = config.stands[bossIndex - 1]
                let h = geo.size.height * zoom
                let w = max(h * DungeonTrailConfig.imageAspect, geo.size.width)
                // The boss's feet at the stage's centre, near the bottom;
                // clamped so the art always covers the frame.
                let x = min(0, max(geo.size.width - w, geo.size.width / 2 - stand.x * w))
                let y = min(0, max(geo.size.height - h, geo.size.height * 0.86 - stand.y * h))
                ZStack(alignment: .topLeading) {
                    Image(config.background)
                        .resizable()
                        .frame(width: w, height: h)
                        .offset(x: x, y: y)
                    // Darken toward the edges so the boss and the HUD stay on top.
                    RadialGradient(
                        colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.5)],
                        center: UnitPoint(x: 0.5, y: 0.75),
                        startRadius: geo.size.width * 0.22,
                        endRadius: geo.size.width * 0.8
                    )
                    LinearGradient(
                        colors: [DarkFantasyTheme.bgAbyss.opacity(0.55), .clear, .clear, DarkFantasyTheme.bgPrimary.opacity(0.6)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    if let embers, !reduceMotion {
                        LairEmbers(color: embers)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .clipped()
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Motes drifting up through the lair, in the dungeon's colour. Code, not
/// paint (ART_STYLE_GUIDE: particles are never baked into a PNG).
struct LairEmbers: View {
    let color: Color

    @AppStorage(GraphicsLoad.weatherKey) private var drawsWeather = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !drawsWeather)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for i in 0..<14 {
                    let seed = Double(i) * 0.731
                    let period = 4.2 + (seed * 1.9).truncatingRemainder(dividingBy: 1.8)
                    let phase = ((t / period) + seed).truncatingRemainder(dividingBy: 1)
                    let x = size.width * ((seed * 4.7).truncatingRemainder(dividingBy: 1))
                        + sin(t * 1.1 + seed * 7) * 10
                    let y = size.height * (0.95 - 0.75 * phase)
                    let alpha = phase < 0.15 ? phase / 0.15 : (1 - phase)
                    let r = 1.0 + 1.8 * (1 - phase)
                    context.opacity = alpha * 0.8
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .color(color))
                }
            }
        }
        .opacity(drawsWeather ? 1 : 0)
        .allowsHitTesting(false)
    }
}

/// The boss breathes: a slow rise and settle, so the stage isn't a still
/// picture (Art, 2026-12-16: "экран с боссом … анимации"). Off with Reduce Motion.
struct BossIdleMotion: ViewModifier {
    var amplitude: CGFloat = 3
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    init(amplitude: CGFloat = 3) { self.amplitude = amplitude }

    func body(content: Content) -> some View {
        content
            .offset(y: reduceMotion ? 0 : (up ? -amplitude : amplitude * 0.4))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { up = true }
            }
    }
}

extension View {
    func bossIdle(amplitude: CGFloat = 3) -> some View { modifier(BossIdleMotion(amplitude: amplitude)) }
}

struct BossStageArt: View {
    let boss: BossInfo
    var style: BossArtStyle = .lit
    /// Face left, the enemy side in combat.
    var mirrored: Bool = false
    var light: Color = DarkFantasyTheme.gold
    /// Combat hit flash: the boss's own shape washes red for a beat.
    var hitFlash: Bool = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .bottom) {
                // Pool of light behind the figure
                RadialGradient(
                    colors: [
                        light.opacity(style == .lit ? 0.28 : 0.10),
                        light.opacity(style == .lit ? 0.08 : 0.03),
                        .clear
                    ],
                    center: UnitPoint(x: 0.5, y: 0.55),
                    startRadius: 0,
                    endRadius: max(w, h) * 0.5
                )
                .frame(width: w, height: h)

                // Contact shadow on the floor
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [DarkFantasyTheme.bgAbyss.opacity(0.9), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: w * 0.32
                        )
                    )
                    .frame(width: w * 0.64, height: max(12, h * 0.08))

                BossArtImage(boss: boss, kind: .full, style: style)
                    .overlay {
                        BossArtImage(boss: boss, kind: .full, style: .hit)
                            .opacity(hitFlash ? 0.45 : 0)
                            .animation(.easeOut(duration: 0.12), value: hitFlash)
                            .allowsHitTesting(false)
                    }
                    .scaleEffect(x: mirrored ? -1 : 1, y: 1)
                    .frame(width: w * 0.92, height: h * 0.95, alignment: .bottom)
                    .padding(.bottom, h * 0.03)
            }
            .frame(width: w, height: h)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(style == .silhouette ? "Unknown enemy" : boss.name))
    }
}

/// Round portrait medallion used on the dungeon path, the victory screen and
/// teasers. Defeated bosses go grey under the green seal of a quest handed in,
/// the current one burns gold, locked ones are silhouettes under a padlock
/// (2026-12-20, canvas board Б1).
struct BossMedallion: View {
    let boss: BossInfo
    let state: BossState
    let size: CGFloat
    var isSelected: Bool = false

    private var ringColor: Color {
        switch state {
        case .defeated: return isSelected ? DarkFantasyTheme.goldDim : DarkFantasyTheme.borderMedium
        case .current: return DarkFantasyTheme.goldBright
        case .locked: return isSelected ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.borderMedium
        }
    }

    var body: some View {
        ZStack {
            Circle().fill(DarkFantasyTheme.bgSecondary)
            BossArtImage(boss: boss, kind: .portrait, style: BossArtStyle(state), contentMode: .fill)
                .frame(width: size, height: size)
                .clipShape(Circle())
            if state == .locked {
                Image("icon-padlock")
                    .resizable()
                    .scaledToFit()
                    .frame(width: size * 0.42, height: size * 0.42)
                    .opacity(0.85)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size, height: size)
        .overlay(
            Circle().stroke(ringColor, lineWidth: state == .current ? 3 : (isSelected ? 2.5 : 2))
        )
        .shadow(color: state == .current ? DarkFantasyTheme.goldGlow : .clear, radius: 10)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 1)
        .overlay(alignment: .bottomTrailing) {
            if state == .defeated {
                Image("slot-seal-claimed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: max(16, size * 0.56), height: max(16, size * 0.56))
                    .offset(x: 5, y: 5)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The dungeon as a path of medallions: defeated, the current boss (larger),
/// then silhouettes. Tapping a medallion puts that boss on the stage.
struct BossPathRow: View {
    let bosses: [BossInfo]
    let state: (Int) -> BossState
    let selectedIndex: Int
    let onSelect: (Int) -> Void

    private let smallSize: CGFloat = 30
    private let currentSize: CGFloat = 46

    var body: some View {
        let currentIndex = bosses.indices.first { state($0) == .current }
        HStack(spacing: 0) {
            ForEach(Array(bosses.enumerated()), id: \.element.id) { index, boss in
                let s = state(index)
                Button {
                    onSelect(index)
                } label: {
                    BossMedallion(
                        boss: boss,
                        state: s,
                        size: s == .current ? currentSize : smallSize,
                        isSelected: index == selectedIndex
                    )
                    .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(medallionLabel(boss: boss, index: index, state: s)))
                .accessibilityAddTraits(index == selectedIndex ? .isSelected : [])
            }
        }
        .background(alignment: .center) {
            GeometryReader { geo in
                let step = geo.size.width / CGFloat(max(bosses.count, 1))
                let reached = CGFloat(currentIndex ?? bosses.count - 1)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(DarkFantasyTheme.bgTertiary)
                        .frame(height: 4)
                    Capsule()
                        .fill(LinearGradient(colors: [DarkFantasyTheme.goldDim, DarkFantasyTheme.gold],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, step * reached), height: 4)
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
                .padding(.horizontal, step / 2)
                .frame(maxHeight: .infinity)
            }
            .allowsHitTesting(false)
        }
    }

    private func medallionLabel(boss: BossInfo, index: Int, state: BossState) -> String {
        switch state {
        case .defeated: return tr("Stage \(index + 1), \(boss.name), defeated", "Этап \(index + 1), \(boss.name.tr), побеждён")
        case .current: return tr("Stage \(index + 1), \(boss.name), next fight", "Этап \(index + 1), \(boss.name.tr), следующий бой")
        case .locked: return tr("Stage \(index + 1), locked", "Этап \(index + 1), закрыт")
        }
    }
}

extension BossInfo {
    /// One-line hook for stage and teaser copy: the authored tagline, else
    /// the description when it is short, else its first sentence.
    var hookLine: String {
        if let tagline, !tagline.isEmpty { return tagline }
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count <= 110 { return text }
        if let end = text.firstIndex(where: { ".!?".contains($0) }) {
            return String(text[...end])
        }
        return text
    }
}
