import Metal
import QuartzCore
import SwiftUI
import UIKit

// MARK: - Stage

/// The map of the world on screen: whether it is open, where its camera is, and its
/// clock. The city and the open world each own one and lay `WorldAtlasView` under
/// their header and circles, so those never move.
@MainActor @Observable
final class AtlasStage {
    enum Phase: Equatable {
        case closed
        /// The camera is on its way; nothing can be tapped.
        case flying
        /// The whole world, its plates and the hero.
        case home
        /// Close to a land with no road, its card up.
        case close(AtlasLand)
    }

    private(set) var phase = Phase.closed
    /// The painting is up, or being read.
    private(set) var isOpen = false
    /// The pictures are on the GPU: the map may be seen.
    private(set) var isReady = false
    /// Going down into a land: the screen goes dark.
    private(set) var isDark = false
    /// 0 = the hero stands at the city, 1 = in the open world.
    var step: CGFloat = 0
    var layout = AtlasLayout() {
        didSet { if layout != oldValue { settle() } }
    }

    @ObservationIgnored var isStill = false
    @ObservationIgnored private var here = HeroPlace.city
    @ObservationIgnored private var scene = AtlasScene()
    @ObservationIgnored private var renderer: AtlasRenderer?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private weak var canvas: AtlasCanvas?
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var lastTick: CFTimeInterval?
    @ObservationIgnored private var needsFrame = true

    var land: AtlasLand? {
        if case .close(let land) = phase { return land }
        return nil
    }

    // MARK: Open and shut

    /// Up from the land the hero is in to the whole world.
    func open(from place: HeroPlace) {
        guard !isOpen else { return }
        here = place
        step = place == .city ? 0 : 1
        isOpen = true
        isDark = false
        phase = .flying
        loading = Task { @MainActor in
            if renderer == nil { renderer = await AtlasRenderer.load() }
            guard isOpen, !Task.isCancelled else { return }
            guard renderer != nil else { return shut() }
            // The header and the circles are measured by now.
            for _ in 0..<20 where !layout.isReady { try? await Task.sleep(for: .milliseconds(16)) }
            guard isOpen, !Task.isCancelled else { return }
            scene.camera = layout.inside(AtlasLand(place))
            needsFrame = true
            isReady = true
            SFXManager.shared.play(.scrollUnfurl)
            fly(to: layout.home, seconds: 1.7) { [weak self] in
                self?.phase = .home
                self?.squeeze()
            }
        }
    }

    /// Down into a land; `then` runs in the dark.
    func dive(into place: HeroPlace, then: @escaping () -> Void) {
        guard phase == .home || land != nil else { return }
        phase = .flying
        fly(to: layout.inside(AtlasLand(place)), seconds: 0.85, then: nil)
        withAnimation(.easeIn(duration: MotionConstants.fast).delay(isStill ? 0 : 0.35)) { isDark = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MotionConstants.fast + (isStill ? 0 : 0.35)))
            then()
            shut()
        }
    }

    /// Gone at once, the pictures given back.
    func shut() {
        loading?.cancel()
        loading = nil
        flight = nil
        gripStart = nil
        nextGrip = nil
        isOpen = false
        isReady = false
        phase = .closed
        renderer = nil
        withAnimation(.easeOut(duration: MotionConstants.normal)) { isDark = false }
    }

    func approach(_ land: AtlasLand) {
        guard phase == .home else { return }
        phase = .close(land)
        fly(to: layout.close(to: land), seconds: 0.7, then: nil)
        if land == .hand || land == .scream { squeeze() }
    }

    func stepBack() {
        guard land != nil else { return }
        phase = .flying
        fly(to: layout.home, seconds: 0.6) { [weak self] in self?.phase = .home }
    }

    /// He walks the road to the other land, then the camera goes down there.
    func walk(to place: HeroPlace, then: @escaping () -> Void) {
        guard phase == .home else { return }
        let end: CGFloat = place == .city ? 0 : 1
        guard !isStill, step != end else { return dive(into: place, then: then) }
        phase = .flying
        let seconds = 1.15
        withAnimation(.linear(duration: seconds)) { step = end }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard isOpen else { return }
            phase = .home
            dive(into: place, then: then)
        }
    }

    /// The finger leans the lands.
    func lean(by move: CGSize) {
        guard !isStill else { return }
        push.x = min(max(push.x + move.width * 0.02, -1.6), 1.6)
        push.y = min(max(push.y + move.height * 0.02, -1.6), 1.6)
        isLeaning = true
        lastTouch = CACurrentMediaTime()
    }
    func letGo() { isLeaning = false }

    func map(_ point: CGPoint) -> CGPoint { layout.map(point, by: scene.camera) }

    // MARK: Moves

    private struct Flight {
        let from: AtlasCamera
        let to: AtlasCamera
        let start: CFTimeInterval
        let seconds: Double
        let then: (() -> Void)?
    }

    @ObservationIgnored private var flight: Flight?
    @ObservationIgnored private var push = CGPoint.zero
    @ObservationIgnored private var isLeaning = false
    @ObservationIgnored private var lastTouch: CFTimeInterval = 0
    @ObservationIgnored private var gripStart: CFTimeInterval?
    @ObservationIgnored private var nextGrip: CFTimeInterval?
    @ObservationIgnored private var nextFlash: CFTimeInterval = 0

    private func fly(to camera: AtlasCamera, seconds: Double, then: (() -> Void)?) {
        guard !isStill, seconds > 0 else {
            flight = nil
            scene.camera = camera
            needsFrame = true
            then?()
            return
        }
        flight = Flight(from: scene.camera, to: camera, start: CACurrentMediaTime(), seconds: seconds, then: then)
    }

    /// The phone was turned over in the hand, or the header has grown: stand where one should.
    private func settle() {
        guard isReady, flight == nil else { return }
        switch phase {
        case .home: scene.camera = layout.home
        case .close(let land): scene.camera = layout.close(to: land)
        case .closed, .flying: return
        }
        needsFrame = true
    }

    /// The hand squeezes the hide, and he screams.
    private func squeeze() {
        guard !isStill else { return }
        gripStart = CACurrentMediaTime()
        nextGrip = nil
    }

    private func advance(now: CFTimeInterval) {
        guard let flight else { return }
        let k = min(1, (now - flight.start) / flight.seconds)
        let ease = k < 0.5 ? 4 * k * k * k : 1 - pow(-2 * k + 2, 3) / 2
        let a = flight.from, b = flight.to
        // Even by eye: the zoom goes by ratio, and the middle keeps pace with it.
        let near = Double(a.zoom), far = Double(b.zoom)
        let zoom = exp(log(near) + (log(far) - log(near)) * ease)
        let share = CGFloat(abs(far - near) < 0.01 ? ease : (1 / zoom - 1 / near) / (1 / far - 1 / near))
        let center = CGPoint(x: a.center.x + (b.center.x - a.center.x) * share,
                             y: a.center.y + (b.center.y - a.center.y) * share)
        scene.camera = AtlasCamera(center: center, zoom: CGFloat(zoom))
        if k >= 1 {
            self.flight = nil
            flight.then?()
        }
    }

    private func breathe(now: CFTimeInterval, step: Double) {
        if let start = gripStart {
            let k = (now - start) / 1.7
            scene.grip = k >= 1 ? 0 : sin(min(1, k * 2.4) * 1.57) * (1 - max(0, k * 1.7 - 0.7))
            if k >= 1 {
                gripStart = nil
                nextGrip = now + 7
            }
        } else if let next = nextGrip, now > next, phase == .home {
            squeeze()
        }
        let shake = GraphicsLoad.shakes && scene.grip > 0.5 && phase == .home ? 0.22 : 0
        scene.quake += (shake - scene.quake) * min(1, step * 12)

        if nextFlash == 0 { nextFlash = now + 6 }
        if now > nextFlash {
            nextFlash = now + .random(in: 11...19)
            if GraphicsLoad.drawsWeather, phase == .home {
                scene.flash = 1
                SFXManager.shared.play(.thunderRumble, level: 0.5)
            }
        }

        if !isLeaning {
            let rest = CGFloat(pow(0.96, step * 60))
            push = CGPoint(x: push.x * rest, y: push.y * rest)
        }
        let goalX = CGFloat(sin(scene.time * 0.42) * 0.55) + push.x
        let goalY = CGFloat(cos(scene.time * 0.31) * 0.35) + push.y
        let pace = CGFloat(min(1, step * 5))
        scene.tilt = CGPoint(x: scene.tilt.x + (goalX - scene.tilt.x) * pace, y: scene.tilt.y + (goalY - scene.tilt.y) * pace)
    }

    // MARK: Clock

    fileprivate func attached(_ canvas: AtlasCanvas) {
        self.canvas = canvas
        needsFrame = true
        guard link == nil else { return }
        lastTick = nil
        let link = CADisplayLink(target: AtlasTicker { [weak self] in self?.tick($0) }, selector: #selector(AtlasTicker.tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Under a pushed screen, or gone: nothing runs.
    fileprivate func detached(_ canvas: AtlasCanvas) {
        guard self.canvas === canvas || self.canvas == nil else { return }
        link?.invalidate()
        link = nil
    }

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let step = min(0.05, max(0, now - (lastTick ?? now)))
        lastTick = now
        guard let renderer, isReady, let canvas, let layer = canvas.ready() else { return }
        advance(now: now)
        if isStill, !needsFrame { return }
        needsFrame = false
        if !isStill {
            breathe(now: now, step: step)
            scene.step(step)
        }
        scene.size = canvas.bounds.size
        renderer.draw(scene, in: layer)

        let isBusy = flight != nil || now - lastTouch < 1
        let rate: Float = isBusy ? GraphicsLoad.frameRate : 30
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate > 30 ? 120 : 30, preferred: rate)
        }
    }
}

private final class AtlasTicker {
    private let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func tick(_ link: CADisplayLink) { action(link) }
}

// MARK: - Layer

final class AtlasCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    fileprivate weak var stage: AtlasStage?

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = .clear
        metalLayer.device = MTLCreateSystemDefaultDevice()
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = true
        metalLayer.contentsScale = GraphicsLoad.pixelsPerPoint
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stage?.detached(self) } else { stage?.attached(self) }
    }

    /// The layer at its size, or nil while there is nothing to show it in.
    fileprivate func ready() -> CAMetalLayer? {
        guard window != nil, bounds.width > 0, bounds.height > 0 else { return nil }
        let scale = GraphicsLoad.pixelsPerPoint
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        return metalLayer
    }
}

struct AtlasLayer: UIViewRepresentable {
    let stage: AtlasStage

    func makeUIView(context: Context) -> AtlasCanvas {
        let canvas = AtlasCanvas()
        canvas.stage = stage
        return canvas
    }

    func updateUIView(_ canvas: AtlasCanvas, context: Context) {}
}
