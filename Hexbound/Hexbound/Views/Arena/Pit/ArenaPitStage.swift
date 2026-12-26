import Metal
import QuartzCore
import SwiftUI
import UIKit

// MARK: - Stage

/// The pit on screen: owns the scene, its clock and its two layers. The arena
/// tells it where the cards are; nothing here makes SwiftUI draw again, except
/// `isReady`.
@MainActor @Observable
final class ArenaPitStage {
    /// The pictures are on the GPU: the cards may come out.
    private(set) var isReady = false
    /// They could not be read: the old backdrop stands in.
    private(set) var hasFailed = false

    @ObservationIgnored private(set) var scene = ArenaPitScene()
    @ObservationIgnored private var renderer: ArenaPitRenderer?
    @ObservationIgnored fileprivate weak var back: ArenaPitCanvas?
    @ObservationIgnored fileprivate weak var front: ArenaPitCanvas?
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var lastTick: CFTimeInterval?
    @ObservationIgnored private var clock: ArenaFightClock?
    @ObservationIgnored private var awaited: (page: Int, chance: Int)?
    @ObservationIgnored private var movedAt: CFTimeInterval = 0
    @ObservationIgnored private var needsFrame = true

    /// Another tab lies over the pit: it holds still.
    @ObservationIgnored var isPaused = false {
        didSet { if isPaused != oldValue { needsFrame = true } }
    }
    @ObservationIgnored var isStill: Bool {
        get { scene.isStill }
        set {
            scene.isStill = newValue
            needsFrame = true
        }
    }

    func load() async {
        guard renderer == nil, !hasFailed else { return }
        guard let loaded = await ArenaPitRenderer.load() else {
            hasFailed = true
            return
        }
        renderer = loaded
        needsFrame = true
        isReady = true
    }

    // MARK: What the arena tells

    func place(card: CGRect, step: CGFloat, count: Int) {
        guard card.height > 0 else { return }
        scene.card = card
        scene.pageStep = Double(step)
        scene.pageCount = count
        needsFrame = true
    }

    func scrolled(to page: Double) {
        guard page.isFinite, abs(page - scene.page) > 0.0005 else { return }
        scene.page = page
        movedAt = CACurrentMediaTime()
        needsFrame = true
    }

    /// The colour of the skull's eyes: the odds against the one in the middle.
    func face(chance: Int) {
        scene.eyesTarget = switch OpponentDifficulty(winChance: chance) {
        case .easy: SIMD3(0.25, 0.95, 0.4)
        case .medium: SIMD3(1, 0.55, 0.12)
        case .hard: SIMD3(1, 0.12, 0.06)
        }
        movedAt = CACurrentMediaTime()
        needsFrame = true
    }

    /// The stands answer when the card has come to rest, not when it is picked.
    func expect(page: Int, chance: Int) {
        face(chance: chance)
        guard !scene.isStill else { return }
        awaited = (page, chance)
    }

    func enter() { if !scene.isStill { scene.enter() } }
    func swallow() { if !scene.isStill { scene.swallow() } }
    func jeer() { if !scene.isStill, clock == nil { scene.jeer() } }

    func open(_ clock: ArenaFightClock?) {
        self.clock = clock
        awaited = nil
        if clock == nil { scene.beat = nil }
    }

    // MARK: Clock

    fileprivate func attached(_ canvas: ArenaPitCanvas) {
        needsFrame = true
        guard canvas === back, link == nil else { return }
        lastTick = nil
        let link = CADisplayLink(target: ArenaPitTicker { [weak self] in self?.tick($0) }, selector: #selector(ArenaPitTicker.tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Under a pushed screen, or gone: nothing runs.
    fileprivate func detached(_ canvas: ArenaPitCanvas) {
        guard canvas === back else { return }
        link?.invalidate()
        link = nil
    }

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let step = min(0.05, max(0, now - (lastTick ?? now)))
        lastTick = now
        guard let renderer, let back, back.bounds.width > 0 else { return }
        scene.resize(back.bounds.size)
        if isPaused || scene.isStill, !needsFrame { return }
        needsFrame = false

        scene.beat = clock.map { $0.beat(at: CACurrentMediaTime()) }
        if let next = awaited, abs(scene.page - Double(next.page)) < 0.07 {
            awaited = nil
            scene.arrive(chance: next.chance)
        }
        scene.step(isPaused ? 0 : step)
        let cues = scene.cues
        scene.cues = []
        if !isPaused { cues.forEach(play) }

        if let layer = back.ready() { renderer.drawBack(scene, in: layer) }
        if let layer = front?.ready() { renderer.drawFront(scene, in: layer) }

        // Crowd and fires run well at 30; the finger, the fight and what flies get 60.
        let isBusy = scene.isBusy || now - movedAt < 0.8
        let rate: Float = isBusy ? GraphicsLoad.frameRate : 30
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate > 30 ? 120 : 30, preferred: rate)
        }
    }

    private func play(_ cue: ArenaPitScene.Cue) {
        let sound = SFXManager.shared
        switch cue {
        case .thud(let level): sound.play(.bodyThud, level: level)
        case .splat: sound.play(.bodyThud, level: 0.3)
        case .crunch: sound.play(.boneCrunch, level: 0.8)
        case .crit:
            sound.play(.hitCritical)
            sound.play(.boneCrunch)
        case .roar(let level): sound.play(.crowdRoar, level: level)
        case .whoosh: sound.play(.swingWhoosh, level: 0.6)
        }
    }
}

private final class ArenaPitTicker {
    private let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func tick(_ link: CADisplayLink) { action(link) }
}

// MARK: - Layers

final class ArenaPitCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    fileprivate weak var stage: ArenaPitStage?

    init(isFront: Bool) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = .clear
        metalLayer.device = MTLCreateSystemDefaultDevice()
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = !isFront
        metalLayer.contentsScale = ArenaPitRenderer.pixelsPerPoint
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
        let scale = ArenaPitRenderer.pixelsPerPoint
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        return metalLayer
    }
}

/// The painting and the crowd behind the cards, or (`isFront`) what is before them.
struct ArenaPitLayer: UIViewRepresentable {
    let stage: ArenaPitStage
    var isFront = false

    func makeUIView(context: Context) -> ArenaPitCanvas {
        let canvas = ArenaPitCanvas(isFront: isFront)
        canvas.stage = stage
        if isFront { stage.front = canvas } else { stage.back = canvas }
        return canvas
    }

    func updateUIView(_ canvas: ArenaPitCanvas, context: Context) {}
}

// MARK: - Backdrop

/// Behind the whole arena. REVENGE and HISTORY read over it, so it dims there.
struct ArenaPitBackdrop: View {
    let stage: ArenaPitStage
    let isDimmed: Bool
    /// The opening has the glass to itself.
    let isOpen: Bool

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss
            if stage.hasFailed {
                GeometryReader { geo in
                    Image("bg-arena")
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
                DarkFantasyTheme.bgBackdrop
            } else {
                ArenaPitLayer(stage: stage)
                    .opacity(stage.isReady ? 1 : 0)
                    .animation(.easeOut(duration: MotionConstants.normal), value: stage.isReady)
                if !stage.isReady {
                    // A black screen reads as a broken one.
                    HexPulseLoader(.standard)
                }
            }
            // The title, the tabs and the rating are read over the stands.
            GeometryReader { geo in
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.74), location: 0),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.72), location: 0.72),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: geo.size.height * 0.28)
            }
            .opacity(isOpen ? 0 : 1)
            .animation(.easeInOut(duration: MotionConstants.fast), value: isOpen)
            DarkFantasyTheme.bgAbyss.opacity(isDimmed ? 0.72 : 0)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
