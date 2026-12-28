import CoreMotion
import Metal
import QuartzCore
import SwiftUI
import UIKit

// MARK: - Stage

/// The title scene on screen: its clock, its camera, where he looks. SwiftUI draws
/// again only when `isReady` changes.
@MainActor @Observable
final class TitleStage {
    /// Where the camera stands.
    enum Shot {
        /// The whole scene.
        case whole
        /// A step nearer to his face, behind an open sheet.
        case face
        /// Slowly into the dragon's door, while the game opens.
        case door
    }

    private(set) var isReady = false
    /// The pictures could not be read: the old backdrop stands in.
    private(set) var hasFailed = false

    @ObservationIgnored private var scene = TitleScene()
    @ObservationIgnored private var renderer: TitleRenderer?
    @ObservationIgnored fileprivate weak var canvas: TitleCanvas?
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var lastTick: CFTimeInterval?
    @ObservationIgnored private var needsFrame = true

    @ObservationIgnored var shot: Shot = .whole {
        didSet { needsFrame = true }
    }
    /// The last hero's plate is up. Where the five stand, only the orc's bald head would
    /// be left over its edge: they come up to be seen to the chest.
    @ObservationIgnored var hasPlate = false {
        didSet { needsFrame = true }
    }
    @ObservationIgnored private var zoom: Double = 1
    @ObservationIgnored private var pivot = SIMD2<Double>(196.5, 128)
    /// The launch: the camera pulls back from his face while everything rises.
    @ObservationIgnored private var pullsBack = false

    @ObservationIgnored private var finger: SIMD2<Double>?
    @ObservationIgnored private let tilt = TitleTilt()
    @ObservationIgnored private var lastStrike = -1
    /// The theme is held down under his roar.
    @ObservationIgnored private var hush: Task<Void, Never>?

    /// Reduce Motion: one drawn moment, no clock.
    var isStill: Bool {
        get { scene.isStill }
        set {
            scene.isStill = newValue
            needsFrame = true
            if newValue { tilt.stop() } else if link != nil { tilt.start() }
        }
    }

    /// `rises`: a cold launch, the scene comes up; any other visit finds it standing.
    func load(rises: Bool) async {
        guard renderer == nil, !hasFailed else { return }
        guard let loaded = await TitleRenderer.load() else {
            hasFailed = true
            return
        }
        guard !Task.isCancelled else { return }
        renderer = loaded
        SFXManager.shared.preload([.titanRoar])
        scene.time = rises ? Self.curtain : TitleScene.settled
        pullsBack = rises
        lastTick = nil
        needsFrame = true
        isReady = true
    }

    /// The scene's clock when the launch shows it: his mouth is opening.
    private static let curtain: Double = 0.7

    #if DEBUG
    /// The clock stands here for a picture (`DuelPreviewView`).
    static var held: (time: Double, roars: Bool)?
    #endif

    // MARK: Touch

    /// His eyes and his lean go after the finger. `point` in the view's points.
    func look(at point: CGPoint?) {
        guard let point, let size = canvas?.bounds.size, size.width > 0 else {
            finger = nil
            return
        }
        let across = Double(point.x / size.width) * 2 - 1
        let down = Double(point.y / size.height - 0.2) * 2
        finger = SIMD2<Double>(min(1, max(-1, across)), min(1, max(-1, down)))
    }

    /// Touched: he bends down at the player and roars.
    func roar() {
        guard !scene.isStill, scene.time - scene.roaredAt > TitleScene.roarLength, scene.time > TitleScene.settled else { return }
        scene.roaredAt = scene.time
        SFXManager.shared.play(.titanRoar)
        HapticManager.heavy()
        AudioManager.shared.duckBGM(for: .roar)
        hush?.cancel()
        hush = Task { @MainActor in
            // Up to the echo. Leaving the title does not stop it: the theme must come back.
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            AudioManager.shared.restoreBGM(for: .roar)
        }
    }

    // MARK: Clock

    fileprivate func attached() {
        guard link == nil else { return }
        lastTick = nil
        needsFrame = true
        let link = CADisplayLink(target: TitleTicker { [weak self] in self?.tick($0) }, selector: #selector(TitleTicker.tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        if !scene.isStill { tilt.start() }
    }

    /// Under a pushed screen, or gone: nothing runs.
    fileprivate func detached() {
        link?.invalidate()
        link = nil
        tilt.stop()
    }

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp, isFirst = lastTick == nil
        let step = min(0.05, max(0, now - (lastTick ?? now)))
        lastTick = now
        // Launched on a locked phone, or left: iOS throws such frames away, and a still
        // scene draws only one.
        guard UIApplication.shared.applicationState != .background else {
            needsFrame = true
            return
        }
        guard let renderer, let canvas, let layer = canvas.ready() else { return }
        if scene.isStill, !needsFrame { return }
        needsFrame = false

        if scene.isStill {
            // He bends over the door, all his eyes open.
            scene.time = TitleScene.settled + 5.9
        } else {
            scene.time += step
            #if DEBUG
            if let held = Self.held {
                scene.time = held.time
                if held.roars { scene.roaredAt = held.time - 0.6 }
            }
            #endif
            let target = finger ?? tilt.lean
            scene.gaze += (target - scene.gaze) * min(1, step * 7)
            thunder()
        }
        scene.shakes = GraphicsLoad.shakes
        moveCamera(step)

        let size = canvas.bounds.size
        let scale = Double(size.width) / TitleScene.width, height = Double(size.height) / scale
        scene.lift = min(90, max(0, 780 - height))
        // On a short phone PLAY itself comes up to their heads.
        let rise: Double = hasPlate ? 44 : scene.lift > 0 ? 30 : 0
        scene.rise += (rise - scene.rise) * (isFirst || scene.isStill ? 1 : min(1, step * 5))
        var picture = scene.picture(aspect: renderer.aspect)
        picture.frame.view = SIMD2<Float>(Float(size.width), Float(size.height))
        picture.frame.scale = Float(scale)
        picture.frame.zoom = Float(zoom)
        picture.frame.pivot = SIMD2<Float>(Float(pivot.x), Float(pivot.y))
        renderer.draw(picture.layers, picture.frame, in: layer)

        let rate = GraphicsLoad.frameRate
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate > 30 ? 120 : 30, preferred: rate)
        }
    }

    private func moveCamera(_ step: Double) {
        let face = SIMD2<Double>(196.5, 128), door = SIMD2<Double>(209, 539 - scene.lift * 0.8 - scene.rise)
        let isStill = scene.isStill
        if pullsBack, !isStill {
            let way = (scene.time - Self.curtain) / 2.4
            if way < 1 {
                // Holds on his face for a moment, then away.
                zoom = 1 + 1.1 * (1 - TitleScene.ramp(0.08, 1, way))
                pivot = face
                return
            }
            pullsBack = false
        }
        let goal: (zoom: Double, pivot: SIMD2<Double>, pace: Double)
        switch shot {
        case .whole: goal = (1, face, 6)
        case .face: goal = (1.2, face, 6)
        case .door: goal = (3.2, door, 0.14)
        }
        guard !isStill else {
            zoom = shot == .face ? goal.zoom : 1
            pivot = face
            return
        }
        // The still point may jump only while nothing is enlarged.
        if abs(zoom - 1) < 0.002 { pivot = goal.pivot } else { pivot += (goal.pivot - pivot) * min(1, step * 6) }
        zoom += (goal.zoom - zoom) * (1 - exp(-step * goal.pace))
    }

    private func thunder() {
        let strike = TitleScene.strike(at: scene.time)
        guard strike > lastStrike else { return }
        lastStrike = strike
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(0.7))
            guard self?.link != nil else { return }
            SFXManager.shared.play(.thunderRumble)
        }
    }
}

private final class TitleTicker {
    private let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func tick(_ link: CADisplayLink) { action(link) }
}

/// How the phone has been tilted from the way it is held: he looks the player in the
/// eye from there too. The way it is held is learned as it goes. Needs no permission.
@MainActor
private final class TitleTilt {
    private let motion = CMMotionManager()
    private var held: SIMD2<Double>?

    func start() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 30
        motion.startDeviceMotionUpdates()
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
        held = nil
    }

    /// -1...1 across and down.
    var lean: SIMD2<Double> {
        guard let gravity = motion.deviceMotion?.gravity else { return .zero }
        let now = SIMD2<Double>(gravity.x, gravity.z)
        guard var held else {
            self.held = now
            return .zero
        }
        held += (now - held) * 0.008
        self.held = held
        let x: Double = (now.x - held.x) * 2.6, y: Double = (now.y - held.y) * 2.2
        return SIMD2<Double>(min(0.8, max(-0.8, x)), min(0.8, max(-0.8, y)))
    }
}

// MARK: - Layer

final class TitleCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    fileprivate weak var stage: TitleStage?

    fileprivate init(stage: TitleStage) {
        self.stage = stage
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
        if window == nil { stage?.detached() } else { stage?.attached() }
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

private struct TitleCanvasView: UIViewRepresentable {
    let stage: TitleStage

    func makeUIView(context: Context) -> TitleCanvas {
        let canvas = TitleCanvas(stage: stage)
        stage.canvas = canvas
        return canvas
    }

    func updateUIView(_ canvas: TitleCanvas, context: Context) {}
}

// MARK: - Backdrop

/// The scene from edge to edge, under everything on the title and sign-in screens.
struct TitleBackdrop: View {
    let stage: TitleStage
    /// A cold launch: it comes up out of the launch screen's ink.
    var rises = false
    /// Something is read over it.
    var isDimmed = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Same ink as the system launch screen.
            DarkFantasyTheme.bgPrimary
            Group {
                if stage.hasFailed {
                    AuthBackground()
                } else {
                    TitleCanvasView(stage: stage)
                    edges
                    AmbientStormView(layers: [.embers, .ash])
                }
            }
            .opacity(stage.isReady || stage.hasFailed ? 1 : 0)
            .animation(.easeOut(duration: MotionConstants.reward), value: stage.isReady)

            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.18), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.5), location: 0.26),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.86), location: 0.46),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .opacity(isDimmed ? 1 : 0)
            .animation(.easeInOut(duration: MotionConstants.normal), value: isDimmed)
        }
        .contentShape(Rectangle())
        .gesture(touch, including: isDimmed ? .none : .all)
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear { stage.isStill = reduceMotion }
        .onChange(of: reduceMotion) { _, isOn in stage.isStill = isOn }
        .task { await stage.load(rises: rises && !reduceMotion) }
    }

    private var edges: some View {
        ZStack {
            // The clock and the battery are read over the sky.
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.5), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0.09),
                ],
                startPoint: .top, endPoint: .bottom
            )
            EllipticalGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0.48),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.6), location: 1),
                ],
                center: UnitPoint(x: 0.5, y: 0.36), startRadiusFraction: 0, endRadiusFraction: 0.85
            )
        }
        .allowsHitTesting(false)
    }

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { stage.look(at: $0.location) }
            .onEnded { value in
                stage.look(at: nil)
                let moved = abs(value.translation.width) + abs(value.translation.height)
                if moved < 12 { stage.roar() }
            }
    }
}
