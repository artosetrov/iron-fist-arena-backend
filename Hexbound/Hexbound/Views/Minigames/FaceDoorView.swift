import SwiftUI

// MARK: - The door with a face

/// The way into the Descent until it is open: a door with a face pressed into it, its lower jaw
/// missing. With both halves in hand the hero lays them in (a drag or a tap), the jaw clacks,
/// the eyes light up and the slab goes down into the floor; behind it is the first descent, and
/// it is free. Without them the door only says who knows where the jaw is.
struct FaceDoorView: View {
    let isActive: Bool
    let isStarting: Bool
    /// The door has opened: the screen keeps it until the hero goes down.
    let onOpened: () -> Void
    let onDown: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private enum Half: String, CaseIterable, Identifiable {
        case left, right
        var id: String { rawValue }
    }

    private enum Moment: Equatable {
        case waiting, clacking, watching, sinking, open
    }

    @State private var moment: Moment = .waiting
    @State private var laid: Set<Half> = []
    @State private var drags: [Half: CGSize] = [:]
    /// On its way to its place.
    @State private var flying: Set<Half> = []
    @State private var isAsking = false
    @State private var shake = 0
    /// The jaw hangs open for a beat of its clack.
    @State private var isBiting = false

    private var store: FaceDoorStore { .shared }
    private var hero: Character? { appState.currentCharacter }
    private var stage: FaceDoorQuest.Stage? { store.stage(of: hero) }
    private var hasJaw: Bool { stage == .jawWhole || moment != .waiting || !laid.isEmpty }

    var body: some View {
        // Up to the edge of the glass: a painting cut off under the clock looks broken.
        ZStack(alignment: .topLeading) {
            scene.ignoresSafeArea(edges: .top)
            HubLogoButton()
                .padding(.horizontal, LayoutConstants.spaceSM)
                .frame(minHeight: LayoutConstants.touchMin)
        }
        .onAppear { AmbientManager.shared.setZone(.dungeon) }
        .onDisappear { AmbientManager.shared.setZone(.hub) }
    }

    private var scene: some View {
        GeometryReader { geo in
            let size = geo.size
            let gate = FaceDoorArt.gate(in: size)
            ZStack(alignment: .topLeading) {
                door(gate)
                    .frame(width: gate.width, height: gate.height)
                    .offset(x: gate.minX + (shake % 2 == 0 ? 0 : 2), y: gate.minY)
                if moment == .sinking, !reduceMotion, isActive {
                    FaceDoorDust(floor: CGPoint(x: size.width / 2, y: gate.minY + gate.height * 0.86), width: size.width * 0.76)
                        .allowsHitTesting(false)
                }
                words
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.bottom, LayoutConstants.spaceMD)
                    .frame(width: size.width, height: size.height, alignment: .bottom)
                if hasJaw, moment == .waiting {
                    ForEach(Half.allCases) { half in
                        if !laid.contains(half) { piece(half, gate: gate, size: size) }
                    }
                }
            }
        }
    }

    // MARK: The door

    private func door(_ gate: CGRect) -> some View {
        let isDown = moment == .sinking || moment == .open
        return ZStack(alignment: .topLeading) {
            Image("door-face-open")
                .resizable()
                .interpolation(.high)
            // The wall around the slab is the same in both paintings: only the slab moves.
            ZStack(alignment: .topLeading) {
                Image("door-face-shut")
                    .resizable()
                    .interpolation(.high)
                ForEach(Half.allCases) { half in
                    let spot = FaceDoorArt.jaw(half == .left, in: gate.size)
                    Image("jaw-\(half.rawValue)")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: spot.width, height: spot.height)
                        .offset(x: spot.minX, y: spot.minY + (isBiting ? gate.height * 0.018 : 0))
                        .opacity(laid.contains(half) ? 1 : 0)
                }
                eyes(gate.size)
            }
            // Cut out first, or the painting's own arch rides down with the slab.
            .clipShape(FaceDoorSlab())
            .offset(y: isDown ? gate.height * 0.7 : 0)
            .animation(.easeIn(duration: reduceMotion ? 0.4 : FaceDoorArt.sinks), value: isDown)
            .mask { FaceDoorSlab() }
        }
        .mask {
            LinearGradient(stops: [.init(color: .black, location: 0.88), .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityElement()
        .accessibilityLabel(moment == .open ? language("The door is open", "Дверь открыта")
                                            : language("A stone door with a face pressed into it", "Каменная дверь, на ней вдавлено лицо"))
    }

    private func eyes(_ size: CGSize) -> some View {
        let isLit = moment != .waiting && moment != .clacking
        return ForEach([0.413, 0.598], id: \.self) { (x: CGFloat) in
            Ellipse()
                .fill(EllipticalGradient(colors: [DarkFantasyTheme.goldBright, DarkFantasyTheme.btnOrangeBright, .clear],
                                         center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                .frame(width: size.width * 0.11, height: size.width * 0.075)
                .position(x: size.width * x, y: size.height * 0.478)
        }
        .opacity(isLit ? 1 : 0)
        .animation(.easeOut(duration: 0.7), value: isLit)
    }

    // MARK: Under the door

    @ViewBuilder private var words: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if let note {
                Text(note)
                    .font(DarkFantasyTheme.npcRemark)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .subtleShadow()
            }
            if moment == .open {
                QuestPlateButton(title: language("Down. The first descent is free", "Вниз. Первый спуск бесплатный"), action: onDown)
                    .disabled(isStarting)
                    .opacity(isStarting ? 0.6 : 1)
            } else if hasJaw {
                // Where the halves lie until they are laid in.
                Color.clear.frame(height: FaceDoorArt.tray)
            } else if stage == .taken || stage == .knotSlain {
                QuestPlateButton(title: language("To the cellar", "В погреб")) { swap(for: .tavernCellar) }
            } else if stage == .offered {
                QuestPlateButton(title: language("To the tavern", "В таверну")) { swap(for: .tavern) }
            }
        }
        .animation(.easeOut(duration: MotionConstants.fast), value: moment)
    }

    private var note: String? {
        switch moment {
        case .clacking: return language("The jaw has settled in", "Челюсть встала на место")
        case .watching: return language("It sees you", "Оно тебя видит")
        case .sinking, .open: return nil
        case .waiting: break
        }
        if hasJaw { return language("Lay the jaw in the door", "Вложи челюсть в дверь") }
        switch stage {
        case .taken: return language("It has no jaw. One half walks the cellar of the tavern.", "Челюсти нет. Одна половина бегает в погребе таверны.")
        case .knotSlain: return language("Half a jaw will not do. The other lies in the nest.", "Половины мало. Вторая лежит в гнезде.")
        default: return language("Something had a jaw here. Gretta in the tavern knows more.", "Здесь была челюсть. Гретта в таверне знает больше.")
        }
    }

    private func swap(for route: AppRoute) {
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        appState.mainPath.append(route)
    }

    // MARK: The halves

    private func piece(_ half: Half, gate: CGRect, size: CGSize) -> some View {
        let spot = FaceDoorArt.jaw(half == .left, in: gate.size).offsetBy(dx: gate.minX, dy: gate.minY)
        let home = CGPoint(x: size.width / 2 + (half == .left ? -70 : 70),
                           y: size.height - LayoutConstants.spaceMD - FaceDoorArt.tray / 2)
        let isFlying = flying.contains(half)
        let drag = drags[half] ?? .zero
        return Image("jaw-\(half.rawValue)")
            .resizable()
            .interpolation(.high)
            .frame(width: spot.width, height: spot.height)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 5)
            .contentShape(Rectangle())
            .position(x: isFlying ? spot.midX : home.x + drag.width, y: isFlying ? spot.midY : home.y + drag.height)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drags[half] = $0.translation }
                    .onEnded { end in
                        let moved = hypot(end.translation.width, end.translation.height)
                        let off = hypot(home.x + end.translation.width - spot.midX, home.y + end.translation.height - spot.midY)
                        // A tap lays it in too; let go far from the door, it goes back.
                        if moved < 8 || off < size.width * 0.22 {
                            lay(half)
                        } else {
                            withAnimation(.easeOut(duration: MotionConstants.fast)) { drags[half] = .zero }
                        }
                    }
            )
            .allowsHitTesting(!isFlying && !isAsking)
            .accessibilityElement()
            .accessibilityLabel(half == .left ? language("The left half of the jaw", "Левая половина челюсти")
                                              : language("The right half of the jaw", "Правая половина челюсти"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { lay(half) }
    }

    private func lay(_ half: Half) {
        guard !flying.contains(half), !laid.contains(half) else { return }
        withAnimation(.easeOut(duration: MotionConstants.fast)) { _ = flying.insert(half) }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MotionConstants.fast))
            laid.insert(half)
            SFXManager.shared.play(.boneCrunch)
            HapticManager.medium()
            if laid.count == Half.allCases.count { await open() }
        }
    }

    /// The server opens it; only then does it move. No answer: the halves fall out again.
    private func open() async {
        guard !isAsking else { return }
        isAsking = true
        defer { isAsking = false }
        guard await store.act(.open, for: hero) != nil else {
            withAnimation(.easeOut(duration: MotionConstants.fast)) {
                laid = []
                flying = []
                drags = [:]
            }
            appState.showToast(language("The jaw fell out", "Челюсть выпала"),
                               subtitle: language("No connection. Try again.", "Нет связи. Попробуй ещё раз."), type: .error)
            return
        }
        onOpened()
        moment = .clacking
        try? await Task.sleep(for: .milliseconds(350))
        SFXManager.shared.play(.teethClatter)
        for _ in 0..<4 {
            withAnimation(.linear(duration: 0.07)) { isBiting = !reduceMotion && !isBiting }
            HapticManager.light()
            try? await Task.sleep(for: .milliseconds(90))
        }
        try? await Task.sleep(for: .milliseconds(290))
        moment = .watching
        SFXManager.shared.play(.bossSealBurst)
        HapticManager.heavy()
        try? await Task.sleep(for: .milliseconds(1300))
        moment = .sinking
        SFXManager.shared.play(.rockCrumble)
        SFXManager.shared.play(.dungeonDoorOpen)
        for beat in 0..<Int((reduceMotion ? 0.4 : FaceDoorArt.sinks) / 0.1) {
            if !reduceMotion { shake += 1 }
            if beat % 6 == 0 { HapticManager.light() }
            try? await Task.sleep(for: .milliseconds(100))
        }
        shake = 0
        moment = .open
        SFXManager.shared.play(.dungeonUnlock)
        HapticManager.success()
    }
}

// MARK: - The painting

/// Measures of `door-face-shut` / `door-face-open`, as parts of the picture. The halves were cut
/// by `scripts/face_door_assets.py` and lie exactly here.
enum FaceDoorArt {
    static let aspect: CGFloat = 0.75
    /// Seconds the slab takes to go down.
    static let sinks = 3.4
    /// Room under the door for the halves of the jaw.
    static let tray: CGFloat = 130

    /// The door on a screen: as large as leaves the tray free; its sides may go past the edges.
    static func gate(in size: CGSize) -> CGRect {
        let height = max(260, min(size.width * 1.9, size.height - tray))
        let width = height * aspect
        return CGRect(x: (size.width - width) / 2, y: max(0, (size.height - tray - height) * 0.35), width: width, height: height)
    }

    static func jaw(_ isLeft: Bool, in size: CGSize) -> CGRect {
        isLeft ? CGRect(x: 0.34589 * size.width, y: 0.56849 * size.height, width: 0.16952 * size.width, height: 0.18408 * size.height)
               : CGRect(x: 0.50114 * size.width, y: 0.56892 * size.height, width: 0.1621 * size.width, height: 0.18365 * size.height)
    }
}

/// The outline of the slab under its arch.
private struct FaceDoorSlab: Shape {
    private static let corners: [(CGFloat, CGFloat)] = [
        (0.208, 0.876), (0.208, 0.42), (0.226, 0.335), (0.275, 0.268), (0.355, 0.216), (0.455, 0.191),
        (0.57, 0.191), (0.665, 0.216), (0.75, 0.268), (0.803, 0.335), (0.818, 0.42), (0.818, 0.876),
    ]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines(Self.corners.map { CGPoint(x: rect.minX + $0.0 * rect.width, y: rect.minY + $0.1 * rect.height) })
        path.closeSubpath()
        return path
    }
}

/// Dust along the foot of the slab while it goes down.
private struct FaceDoorDust: View {
    let floor: CGPoint
    let width: CGFloat
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            Canvas { context, _ in
                for index in 0..<48 {
                    // Each puff has its own birth, place and drift, the same every time.
                    let seed = Double((index * 73) % 97) / 97
                    let age = t - Double(index) * 0.07
                    guard age > 0, age < 1.6 else { continue }
                    let part = age / 1.6
                    let radius = CGFloat(12 + part * 34)
                    let x = floor.x + (CGFloat(seed) - 0.5) * width + CGFloat(part * (seed - 0.5) * 40)
                    let y = floor.y - CGFloat(part * 26)
                    // Soft to nothing at the rim: a flat disc reads as a dot, not as dust.
                    let dust = DarkFantasyTheme.worldInkClosed
                    context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                                 with: .radialGradient(Gradient(colors: [dust.opacity(0.3 * (1 - part)), dust.opacity(0)]),
                                                       center: CGPoint(x: x, y: y), startRadius: 0, endRadius: radius))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
