import SwiftUI

// MARK: - The nest

/// The Knot's nest in the dark: the hero leads a torch with a finger, what is worth taking
/// glints in its light, and is his when the fire is held on it. Blue eyes give way to the
/// light. Two purses (once per account) and the other half of the jaw; what is taken is
/// decided by the server.
struct KnotNestView: View {
    let isLive: Bool
    let onHalf: () -> Void
    let onDoor: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    @State private var torch = NestTorch()
    /// Found and on its way to the server, or taken.
    @State private var gone: Set<Int> = []
    @State private var isLit = false

    private var store: FaceDoorStore { .shared }
    private var hero: Character? { appState.currentCharacter }
    private var hasHalf: Bool { store.stage(of: hero) == .jawWhole }

    /// What still lies here.
    private var finds: [NestFind] {
        let purses = store.quest(of: hero)?.purses ?? []
        return NestFind.all.filter { find in
            guard !gone.contains(find.id) else { return false }
            guard let place = find.purse else { return !hasHalf }
            return !(purses.indices.contains(place) && purses[place])
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geo in
                let size = geo.size
                ZStack(alignment: .topLeading) {
                    Image("knot-nest")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: size.width, height: size.height)
                        .clipped()
                        .accessibilityHidden(true)
                    ForEach(finds) { find in
                        Image(find.art)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: find.width)
                            .rotationEffect(.degrees(find.turn))
                            .position(x: size.width * find.at.x, y: size.height * find.at.y)
                            .accessibilityLabel(find.purse == nil ? language("Half of the jaw", "Половина челюсти") : language("A purse", "Кошель"))
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { take(find) }
                    }
                    TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !isLive)) { timeline in
                        let now = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { context, _ in
                            torch.draw(in: &context, size: size, now: now, finds: finds, calm: reduceMotion)
                        }
                        .onChange(of: timeline.date) {
                            if let found = torch.step(now: now, size: size, finds: finds) { take(found) }
                        }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            if !isLit {
                                isLit = true
                                SFXManager.shared.play(.torchIgnite)
                            }
                            // The light goes ahead of the finger, not under it.
                            torch.goal = CGPoint(x: drag.location.x, y: drag.location.y - 70)
                        },
                    including: isLive ? .all : .none
                )
            }
            .ignoresSafeArea()

            Group {
                if hasHalf {
                    QuestPlateButton(title: language("To the door", "К двери"), action: onDoor)
                } else if !isLit {
                    Text(language("Lead the torch. Hold the fire where something glints.", "Веди факел. Держи огонь там, где блестит."))
                        .font(DarkFantasyTheme.npcRemark)
                        .foregroundStyle(DarkFantasyTheme.medallionParchment)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, LayoutConstants.spaceMD)
            .transition(.opacity)
        }
    }

    private func take(_ find: NestFind) {
        guard gone.insert(find.id).inserted else { return }
        HapticManager.medium()
        Task { @MainActor in
            let answer = await store.act(find.purse == nil ? .shard : .purse, place: find.purse, for: hero)
            guard let answer else {
                gone.remove(find.id)
                torch.drop(find)
                appState.showToast(language("It slipped out of your hand", "Выскользнуло из рук"),
                                   subtitle: language("No connection. Try again.", "Нет связи. Попробуй ещё раз."), type: .error)
                return
            }
            if find.purse == nil { return onHalf() }
            guard let paid = answer.paid, paid > 0 else { return }
            if let gold = answer.gold { appState.currentCharacter?.gold = gold }
            SFXManager.shared.play(.coinsJingle)
            appState.showToast(language("+\(paid) gold", "+\(paid) золота"),
                               subtitle: language("Its owner has no more use for it", "Хозяину уже не нужен"), type: .reward)
        }
    }
}

/// A thing in the nest, by its place on the screen.
struct NestFind: Identifiable, Equatable {
    let id: Int
    let at: UnitPoint
    let art: String
    let width: CGFloat
    let turn: Double
    /// Which purse; nil: the half of the jaw.
    let purse: Int?

    static let all = [
        NestFind(id: 0, at: UnitPoint(x: 0.78, y: 0.68), art: "jaw-right", width: 58, turn: 78, purse: nil),
        NestFind(id: 1, at: UnitPoint(x: 0.24, y: 0.7), art: "rush2-icon-goldpouch", width: 42, turn: 18, purse: 0),
        NestFind(id: 2, at: UnitPoint(x: 0.56, y: 0.79), art: "rush2-icon-goldpouch", width: 40, turn: -24, purse: 1),
    ]
}

/// The torch and what it lights, stepped and drawn frame by frame: no view watches it.
@MainActor
final class NestTorch {
    private struct Eyes {
        let at: UnitPoint
        let size: CGFloat
        let phase: Double
        var strength = 0.0
        var hiddenUntil = 0.0
    }

    /// Where the light is wanted; nil until the first touch, then it stands in the middle.
    var goal: CGPoint?
    private var light = CGPoint.zero
    private var last = 0.0
    /// How long the fire has been held on each find, seconds.
    private var held: [Int: Double] = [:]
    private var eyes: [Eyes] = NestTorch.places.enumerated().map { index, place in
        Eyes(at: place, size: CGFloat(3 + index % 3), phase: Double(index) * 2.3)
    }

    private static let places = [
        UnitPoint(x: 0.2, y: 0.3), UnitPoint(x: 0.72, y: 0.36), UnitPoint(x: 0.27, y: 0.55), UnitPoint(x: 0.86, y: 0.52),
        UnitPoint(x: 0.12, y: 0.8), UnitPoint(x: 0.45, y: 0.66), UnitPoint(x: 0.88, y: 0.84), UnitPoint(x: 0.5, y: 0.42),
    ]

    private static let reach: CGFloat = 118
    private static let hold = 0.7
    /// How near the fire must be.
    private static let touch: CGFloat = 44

    func drop(_ find: NestFind) { held[find.id] = 0 }

    /// One frame on; gives back a find the fire has been held on long enough.
    func step(now: Double, size: CGSize, finds: [NestFind]) -> NestFind? {
        let passed = min(0.1, max(0, now - last))
        if last == 0 { light = CGPoint(x: size.width / 2, y: size.height * 0.56) }
        last = now
        let goal = goal ?? CGPoint(x: size.width / 2, y: size.height * 0.56)
        let pull = CGFloat(1 - pow(0.8, passed * 60))
        light.x += (goal.x - light.x) * pull
        light.y += (goal.y - light.y) * pull

        for index in eyes.indices {
            let away = hypot(eyes[index].at.x * size.width - light.x, eyes[index].at.y * size.height - light.y)
            if away < Self.reach * 1.25, eyes[index].hiddenUntil < now { eyes[index].hiddenUntil = now + 1.8 }
            let isShut = eyes[index].hiddenUntil > now || sin(now / 0.7 + eyes[index].phase) > 0.94
            let wanted: Double = isShut ? 0 : 1
            eyes[index].strength += (wanted - eyes[index].strength) * (1 - pow(0.75, passed * 60))
        }

        for find in finds {
            let isHot = distance(to: find, in: size) < Self.touch
            held[find.id] = isHot ? held[find.id, default: 0] + passed : 0
            if held[find.id, default: 0] > Self.hold {
                held[find.id] = 0
                return find
            }
        }
        return nil
    }

    private func distance(to find: NestFind, in size: CGSize) -> CGFloat {
        hypot(find.at.x * size.width - light.x, find.at.y * size.height - light.y)
    }

    // MARK: Drawing

    func draw(in context: inout GraphicsContext, size: CGSize, now: Double, finds: [NestFind], calm: Bool) {
        let whole = Path(CGRect(origin: .zero, size: size))
        let flicker: Double = calm ? 0 : sin(now * 11) * 3 + sin(now * 27) * 2
        let reach = Self.reach + CGFloat(flicker)

        // The dark, with the light cut out of it.
        context.fill(whole, with: .color(DarkFantasyTheme.bgAbyss.opacity(0.955)))
        context.blendMode = .destinationOut
        context.fill(whole, with: .radialGradient(
            Gradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.8), location: 0.45), .init(color: .clear, location: 1)]),
            center: light, startRadius: 8, endRadius: reach))
        context.blendMode = .normal
        let warm = DarkFantasyTheme.btnOrangeBright
        context.fill(whole, with: .radialGradient(Gradient(colors: [warm.opacity(0.3), warm.opacity(0)]),
                                                  center: light, startRadius: 0, endRadius: reach))

        for pair in eyes where pair.strength > 0.03 {
            let at = CGPoint(x: pair.at.x * size.width, y: pair.at.y * size.height)
            for side: CGFloat in [-1, 1] {
                let eye = CGRect(x: at.x + side * pair.size * 1.7 - pair.size, y: at.y - pair.size * 0.7,
                                 width: pair.size * 2, height: pair.size * 1.4)
                context.fill(Path(ellipseIn: eye), with: .color(DarkFantasyTheme.upgradeBlue.opacity(pair.strength)))
            }
        }

        for find in finds {
            let at = CGPoint(x: find.at.x * size.width, y: find.at.y * size.height)
            let away = distance(to: find, in: size)
            if away < reach * 0.95 {
                let beat: Double = calm ? 1 : pow(max(0, sin(now * 3.8 + Double(find.id) * 2)), 6)
                let arm = CGFloat(beat * 9 + 2)
                var glint = Path()
                glint.move(to: CGPoint(x: at.x - arm, y: at.y - 12))
                glint.addLine(to: CGPoint(x: at.x + arm, y: at.y - 12))
                glint.move(to: CGPoint(x: at.x, y: at.y - 12 - arm))
                glint.addLine(to: CGPoint(x: at.x, y: at.y - 12 + arm))
                context.stroke(glint, with: .color(DarkFantasyTheme.goldBright), lineWidth: 2)
            }
            if away < Self.touch {
                let part = min(1, held[find.id, default: 0] / Self.hold)
                var ring = Path()
                ring.addArc(center: at, radius: 40, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * part), clockwise: false)
                context.stroke(ring, with: .color(DarkFantasyTheme.worldLine), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }

        drawTorch(in: &context, now: now, calm: calm)
    }

    /// The torch itself hangs beside its light, clear of what it shows.
    private func drawTorch(in context: inout GraphicsContext, now: Double, calm: Bool) {
        let foot = CGPoint(x: light.x + 35, y: light.y + 40)
        // Mirrored: the handle points away from the light, the head is under the flame.
        var stick = context
        stick.translateBy(x: foot.x + 42, y: foot.y - 10)
        stick.scaleBy(x: -1, y: 1)
        stick.draw(stick.resolve(Image("rush2-icon-torch")), in: CGRect(x: 0, y: 0, width: 54, height: 66))
        let tongues: [(CGFloat, Color)] = [
            (26, DarkFantasyTheme.btnOrangePrimary), (17, DarkFantasyTheme.btnOrangeBright), (9, DarkFantasyTheme.goldBright),
        ]
        for (index, tongue) in tongues.enumerated() {
            let (q, colour) = tongue
            let sway: Double = calm ? 0 : sin(now * 1000 / Double(83 + index * 13) + Double(index))
            let leap: Double = calm ? 0 : sin(now * 18 + Double(index)) * 3
            let lean = CGFloat(sway) * q * 0.18
            let tall = q * 1.9 + CGFloat(leap)
            var flame = Path()
            flame.move(to: CGPoint(x: foot.x - q * 0.55, y: foot.y))
            flame.addCurve(to: CGPoint(x: foot.x + lean, y: foot.y - tall),
                           control1: CGPoint(x: foot.x - q * 0.8, y: foot.y - tall * 0.45),
                           control2: CGPoint(x: foot.x - q * 0.15, y: foot.y - tall * 0.55))
            flame.addCurve(to: CGPoint(x: foot.x + q * 0.55, y: foot.y),
                           control1: CGPoint(x: foot.x + q * 0.2, y: foot.y - tall * 0.6),
                           control2: CGPoint(x: foot.x + q * 0.8, y: foot.y - tall * 0.4))
            flame.addQuadCurve(to: CGPoint(x: foot.x - q * 0.55, y: foot.y), control: CGPoint(x: foot.x, y: foot.y + q * 0.35))
            context.fill(flame, with: .color(colour))
        }
    }
}
