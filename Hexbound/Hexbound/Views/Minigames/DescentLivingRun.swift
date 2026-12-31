import SwiftUI

/// A living room of the Descent, full screen: the scene under the finger, the
/// HUD and the guardian's hunger on top, one line of story and the room's own
/// gesture at the bottom. The rules, the rolls and the numbers are the server's
/// (`DescentScene`).
struct DescentLivingRun: View {
    @Bindable var vm: DescentViewModel
    let scene: DescentScene
    let snapshot: DescentSnapshot
    let isActive: Bool

    @State private var isTouching = false

    // Explicit init: the `@State private` would make the memberwise one private.
    init(vm: DescentViewModel, scene: DescentScene, snapshot: DescentSnapshot, isActive: Bool) {
        _vm = Bindable(wrappedValue: vm)
        self.scene = scene
        self.snapshot = snapshot
        self.isActive = isActive
    }

    private var isRunning: Bool { isActive && !vm.showMap && !vm.showBag }

    var body: some View {
        ZStack {
            stage
            if scene.kind == .fork, scene.isLit, scene.grip == 0 { doorTags }
            VStack(spacing: 0) {
                DescentHUD(
                    snapshot: snapshot,
                    canDrink: vm.canDrink,
                    onMap: { vm.showMap = true; SFXManager.shared.play(.scrollUnfurl) },
                    onBag: { vm.showBag = true; SFXManager.shared.play(.uiOpen) },
                    onDrink: { vm.perform(.drink) }
                )
                if let living = snapshot.living {
                    DescentHunger(living: living, name: snapshot.guardianName)
                }
                Spacer(minLength: 0)
                    .allowsHitTesting(false)
                if scene.isLit { foot }
            }
        }
        .onAppear {
            scene.act = { [weak vm] action, seconds in vm?.perform(action, landing: seconds) }
            scene.onAim = { [weak vm] id in vm?.selectedNodeId = id }
        }
        .onChange(of: snapshot, initial: true) { _, new in scene.show(new) }
        .onChange(of: vm.isBusy) { _, busy in
            // Answered or failed: a snapshot that did not change means failed.
            if !busy { scene.recover() }
        }
        .onChange(of: vm.shakeToken) { _, _ in scene.engine.shake = max(scene.engine.shake, 10) }
    }

    // MARK: The scene

    private var stage: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss
            DescentSceneView(scene: scene, isActive: isRunning)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { scene.engine.resize($0) }
                .accessibilityHidden(true)
            LinearGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), DarkFantasyTheme.bgAbyss.opacity(0)],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: 170)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            DescentFloatersLayer(floaters: vm.floaters)
                .allowsHitTesting(false)
            DescentCoinRain(token: vm.coinRainToken, count: vm.coinRainCount)
                .allowsHitTesting(false)
            if let banner = vm.banner {
                DescentBanner(text: banner)
                    .allowsHitTesting(false)
            }
            Color.clear
                .contentShape(Rectangle())
                .gesture(touch)
                .accessibilityHidden(true)
        }
        .ignoresSafeArea()
    }

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                if isTouching {
                    scene.touchMoved(value.location)
                } else {
                    isTouching = true
                    scene.touchBegan(value.startLocation)
                }
            }
            .onEnded { _ in
                isTouching = false
                scene.touchEnded()
            }
    }

    /// The price and the prize, under each door.
    private var doorTags: some View {
        ZStack {
            Color.clear
            ForEach(snapshot.fork?.options ?? []) { option in
                if let frame = scene.doorFrame(option.id) {
                    VStack(spacing: 0) {
                        Text(option.door?.cost ?? tr("Darkness", "Темнота"))
                            .foregroundStyle(option.door == nil ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.textDanger)
                        if let gain = option.door?.gain {
                            Text(gain).foregroundStyle(DarkFantasyTheme.textSuccess)
                        }
                    }
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                    .frame(width: tagWidth)
                    .opacity(scene.aimed == nil || scene.aimed == option.id ? 1 : 0.6)
                    .position(x: frame.midX, y: frame.maxY + 34)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var tagWidth: CGFloat { (snapshot.fork?.options.count ?? 1) > 2 ? 116 : 160 }

    // MARK: The foot of the screen

    private var foot: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            line
            controls
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, 40)
        .padding(.bottom, LayoutConstants.spaceSM)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.8), location: 0.35),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.95), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var line: some View {
        if let text = scene.whisper ?? story, !text.isEmpty {
            DescentTale(text: text, base: DarkFantasyTheme.worldInk, centered: true)
        }
    }

    private var aimedOption: DescentForkOption? {
        snapshot.fork?.options.first { $0.id == scene.aimed }
    }

    private var story: String? {
        switch scene.kind {
        case .fork: return aimedOption?.cue ?? snapshot.tale
        case .belly:
            guard let pick = snapshot.relicChoice, !pick.choices.isEmpty else { return snapshot.tale }
            return (pick.picks ?? 1) > 1
                ? tr("Greed pays. It swallowed so much, you may tear out two.", "Жадность платит. Оно столько проглотило, что можешь вырвать два.")
                : tr("Everything it ever ate is still in here.", "Всё, что оно когда-либо съело, до сих пор здесь.")
        default: return snapshot.tale
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch scene.kind {
        case .fork: forkControls
        case .altar: altarControls
        case .hole: holeControls
        case .troll: trollControls
        case .chest: chestControls
        case .belly: bellyControls
        case nil: EmptyView()
        }
    }

    // MARK: Doors

    @ViewBuilder
    private var forkControls: some View {
        if let option = aimedOption {
            Text(option.door?.name ?? tr("Darkness", "Темнота"))
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            if option.known {
                note(tr("Hold the door to walk in", "Держи дверь, чтобы войти"))
            } else {
                note(tr("Hold to walk in blind, or see first", "Держи, чтобы войти вслепую, или сперва посмотри"))
                Button(tr("Light a torch · \(snapshot.hero.torches)", "Зажечь факел · \(snapshot.hero.torches)")) { vm.perform(.torch(nodeId: option.id)) }
                    .buttonStyle(.secondary)
                    .disabled(snapshot.hero.torches == 0 || vm.isBusy)
            }
        } else {
            note(tr("Bring the torch closer to a door", "Поднеси факел ближе к двери"))
        }
        DescentGrip(fraction: scene.grip)
    }

    private func note(_ text: String) -> some View {
        Text(LocalizedStringKey(text))
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.worldInkClosed)
            .multilineTextAlignment(.center)
    }

    // MARK: Altar, hole, troll

    private func choice(_ i: Int) -> DescentEventChoice? { snapshot.event?.choices.first { $0.i == i } }

    @ViewBuilder
    private func hint(_ i: Int) -> some View {
        if let c = choice(i) {
            Text(DescentText.attributed(c.disabledReason ?? c.hint, base: DarkFantasyTheme.worldInk))
                .font(DarkFantasyTheme.body)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private var altarControls: some View {
        if let event = snapshot.event, let dare = event.dare {
            DescentMarks(step: dare.step, grip: scene.grip, icons: ["rush2-icon-goldpouch", "rush2-icon-potion", "rush2-relic-bloodstone"])
            hint(0)
            DescentHoldButton(title: tr("Hold to bleed", "Держи, чтобы пустить кровь"), isOn: choice(0)?.disabledReason == nil) { scene.isHolding = $0 }
            stopButton(dare.step > 0 ? tr("Enough", "Хватит") : tr("Walk away", "Уйти"))
        } else {
            taken(snapshot.event?.loot)
        }
    }

    @ViewBuilder
    private var holeControls: some View {
        if let event = snapshot.event, let dare = event.dare {
            pile(dare.pile, tr("in your fist", "в кулаке"))
            hint(0)
            Button(dare.step == 0 ? tr("Reach in", "Сунуть руку") : tr("Reach deeper", "Сунуть глубже")) { scene.reach() }
                .buttonStyle(.primary)
                .disabled(vm.isBusy)
            stopButton(dare.step > 0 ? tr("Pull out", "Вытащить") : tr("Leave it", "Оставить"))
        } else {
            taken(snapshot.event?.loot)
        }
    }

    @ViewBuilder
    private var trollControls: some View {
        if let event = snapshot.event, let dare = event.dare {
            pile(dare.pile, tr("in your arms", "в руках"))
            DescentGrip(fraction: scene.grip)
            // Stays pressable while he listens: letting go in time is the game.
            DescentHoldButton(title: dare.stir ? tr("Let go", "Отпустить") : tr("Hold to grab", "Держи, чтобы хватать"), isOn: true) { scene.isHolding = $0 }
            stopButton(tr("Slip away", "Улизнуть"))
        } else {
            taken(snapshot.event?.loot)
        }
    }

    @ViewBuilder
    private func pile(_ gold: Int, _ place: String) -> some View {
        if gold > 0 {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text("\(gold)")
                    .font(DarkFantasyTheme.numeralHuge)
                    .foregroundStyle(DarkFantasyTheme.textGold)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(place)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
            }
            .animation(.easeOut(duration: MotionConstants.fast), value: gold)
        }
    }

    private func stopButton(_ title: String) -> some View {
        Button(title) { vm.perform(.choose(1)) }
            .buttonStyle(.secondary)
            .disabled(vm.isBusy && vm.pendingAction != .choose(1))
    }

    /// What came of it, and the way on: the gold goes into the bag here.
    @ViewBuilder
    private func taken(_ loot: [DescentLoot]?) -> some View {
        let loot = loot ?? []
        if !loot.isEmpty { DescentLootSummary(loot: loot, bag: snapshot.bag.gold, countDelay: 0.2) }
        Button(loot.isEmpty ? tr("Walk on", "Идти дальше") : tr("Take it", "Забрать")) { vm.perform(loot.isEmpty ? .proceed : .takeLoot) }
            .buttonStyle(.primary)
            .disabled(vm.isBusy && vm.pendingAction != .takeLoot && vm.pendingAction != .proceed)
    }

    // MARK: Chest

    @ViewBuilder
    private var chestControls: some View {
        if let chest = snapshot.chest {
            if chest.opened {
                taken(chest.loot)
            } else {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Button(tr("Open it", "Открыть")) { vm.perform(.openChest) }
                        .buttonStyle(.primary)
                    Button(tr("Hit it first", "Сначала ударить")) { vm.perform(.hitChest) }
                        .buttonStyle(.danger)
                }
                .disabled(vm.isBusy)
                note(tr("Hit a mimic: gold ×3. Hit a box: half of it is lost.", "Ударил мимика: золото ×3. Ударил ящик: половина пропала."))
                HStack(spacing: LayoutConstants.spaceSM) {
                    if !chest.inspected {
                        Button(tr("Look · 1 torch", "Посмотреть · 1 факел")) { vm.perform(.inspect) }
                            .buttonStyle(.secondary)
                            .disabled(vm.isBusy || snapshot.hero.torches == 0)
                    }
                    Button(tr("Leave it be", "Не трогать")) { vm.perform(.leave) }
                        .buttonStyle(.secondary)
                        .disabled(vm.isBusy)
                }
            }
        }
    }

    // MARK: Belly

    @ViewBuilder
    private var bellyControls: some View {
        if let pick = snapshot.relicChoice {
            if let relic = pick.choices.first(where: { $0.key == scene.held }) {
                Text(relic.name.tr)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                note(relic.desc)
                DescentGrip(fraction: scene.grip)
            } else if !pick.choices.isEmpty {
                // Every name is readable before the hand goes in.
                ForEach(pick.choices) { relic in
                    Text(DescentText.attributed("**\(relic.name)** · \(relic.desc)", base: DarkFantasyTheme.worldInkClosed))
                        .font(DarkFantasyTheme.body)
                        .multilineTextAlignment(.center)
                }
                note(tr("Hold one to tear it out", "Держи один, чтобы вырвать"))
            }
            if pick.choices.isEmpty {
                Button(tr("Take the spoils", "Забрать добычу")) { vm.perform(.takeRelic(nil)) }
                    .buttonStyle(.primary)
                    .disabled(vm.isBusy)
            }
            if !pick.loot.isEmpty { note(tr("Also yours: \(Self.names(pick.loot))", "Тоже твоё: \(Self.names(pick.loot))")) }
        }
    }

    private static func names(_ loot: [DescentLoot]) -> String {
        loot.map { l in
            switch l.kind {
            case "gold": tr("\(l.amount) gold", "\(l.amount) золота")
            case "xp": tr("\(l.amount) XP", "\(l.amount) опыта")
            case "potion": tr("a potion", "зелье")
            case "torch": tr("a torch", "факел")
            case "relic": l.relic?.name ?? tr("a relic", "реликвия")
            default: l.item?.name ?? tr("an item", "вещь")
            }
        }.joined(separator: ", ")
    }
}

// MARK: - Pieces

/// How well greed has fed the guardian: five teeth, and what they mean.
struct DescentHunger: View {
    let living: DescentLiving
    let name: String

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(living.hunger == 0 ? tr("The guardian is starving", "Страж голоден") : tr("The guardian is fed", "Страж сыт"))
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(living.hunger == 0 ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.textDanger)
            ForEach(0..<living.maxHunger, id: \.self) { i in
                DescentTooth()
                    .fill(i < living.hunger ? DarkFantasyTheme.danger : DarkFantasyTheme.bgAbyss.opacity(0.6))
                    .overlay(DescentTooth().stroke(i < living.hunger ? DarkFantasyTheme.worldInk : DarkFantasyTheme.borderMedium, lineWidth: 1))
                    .frame(width: 11, height: 16)
            }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
        .animation(.easeOut(duration: MotionConstants.normal), value: living.hunger)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) is fed \(living.hunger) of \(living.maxHunger). Each makes it 10 percent tougher.")
    }
}

private struct DescentTooth: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.minX, y: r.midY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.maxX, y: r.midY))
        p.closeSubpath()
        return p
    }
}

/// The hold under way. Keeps its height, so nothing jumps when a finger lands.
struct DescentGrip: View {
    let fraction: Double

    var body: some View {
        ForgedProgressBar(fraction: fraction, height: 14, tint: DarkFantasyTheme.danger)
            .frame(maxWidth: 220)
            .opacity(fraction > 0 ? 1 : 0)
            .accessibilityHidden(true)
    }
}

/// The altar's three marks and the blood running toward the next one.
struct DescentMarks: View {
    let step: Int
    let grip: Double
    let icons: [String]

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            HStack(spacing: 0) {
                ForEach(Array(icons.enumerated()), id: \.offset) { i, icon in
                    Image(icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 26, height: 26)
                        .opacity(i < step ? 1 : 0.45)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            ForgedProgressBar(fraction: (Double(step) + grip) / Double(max(1, icons.count)), height: 18, tint: DarkFantasyTheme.danger)
        }
        .accessibilityHidden(true)
    }
}

/// A crimson plate that works while it is held down.
struct DescentHoldButton: View {
    let title: String
    let isOn: Bool
    let onHold: (Bool) -> Void

    @GestureState private var isDown = false

    // Explicit init: the `@GestureState private` would make the memberwise one private.
    init(title: String, isOn: Bool, onHold: @escaping (Bool) -> Void) {
        self.title = title
        self.isOn = isOn
        self.onHold = onHold
    }

    var body: some View {
        Text(title)
            .font(DarkFantasyTheme.cardTitle)
            .foregroundStyle(isOn ? DarkFantasyTheme.worldInk : DarkFantasyTheme.textDisabled)
            .frame(maxWidth: .infinity, minHeight: LayoutConstants.buttonHeightLG)
            .background(ForgedPlate(family: .crimson, state: !isOn ? .disabled : isDown ? .pressed : .normal))
            .contentShape(Rectangle())
            // `@GestureState` lets go by itself when a call or an alert takes the touch.
            .gesture(DragGesture(minimumDistance: 0).updating($isDown) { _, down, _ in down = true })
            .onChange(of: isDown) { _, down in
                if down { HapticManager.selection() }
                onHold(down && isOn)
            }
            .onChange(of: isOn) { _, on in if !on { onHold(false) } }
            .onDisappear { onHold(false) }
            .accessibilityAddTraits(.isButton)
    }
}

/// Down the shaft to the second depth: the walls rush up, something blinks below. A tap skips it.
struct DescentFall: View {
    let onLanded: () -> Void

    @State private var started = Date.now
    @State private var isDone = false

    // Explicit init: the `@State private` vars would make the memberwise one private.
    init(onLanded: @escaping () -> Void) { self.onLanded = onLanded }

    private static let seconds: Double = 3.4
    /// The painting repeats itself at this zoom: ring falls onto ring.
    private static let ring: Double = 2.9

    var body: some View {
        TimelineView(.animation(paused: isDone)) { context in
            GeometryReader { geo in
                let t = context.date.timeIntervalSince(started)
                let way = 0.35 * t + 0.25 * t * t
                let f = way.truncatingRemainder(dividingBy: 1)
                let turn = Angle.radians(sin(way * 0.6) * 0.35)
                ZStack {
                    DarkFantasyTheme.bgAbyss
                    ring(geo.size, zoom: 1.5 * pow(Self.ring, f), turn: turn)
                    ring(geo.size, zoom: 1.5 * pow(Self.ring, f - 1), turn: turn)
                        .opacity(min(1, max(0, (f - 0.72) / 0.28)))
                    eye(t)
                    DescentVignette(strength: 0.95)
                    DarkFantasyTheme.bgAbyss
                        .opacity(max(1 - t / 0.35, (t - Self.seconds + 0.25) / 0.25))
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: land)
        .accessibilityHidden(true)
        .task {
            SFXManager.shared.play(.rockCrumble)
            SFXManager.shared.play(.swingWhoosh)
            HapticManager.heavy()
            try? await Task.sleep(for: .seconds(Self.seconds))
            guard !Task.isCancelled, !isDone else { return }
            SFXManager.shared.play(.bodyThud)
            HapticManager.heavy()
            land()
        }
    }

    private func land() {
        guard !isDone else { return }
        isDone = true
        onLanded()
    }

    private func ring(_ size: CGSize, zoom: Double, turn: Angle) -> some View {
        Image("lair-room-shaft")
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .brightness(-0.18)
            // A camera falling down a painting, not a control.
            .scaleEffect(zoom)
            .rotationEffect(turn)
    }

    /// Something below blinks. Once.
    private func eye(_ t: Double) -> some View {
        let open = min(1, max(0, (t - 2.1) / 0.3)) * (t > 2.75 && t < 2.87 ? 0.1 : 1)
        return ZStack {
            Ellipse().fill(DarkFantasyTheme.worldInk)
            Ellipse().fill(DarkFantasyTheme.bgAbyss).frame(width: 20, height: 36 * open)
        }
        .frame(width: 84, height: 84 * open)
        .shadow(color: DarkFantasyTheme.rarityEpic, radius: 26)
        .opacity(open > 0 ? 1 : 0)
    }
}
