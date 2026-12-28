import SwiftUI
import UIKit

// MARK: - Stage

/// A painted place on screen: what the signs over it follow, and the camera's commands. The
/// screen owns it, `PaintedStageController` drives it.
@MainActor @Observable
final class PaintedStage {
    enum Phase { case loading, ready, broken }

    /// Pt per unit of the painting: it is as tall as the screen.
    fileprivate(set) var unit: CGFloat = 0
    fileprivate(set) var phase = Phase.loading

    @ObservationIgnored let place: PaintedPlace
    /// Where the camera stands at first, units.
    @ObservationIgnored let start: CGFloat
    /// Reduce Motion: a lit painting, and nothing in it moves.
    @ObservationIgnored var isStill = false
    /// Another place lies over this one.
    @ObservationIgnored var isPaused = false { didSet { if isPaused != oldValue { driver?.pauseChanged() } } }
    @ObservationIgnored var onTouch: () -> Void = {}
    @ObservationIgnored fileprivate weak var driver: PaintedStageController?

    init(place: PaintedPlace, start: CGFloat) {
        self.place = place
        self.start = start
    }

    /// Takes the camera to `x`, as far as the painting goes.
    func look(at x: CGFloat, seconds: Double) {
        driver?.go(to: x, seconds: isStill ? 0 : seconds)
    }

    /// Whether `x` is on the screen, `margin` pt inside its edges.
    func shows(_ x: CGFloat, margin: CGFloat) -> Bool { driver?.shows(x, margin: margin) ?? false }

    /// After a painting that did not open.
    func reopen() {
        phase = .loading
        driver?.open()
    }

    /// A tap in the signs' own space, units.
    func point(_ tap: CGPoint) -> CGPoint? {
        unit > 0 ? CGPoint(x: tap.x / unit, y: tap.y / unit) : nil
    }
}

// MARK: - SwiftUI bridge

struct PaintedStageView<Signs: View>: UIViewControllerRepresentable {
    let stage: PaintedStage
    let signs: Signs

    func makeUIViewController(context: Context) -> PaintedStageController {
        let controller = PaintedStageController(stage: stage, signs: AnyView(signs))
        stage.driver = controller
        return controller
    }

    func updateUIViewController(_ controller: PaintedStageController, context: Context) {
        controller.setSigns(AnyView(signs))
    }
}

/// The city's way, without its zoom: the system's scroll view carries the signs and does the
/// panning, the painting is drawn behind it from wherever it is.
final class PaintedStageController: UIViewController, UIScrollViewDelegate {
    private let stage: PaintedStage
    private var life: PaintedLife
    private let canvas = PaintedCanvas()
    private let scroll = PaintedScrollView()
    private let host: UIHostingController<AnyView>
    private var link: CADisplayLink?
    private var clock = 0.0
    private var lastTick: CFTimeInterval?
    private var lastTouch: CFTimeInterval = 0
    private var opening: Task<Void, Never>?
    private var memoryWatch: NSObjectProtocol?

    private struct Trip {
        let from: CGFloat
        let to: CGFloat
        let start: CFTimeInterval
        let seconds: Double
    }
    private var trip: Trip?

    init(stage: PaintedStage, signs: AnyView) {
        self.stage = stage
        life = PaintedLife(place: stage.place)
        host = UIHostingController(rootView: signs)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit {
        link?.invalidate()
        opening?.cancel()
        if let memoryWatch { NotificationCenter.default.removeObserver(memoryWatch) }
    }

    func setSigns(_ signs: AnyView) { host.rootView = signs }

    // MARK: Set up

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(DarkFantasyTheme.bgAbyss)
        view.clipsToBounds = true
        canvas.alpha = 0
        view.addSubview(canvas)

        scroll.delegate = self
        scroll.backgroundColor = .clear
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsVerticalScrollIndicator = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.scrollsToTop = false
        scroll.bounces = false
        view.addSubview(scroll)

        addChild(host)
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        // The names stand on painted plates of a fixed height: see `WorldStageController`.
        host.view.minimumContentSizeCategory = .large
        host.view.maximumContentSizeCategory = .large
        scroll.addSubview(host.view)
        host.didMove(toParent: self)

        canvas.frameState = { [weak self] in
            guard let self else { return PlaceFrameState(camera: WorldCamera(center: .zero, zoom: 1), time: 0, lights: [], sprites: []) }
            return PlaceFrameState(camera: camera, time: clock, lights: life.lights(), sprites: life.sprites())
        }
        // The painting is a big one: given back when iOS runs short of memory under another screen.
        memoryWatch = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.link == nil else { return }
                self.canvas.renderer = nil
            }
        }
    }

    func open() {
        guard canvas.renderer == nil, opening == nil else { return }
        let place = stage.place
        opening = Task { [weak self] in
            let renderer = await PaintedPlaceRenderer.make(place)
            guard let self, !Task.isCancelled else { return }
            opening = nil
            canvas.renderer = renderer
            stage.phase = renderer == nil ? .broken : .ready
            guard renderer != nil else { return }
            UIView.animate(withDuration: stage.isStill ? 0 : MotionConstants.normal) { self.canvas.alpha = 1 }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        canvas.frame = view.bounds
        guard scroll.frame != view.bounds, view.bounds.height > 0 else { return }
        let middle = stage.unit > 0 ? camera.center.x : stage.start
        let size = stage.place.size
        let unit = max(view.bounds.height / size.height, view.bounds.width / size.width)
        scroll.frame = view.bounds
        host.view.frame = CGRect(x: 0, y: 0, width: size.width * unit, height: size.height * unit)
        scroll.contentSize = host.view.bounds.size
        stage.unit = unit
        trip = nil
        scroll.contentOffset = CGPoint(x: offset(for: middle), y: max(0, scroll.contentSize.height - scroll.bounds.height) / 2)
    }

    // MARK: Clock

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        open()
        guard link == nil else { return }
        lastTick = nil
        let link = CADisplayLink(target: PaintedTicker { [weak self] in self?.tick($0) }, selector: #selector(PaintedTicker.tick))
        link.add(to: .main, forMode: .common)
        link.isPaused = stage.isPaused
        self.link = link
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        link?.invalidate()
        link = nil
    }

    func pauseChanged() {
        lastTick = nil
        link?.isPaused = stage.isPaused
    }

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let step: Double = min(0.05, now - (lastTick ?? now))
        lastTick = now
        if !stage.isStill {
            clock += step
            life.step(step, drawsEmbers: GraphicsLoad.drawsWeather)
        }
        advanceTrip(now: now)
        // Candles do well at 30; the finger and the flight get 60.
        let isBusy = trip != nil || scroll.isTracking || scroll.isDecelerating || now - lastTouch < 1
        let rate: Float = isBusy ? GraphicsLoad.frameRate : 30
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate > 30 ? 120 : 30, preferred: rate)
        }
        canvas.setNeedsLayout()
    }

    // MARK: Camera

    private var camera: WorldCamera {
        let unit = stage.unit
        guard unit > 0 else { return WorldCamera(center: .zero, zoom: 1) }
        return WorldCamera(center: CGPoint(x: (scroll.contentOffset.x + scroll.bounds.width / 2) / unit,
                                           y: (scroll.contentOffset.y + scroll.bounds.height / 2) / unit), zoom: unit)
    }

    /// The scroll that puts `x` in the middle, as far as the painting goes.
    private func offset(for x: CGFloat) -> CGFloat {
        let limit = max(0, scroll.contentSize.width - scroll.bounds.width)
        return min(max(x * stage.unit - scroll.bounds.width / 2, 0), limit)
    }

    func shows(_ x: CGFloat, margin: CGFloat) -> Bool {
        let place: CGFloat = x * stage.unit - scroll.contentOffset.x
        return place > margin && place < scroll.bounds.width - margin
    }

    func go(to x: CGFloat, seconds: Double) {
        guard stage.unit > 0 else { return }
        scroll.setContentOffset(scroll.contentOffset, animated: false)
        let target = offset(for: x)
        guard seconds > 0, abs(target - scroll.contentOffset.x) > 1 else {
            trip = nil
            scroll.contentOffset.x = target
            return
        }
        trip = Trip(from: scroll.contentOffset.x, to: target, start: CACurrentMediaTime(), seconds: seconds)
    }

    private func advanceTrip(now: CFTimeInterval) {
        guard let trip else { return }
        // Typed all the way: Xcode on CI finds `*` ambiguous otherwise.
        let k: Double = min(1, max(0, (now - trip.start) / trip.seconds))
        let rest: Double = 2 - 2 * k
        let soft: Double = k < 0.5 ? 4 * k * k * k : 1 - rest * rest * rest / 2
        scroll.contentOffset.x = trip.from + (trip.to - trip.from) * CGFloat(soft)
        if k >= 1 { self.trip = nil }
    }

    // MARK: Scroll view

    func scrollViewDidScroll(_ scrollView: UIScrollView) { canvas.setNeedsLayout() }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        trip = nil
        lastTouch = CACurrentMediaTime()
        stage.onTouch()
    }
}

/// A name must not swallow a drag that starts on it.
private final class PaintedScrollView: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}

/// A display link holds its target; this keeps it from holding the screen.
private final class PaintedTicker {
    private let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func tick(_ link: CADisplayLink) { action(link) }
}
