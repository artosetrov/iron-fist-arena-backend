import SwiftUI
import UIKit

// MARK: - Stage

/// The mine on screen: the picture's clock and fingers on one side, the tags
/// and panels of `GoldMineDetailView` on the other.
@MainActor @Observable
final class MineStage {
    enum Panel: Equatable { case tunnel(Int), vault, find(String) }

    /// The panel under the picture.
    private(set) var panel: Panel?
    private(set) var found = MineFind.found
    /// Where the tags hang, on the screen: tunnels in order, then the vault.
    private(set) var tags: [CGPoint] = []
    private(set) var showsTags = false
    /// Where the cage stands: coins fly from here.
    private(set) var cage: CGPoint = .zero
    private(set) var isBusy = false
    private(set) var isReady = false
    private(set) var isBroken = false

    @ObservationIgnored let scene = MineScene()
    @ObservationIgnored fileprivate var renderer: MineRenderer?
    @ObservationIgnored var onForeman: () -> Void = {}
    /// The cage is up with this cart: time to be paid.
    @ObservationIgnored var onArrived: (Int) -> Void = { _ in }
    @ObservationIgnored var onHaulEnded: () -> Void = {}
    @ObservationIgnored private var tunnelCount = 0

    init() {
        scene.found = found
        scene.onEvent = { [weak self] event in self?.handle(event) }
    }

    func open() async {
        guard renderer == nil, !isBroken else { return }
        renderer = await MineRenderer.load()
        isReady = renderer != nil
        isBroken = renderer == nil
        guard isReady else { return }
        try? await Task.sleep(for: .milliseconds(700))
        if panel == nil { scene.arrive() }
    }

    func reopen() async {
        isBroken = false
        await open()
    }

    func set(_ tunnels: [MineScene.Tunnel]) {
        tunnelCount = tunnels.count
        scene.set(tunnels)
    }

    // MARK: Panels

    func show(_ next: Panel) {
        guard !isBusy else { return }
        panel = next
        switch next {
        case .tunnel(let index): scene.look(at: MineMap.box(of: index))
        case .vault: scene.look(at: MineMap.vault)
        case .find(let id):
            guard let find = MineFind.all.first(where: { $0.id == id }) else { return }
            scene.look(at: find)
            if !found.contains(id) {
                MineFind.mark(id)
                found.insert(id)
                scene.found = found
                SFXManager.shared.play(.rockCrumble, level: 0.6)
                HapticManager.medium()
                return
            }
        }
        SFXManager.shared.play(.uiTap)
    }

    func close() {
        guard panel != nil else { return }
        panel = nil
        scene.rest()
    }

    /// Leads to something not found yet; all found, to the next story.
    func pointToFind() {
        let known = MineFind.all.filter { scene.canSee($0) }
        guard let find = known.first(where: { !found.contains($0.id) }) ?? known.randomElement() else { return }
        if UIAccessibility.isVoiceOverRunning || found.contains(find.id) {
            show(.find(find.id))
        } else {
            panel = nil
            scene.rest(at: find.point)
        }
    }

    // MARK: Carts

    func haul(_ tunnels: [Int]) {
        guard !isBusy, !tunnels.isEmpty else { return }
        panel = nil
        isBusy = true
        scene.startHaul(tunnels)
    }

    func showSending(_ index: Int) {
        panel = nil
        guard !scene.isStill else { return scene.rest() }
        scene.showSending(index)
    }

    private func handle(_ event: MineScene.Event) {
        switch event {
        case .arrived(let index): onArrived(index)
        case .haulEnded:
            isBusy = false
            onHaulEnded()
        case .gateFell:
            // Opened from the panel, the panel stays; otherwise back to the whole mine.
            if panel == nil { scene.rest() }
        case .sound(let sound, let level): SFXManager.shared.play(sound, level: level)
        case .thud: HapticManager.medium()
        }
    }

    // MARK: From the canvas

    fileprivate func tapped(_ point: CGPoint) {
        if scene.isHauling { return scene.skipHaul() }
        switch scene.hit(at: point) {
        case .tunnel(let index): show(.tunnel(index))
        case .vault: show(.vault)
        case .find(let id): show(.find(id))
        case .foreman:
            close()
            onForeman()
        case nil: close()
        }
    }

    /// A drag takes the camera away from what it stood at.
    fileprivate func dragBegan() {
        panel = nil
        scene.beginDrag()
    }

    /// SwiftUI hears only of what has moved.
    fileprivate func publish() {
        let isShown = isReady && scene.showsTags
        if showsTags != isShown { showsTags = isShown }
        if isShown {
            var next = (0..<tunnelCount).map { scene.screen(of: MineMap.tag(of: $0)) }
            next.append(scene.screen(of: MineMap.vaultTag))
            let hasMoved = next.count != tags.count || zip(next, tags).contains { abs($0.x - $1.x) + abs($0.y - $1.y) > 0.4 }
            if hasMoved { tags = next }
        }
        let at = scene.screen(of: CGPoint(x: MineMap.shaft, y: MineMap.top - 60))
        if abs(at.x - cage.x) + abs(at.y - cage.y) > 4 { cage = at }
    }
}

// MARK: - Canvas

struct MineCanvasView: UIViewRepresentable {
    let stage: MineStage
    /// A screen lies over the mine: nothing moves under it.
    let isPaused: Bool

    func makeUIView(context: Context) -> MineCanvas { MineCanvas(stage: stage) }

    func updateUIView(_ canvas: MineCanvas, context: Context) { canvas.isPaused = isPaused }
}

/// The mine's layer, its clock and the fingers on it.
final class MineCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    private let stage: MineStage
    private var link: CADisplayLink?
    private var lastTick: CFTimeInterval?
    var isPaused = false {
        didSet {
            guard isPaused != oldValue else { return }
            lastTick = nil
            link?.isPaused = isPaused
        }
    }

    init(stage: MineStage) {
        self.stage = stage
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        isAccessibilityElement = false
        backgroundColor = UIColor(DarkFantasyTheme.bgAbyss)
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = true
        metalLayer.contentsScale = MineRenderer.pixelsPerPoint
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        lastTick = nil
        guard window != nil else { return }
        // The run loop holds the link and the link holds its target: leaving
        // the window is what breaks the ring.
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        link.isPaused = isPaused
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        let step = min(0.05, max(0, link.timestamp - (lastTick ?? link.timestamp)))
        lastTick = link.timestamp
        guard bounds.width > 0, let renderer = stage.renderer else { return }
        let scene = stage.scene
        scene.isStill = UIAccessibility.isReduceMotionEnabled
        scene.resize(bounds.size)
        scene.step(step)
        stage.publish()

        // Fires and drops run well at 30; the finger and the flight get 60.
        let rate: Float = scene.isMoving ? GraphicsLoad.frameRate : 30
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: max(30, rate), preferred: rate)
        }
        let scale = MineRenderer.pixelsPerPoint
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        metalLayer.device = renderer.device
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        let lamps = scene.lamps()
        renderer.draw(scene.uniforms(lamps: lamps.count), lamps: lamps, quads: scene.quads(), in: metalLayer)
    }

    // MARK: Fingers

    private var fingers: [UITouch] = []
    private var travelled: CGFloat = 0
    private var began: TimeInterval = 0
    private var lastMove: TimeInterval = 0
    private var isDragging = false
    private var wasPinch = false

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if fingers.isEmpty {
            travelled = 0
            isDragging = false
            wasPinch = false
            began = event?.timestamp ?? 0
            lastMove = began
        }
        fingers.append(contentsOf: touches)
        if fingers.count > 1 { wasPinch = true }
        if let first = fingers.first, !stage.scene.isHauling { stage.scene.light(at: first.location(in: self)) }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !stage.scene.isHauling, let first = fingers.first else { return }
        let point = first.location(in: self), old = first.previousLocation(in: self)
        stage.scene.light(at: point)
        if fingers.count > 1 {
            let second = fingers[1]
            let other = second.location(in: self), otherOld = second.previousLocation(in: self)
            let now = hypot(point.x - other.x, point.y - other.y)
            let before = hypot(old.x - otherOld.x, old.y - otherOld.y)
            if !isDragging {
                isDragging = true
                stage.dragBegan()
            }
            let shift = CGSize(width: (point.x + other.x - old.x - otherOld.x) / 2, height: (point.y + other.y - old.y - otherOld.y) / 2)
            stage.scene.pinch(by: Double(now / max(before, 1)), moving: shift)
            return
        }
        let step = CGSize(width: point.x - old.x, height: point.y - old.y)
        travelled += abs(step.width) + abs(step.height)
        guard travelled > 9 else { return }
        if !isDragging {
            isDragging = true
            stage.dragBegan()
        }
        let time = event?.timestamp ?? 0
        stage.scene.drag(by: step, seconds: max(0.004, time - lastMove))
        lastMove = time
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches, at: event?.timestamp ?? 0, isTap: true) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches, at: event?.timestamp ?? 0, isTap: false) }

    private func lift(_ touches: Set<UITouch>, at time: TimeInterval, isTap: Bool) {
        let point = touches.first?.location(in: self)
        fingers.removeAll { touches.contains($0) }
        guard fingers.isEmpty else { return }
        stage.scene.release()
        if isDragging {
            stage.scene.endDrag(isMoving: !wasPinch && time - lastMove < 0.08)
        } else if isTap, !wasPinch, time - began < 0.45, let point {
            stage.tapped(point)
        }
    }
}
