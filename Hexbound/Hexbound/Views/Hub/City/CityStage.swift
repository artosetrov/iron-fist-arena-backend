import SwiftUI
import UIKit

// MARK: - Stage

/// The city on screen: what the signs follow, and the camera's commands. The
/// hub owns it, `CityStageController` drives it.
@MainActor @Observable
final class CityStage {
    // MARK: Shown

    /// Pt per city unit at zoom 1: the painting is as tall as the screen.
    fileprivate(set) var unit: CGFloat = 0
    fileprivate(set) var zoom: CGFloat = 1
    /// The building the tutorial points at, on screen.
    fileprivate(set) var guideFrame: CGRect?
    /// Point the way to the quests' places that are off screen.
    fileprivate(set) var beacons: [Beacon] = []
    /// Whose bubble is up at the edge.
    fileprivate(set) var signposted: Set<String> = []
    /// A resident is being talked to: the hub's HUD steps aside.
    var isTalking = false

    // MARK: Not drawn by SwiftUI

    @ObservationIgnored var isStill = false
    /// A screen lies over the hub: nothing moves under it.
    @ObservationIgnored var isPaused = false { didSet { if isPaused != oldValue { driver?.pauseChanged() } } }
    /// The same building in city units; nil = the tutorial points at none.
    @ObservationIgnored var guideBox: CGRect?
    /// The quests' places, city units, the most important first.
    @ObservationIgnored var beaconTargets: [BeaconTarget] = []
    /// The column of round buttons: the bubbles stand below its top and left of it.
    @ObservationIgnored var rail = CGRect.zero
    @ObservationIgnored var onTouch: () -> Void = {}
    @ObservationIgnored var onStrike: () -> Void = {}
    /// The strike that has just hit showed him awake (`Omen`).
    @ObservationIgnored var onOmen: () -> Void = {}
    @ObservationIgnored var onStorm: () -> Void = {}
    /// The signs' halves and hooks, city units: a pan never stops with one cut
    /// by the icon column.
    @ObservationIgnored var signs: [(center: CGFloat, half: CGFloat)] = []
    @ObservationIgnored fileprivate weak var driver: CityStageController?
    @ObservationIgnored fileprivate var waiting: Flight?
    @ObservationIgnored private var mist: [String: (veil: (center: CGPoint, radius: CGFloat), now: Double, target: Double)] = [:]

    /// One sky with the land outside the wall: `WeatherClock`.
    var weather: CityWeather { WeatherClock.shared.weather }

    struct Flight {
        var center: CGPoint
        var zoom: CGFloat = 1
        var duration: Double
        /// Through a door: past the edge and the zoom limit.
        var isDive = false
    }

    func fly(_ flight: Flight) {
        var flight = flight
        if isStill { flight.duration = 0 }
        guard let driver, driver.isReady else {
            waiting = flight
            return
        }
        driver.start(flight)
    }

    /// Puts the camera back where it stood before the dive.
    func surface() { driver?.surface() }

    // MARK: Touch

    enum Hit {
        case walker(CityWalker), building(String), spot(CitySpot), gate, moon
    }

    /// What lies under a tap; `point` in the signs' own space.
    func hit(at point: CGPoint) -> Hit? {
        guard unit > 0, let driver else { return nil }
        let place = CGPoint(x: point.x / unit, y: point.y / unit)
        if let walker = driver.walker(at: place) { return .walker(walker) }
        if let id = CityMap.building(at: place) { return .building(id) }
        if let spot = CityMap.spots.first(where: { hypot($0.point.x - place.x, $0.point.y - place.y) < $0.radius }) { return .spot(spot) }
        if CityMap.gateBody.contains(place) { return .gate }
        return driver.isMoon(at: place) ? .moon : nil
    }

    func startle(_ walker: CityWalker) { driver?.startle(walker.id) }

    // MARK: Mist

    /// A closed place stands in mist. `lifts` lets it blow away.
    func setMist(_ id: String, isClosed: Bool, lifts: Bool) {
        guard let veil = CityMap.veil(of: id) else { return }
        let target: Double = isClosed ? 1 : 0
        mist[id] = (veil, lifts ? (mist[id]?.now ?? target) : target, target)
    }

    fileprivate func veils(step: Double) -> [SIMD4<Float>] {
        mist.keys.sorted().compactMap { id in
            guard var place = mist[id] else { return nil }
            let gap = place.target - place.now
            if gap != 0 {
                place.now += min(abs(gap), step / 2.2) * (gap < 0 ? -1 : 1)
                mist[id] = place
            }
            guard place.now > 0 else { return nil }
            return SIMD4(Float(place.veil.center.x), Float(place.veil.center.y), Float(place.veil.radius), Float(place.now))
        }
    }

    // MARK: Weather

    /// The next sky, until the hour brings its own.
    func turnWeather() {
        let clock = WeatherClock.shared
        let before = clock.weather
        clock.turnNext(isStill: isStill)
        if clock.weather == .storm, before != .storm { onStorm() }
    }

    fileprivate func sky(step: Double) -> CitySky {
        let clock = WeatherClock.shared
        let before = clock.weather
        let sky = clock.sky(step: step, isStill: isStill)
        if clock.weather == .storm, before != .storm { onStorm() }
        return sky
    }
}

// MARK: - SwiftUI bridge

struct CityStageView<Signs: View>: UIViewControllerRepresentable {
    let stage: CityStage
    let signs: Signs

    func makeUIViewController(context: Context) -> CityStageController {
        let controller = CityStageController(stage: stage, signs: AnyView(signs))
        stage.driver = controller
        return controller
    }

    func updateUIViewController(_ controller: CityStageController, context: Context) {
        controller.setSigns(AnyView(signs))
    }
}

/// The same idea as the open world's stage: the system's scroll view carries
/// the signs and does the panning and the pinch, the city is drawn behind it
/// from wherever it is.
final class CityStageController: UIViewController, UIScrollViewDelegate {
    private let stage: CityStage
    private let canvas = CityCanvas()
    private let scroll = CityScrollView()
    private let ground = UIView()
    private let host: UIHostingController<AnyView>
    private var link: CADisplayLink?
    private var clock: Double = 0
    private var lastTick: CFTimeInterval?
    private var frameStep: Double = 0
    private var lastTouch: CFTimeInterval = 0
    private var surfacePoint: WorldCamera?
    private var pausing: DispatchWorkItem?
    private var watches: [NSObjectProtocol] = []

    private struct Trip {
        let from: WorldCamera
        let to: WorldCamera
        let start: CFTimeInterval
        let duration: Double
        let isDive: Bool
    }
    private var trip: Trip?

    init(stage: CityStage, signs: AnyView) {
        self.stage = stage
        host = UIHostingController(rootView: signs)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit {
        link?.invalidate()
        for watch in watches { NotificationCenter.default.removeObserver(watch) }
    }

    func setSigns(_ signs: AnyView) { host.rootView = signs }

    // MARK: Set up

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(DarkFantasyTheme.bgPrimary)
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
        scroll.bouncesZoom = false
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = Self.maxZoom
        view.addSubview(scroll)

        ground.backgroundColor = .clear
        scroll.addSubview(ground)

        addChild(host)
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        // The signs are painted planks of a fixed height: see `WorldStageController`.
        host.view.minimumContentSizeCategory = .large
        host.view.maximumContentSizeCategory = .large
        ground.addSubview(host.view)
        host.didMove(toParent: self)

        canvas.frameState = { [weak self] in self?.nextFrame() ?? CityFrameState(
            camera: WorldCamera(center: .zero, zoom: 1), time: 0, step: 0, sky: CitySky(.skullMoon), veils: []) }

        Task { [weak self] in
            let renderer = await CityArt.renderer()
            guard let self, let renderer else { return }
            canvas.renderer = renderer
            hasShownCity = true
            UIView.animate(withDuration: stage.isStill ? 0 : MotionConstants.normal) { self.canvas.alpha = 1 }
        }
    }

    private static let maxZoom: CGFloat = 2.05
    private static let diveZoom: CGFloat = 3.4

    var isReady: Bool { stage.unit > 0 }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        canvas.frame = view.bounds
        guard scroll.frame != view.bounds, view.bounds.height > 0 else { return }
        let center = isReady ? camera.center : CGPoint(x: CityMap.home, y: CityMap.size.height / 2)
        // The land always fills the screen, on a wide one too.
        let unit = max(view.bounds.height / CityMap.size.height, view.bounds.width / CityMap.size.width)
        scroll.zoomScale = 1
        scroll.frame = view.bounds
        ground.frame = CGRect(x: 0, y: 0, width: CityMap.size.width * unit, height: CityMap.size.height * unit)
        host.view.frame = ground.bounds
        scroll.contentSize = ground.bounds.size
        stage.unit = unit
        trip = nil
        set(WorldCamera(center: center, zoom: unit))
        if let waiting = stage.waiting {
            stage.waiting = nil
            stage.fly(waiting)
        }
    }

    // MARK: Clock

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        watchMemory()
        if isViewLoaded, canvas.renderer == nil, hasShownCity {
            // The painting was given back while the city was covered (`ArtMemory`).
            Task { [weak self] in
                let renderer = await CityArt.renderer()
                if let self, let renderer, self.canvas.renderer == nil { self.canvas.renderer = renderer }
            }
        }
        guard link == nil else { return }
        lastTick = nil
        let link = CADisplayLink(target: CityTicker { [weak self] in self?.tick($0) }, selector: #selector(CityTicker.tick))
        link.add(to: .main, forMode: .common)
        link.isPaused = stage.isPaused
        self.link = link
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        link?.invalidate()
        link = nil
    }

    // MARK: Memory

    private var hasShownCity = false

    /// Lets go of the painting while nobody sees the city: when a dungeon's own
    /// world opens over it on a phone with little memory, and on any phone when
    /// iOS warns. It comes back in `viewWillAppear`.
    private func watchMemory() {
        guard watches.isEmpty else { return }
        let rest: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.link == nil else { return }
                self.canvas.renderer = nil
                CityArt.rest()
            }
        }
        let center = NotificationCenter.default
        watches = [
            center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main, using: rest),
            center.addObserver(forName: ArtMemory.dungeonOpened, object: nil, queue: .main, using: rest),
        ]
    }

    /// The city still moves while the next screen slides over it.
    func pauseChanged() {
        pausing?.cancel()
        guard stage.isPaused else {
            lastTick = nil
            link?.isPaused = false
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.stage.isPaused else { return }
            self.link?.isPaused = true
        }
        pausing = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let step = min(0.05, now - (lastTick ?? now))
        lastTick = now
        if !stage.isStill {
            clock += step
            frameStep += step
        }
        advanceTrip(now: now)
        markGuide()
        markBeacons()
        // Fires and rain run well at 30; the finger and the flight get 60.
        let isBusy = trip != nil || scroll.isTracking || scroll.isDecelerating || scroll.isZooming || now - lastTouch < 1
        let rate: Float = isBusy ? GraphicsLoad.frameRate : 30
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate > 30 ? 120 : 30, preferred: rate)
        }
        canvas.setNeedsLayout()
    }

    private func nextFrame() -> CityFrameState {
        let step = frameStep
        frameStep = 0
        let sky = stage.sky(step: step)
        if let renderer = canvas.renderer {
            renderer.life.step(step, time: clock, sky: sky)
            if renderer.life.hasStruck {
                stage.onStrike()
                if renderer.life.isOmen { stage.onOmen() }
            }
        }
        return CityFrameState(camera: camera, time: clock, step: step, sky: sky, veils: stage.veils(step: step))
    }

    // MARK: Camera

    private var camera: WorldCamera {
        let zoom = scroll.zoomScale * stage.unit
        guard zoom > 0 else { return WorldCamera(center: .zero, zoom: 1) }
        return WorldCamera(
            center: CGPoint(x: (scroll.contentOffset.x + scroll.bounds.width / 2) / zoom,
                            y: (scroll.contentOffset.y + scroll.bounds.height / 2) / zoom),
            zoom: zoom
        )
    }

    private func set(_ camera: WorldCamera) {
        scroll.zoomScale = camera.zoom / stage.unit
        let offset = CGPoint(x: camera.center.x * camera.zoom - scroll.bounds.width / 2,
                             y: camera.center.y * camera.zoom - scroll.bounds.height / 2)
        scroll.contentOffset = inside(offset)
    }

    /// The nearest place where the city covers the whole screen.
    private func inside(_ offset: CGPoint) -> CGPoint {
        let zoom = scroll.zoomScale
        let right = max(0, ground.bounds.width * zoom - scroll.bounds.width)
        let bottom = max(0, ground.bounds.height * zoom - scroll.bounds.height)
        return CGPoint(x: min(max(offset.x, 0), right), y: min(max(offset.y, 0), bottom))
    }

    private func keepInside() {
        let offset = inside(scroll.contentOffset)
        if abs(offset.x - scroll.contentOffset.x) > 0.5 || abs(offset.y - scroll.contentOffset.y) > 0.5 {
            scroll.contentOffset = offset
        }
    }

    func start(_ flight: CityStage.Flight) {
        scroll.setContentOffset(scroll.contentOffset, animated: false)
        if flight.isDive, surfacePoint == nil { surfacePoint = camera }
        scroll.maximumZoomScale = flight.isDive ? Self.diveZoom : Self.maxZoom
        let limit = flight.isDive ? Self.diveZoom : Self.maxZoom
        let zoom = min(limit, max(1, flight.zoom)) * stage.unit
        let target = WorldCamera(center: flight.center, zoom: zoom)
        guard flight.duration > 0 else {
            trip = nil
            set(target)
            return
        }
        // Aim where the camera can really stand, or the flight ends in a wall.
        let half = CGSize(width: scroll.bounds.width / 2 / zoom, height: scroll.bounds.height / 2 / zoom)
        let center = CGPoint(x: min(max(target.center.x, half.width), CityMap.size.width - half.width),
                             y: min(max(target.center.y, half.height), CityMap.size.height - half.height))
        trip = Trip(from: camera, to: WorldCamera(center: center, zoom: zoom),
                    start: CACurrentMediaTime(), duration: flight.duration, isDive: flight.isDive)
    }

    func surface() {
        guard let surfacePoint else { return }
        self.surfacePoint = nil
        trip = nil
        set(surfacePoint)
        scroll.maximumZoomScale = Self.maxZoom
        canvas.setNeedsLayout()
    }

    private func advanceTrip(now: CFTimeInterval) {
        guard let trip else { return }
        // Typed all the way: Xcode on CI finds `pow` and `*` ambiguous otherwise.
        let k: Double = min(1, max(0, (now - trip.start) / trip.duration))
        let rest: Double = 2 - 2 * k
        let soft: Double = k < 0.5 ? 4 * k * k * k : 1 - rest * rest * rest / 2
        // A dive only gathers speed: the dark ends it.
        let ease = CGFloat(trip.isDive ? k * k : soft)
        let zoom: CGFloat = trip.from.zoom * pow(trip.to.zoom / trip.from.zoom, ease)
        let x: CGFloat = trip.from.center.x + (trip.to.center.x - trip.from.center.x) * ease
        let y: CGFloat = trip.from.center.y + (trip.to.center.y - trip.from.center.y) * ease
        set(WorldCamera(center: CGPoint(x: x, y: y), zoom: zoom))
        if k >= 1 { self.trip = nil }
    }

    private func markGuide() {
        var next: CGRect?
        if let box = stage.guideBox, trip == nil {
            let camera = camera
            next = CGRect(x: ((box.minX - camera.center.x) * camera.zoom + scroll.bounds.width / 2).rounded(),
                          y: ((box.minY - camera.center.y) * camera.zoom + scroll.bounds.height / 2).rounded(),
                          width: (box.width * camera.zoom).rounded(), height: (box.height * camera.zoom).rounded())
        }
        if stage.guideFrame != next { stage.guideFrame = next }
    }

    /// The city only slides sideways: a place is out of sight by its x alone.
    private func markBeacons() {
        var next: [Beacon] = []
        let rail = stage.rail
        if !stage.beaconTargets.isEmpty, trip == nil, !rail.isEmpty {
            let camera = camera
            let left: CGFloat = 40
            // Above the Adventures button, the words under a bubble too.
            let foot = scroll.bounds.height - LayoutConstants.safeAreaBottom - 134
            let area = CGRect(x: left, y: rail.minY + 30, width: max(0, rail.minX - left - 36), height: max(0, foot - rail.minY - 30))
            let seen = stage.beaconTargets.map { target in
                let x = (target.point.x - camera.center.x) * camera.zoom + scroll.bounds.width / 2
                // Well over the sign: at home the words of the mine stay off the Battle Pass sign.
                let y = (target.point.y - camera.center.y) * camera.zoom + scroll.bounds.height / 2 - 118
                return BeaconTarget(id: target.id, point: CGPoint(x: x, y: min(max(y, area.minY), area.maxY)),
                                    captionWidth: target.captionWidth)
            }
            // Clear of the circles, the whole bubble with it.
            let sight = CGRect(x: 30, y: area.minY - 1, width: max(0, rail.minX - 64), height: area.height + 2)
            next = BeaconLayout.place(seen, in: area, sight: sight)
        }
        if stage.beacons != next { stage.beacons = next }
        let ids = Set(next.map(\.id))
        if stage.signposted != ids { stage.signposted = ids }
    }

    // MARK: Touch

    func walker(at place: CGPoint) -> CityWalker? {
        canvas.renderer?.life.walker(at: SIMD2(Double(place.x), Double(place.y)), zoom: Double(camera.zoom))
    }

    func startle(_ id: String) { canvas.renderer?.life.startle(id) }

    func isMoon(at place: CGPoint) -> Bool {
        let lens = CityLens(view: scroll.bounds.size, camera: camera)
        let moon = lens.moon
        let away = hypot(lens.x(Double(place.x)) - moon.x, lens.y(Double(place.y)) - moon.y)
        return away < (CityLens.moonRadius + 6) * lens.scale
    }

    // MARK: Scroll view

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { ground }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        canvas.setNeedsLayout()
        if scroll.isTracking || scroll.isZooming { keepInside() }
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        canvas.setNeedsLayout()
        if stage.zoom != scrollView.zoomScale { stage.zoom = scrollView.zoomScale }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { touched() }
    func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) { touched() }

    /// The hub's icons stand still over the right edge. A pan settles the short
    /// way that leaves no sign cut by them (audit 2026-12-22).
    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint,
                                   targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        guard scrollView.zoomScale < 1.05, stage.unit > 0 else { return }
        let width = scrollView.bounds.width
        let limit = max(0, scrollView.contentSize.width - width)
        let column: CGFloat = 92
        let spans = stage.signs.map { ($0.center * stage.unit - $0.half, $0.center * stage.unit + $0.half) }
        func isClear(_ x: CGFloat) -> Bool {
            // The city ends here: Dungeon Rush, the last sign, cannot come any
            // further left, and a camera sent back hid it (QA 2026-12-24).
            if x >= limit - 1 { return true }
            let start = x + width - column
            return !spans.contains { $0.0 < start && $0.1 > start }
        }
        let start = min(max(0, targetContentOffset.pointee.x), limit)
        guard !isClear(start) else { return }
        let steps = Array(stride(from: CGFloat(4), through: 160, by: 4))
        func place(_ x: CGFloat) -> CGFloat { min(max(0, x), limit) }
        let nearest = steps.flatMap { [place(start + $0), place(start - $0)] }.first(where: isClear)
        // On the way the finger went, if there is room: the city must not run back
        // from the building the player was going to.
        let way: CGFloat = velocity.x < 0 ? -1 : 1
        let isMoving = abs(velocity.x) >= 0.05
        let onTheWay = isMoving ? steps.map { place(start + $0 * way) }.first(where: isClear) : nil
        guard let x = onTheWay ?? nearest else { return }
        // The system glides on only from a real throw. After a slow finger it would
        // jump, and against the finger it crawled for five seconds, eating the
        // first tap (QA 2026-12-24): then a short flight takes it there.
        if abs(velocity.x) >= 0.3, (x - scrollView.contentOffset.x) * way > 0 {
            targetContentOffset.pointee.x = x
        } else {
            targetContentOffset.pointee = scrollView.contentOffset
            stage.fly(.init(center: CGPoint(x: (x + width / 2) / stage.unit, y: CityMap.size.height / 2),
                            duration: MotionConstants.normal))
        }
    }

    private func touched() {
        trip = nil
        lastTouch = CACurrentMediaTime()
        stage.onTouch()
    }
}

/// Signs must not swallow a drag that starts on them.
private final class CityScrollView: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}

/// A display link holds its target; this keeps it from holding the screen.
private final class CityTicker {
    private let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func tick(_ link: CADisplayLink) { action(link) }
}
