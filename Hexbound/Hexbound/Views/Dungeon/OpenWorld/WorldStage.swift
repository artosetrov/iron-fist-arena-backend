import SwiftUI
import UIKit

// MARK: - Stage

/// The world on screen: what the pins show, and the camera's commands. The
/// screen owns it, `WorldStageController` drives it.
@MainActor @Observable
final class WorldStage {
    // MARK: Shown

    /// Scroll view zoom: 1 = the everyday view.
    fileprivate(set) var zoom: CGFloat = 1
    /// Seen from so far that only the names fit.
    fileprivate(set) var isFar = false
    /// Things close enough for a marker instead of a stud.
    fileprivate(set) var nearSpots: Set<String> = []
    var showsPins = false
    private(set) var hero = WorldRoute([WorldMap.gate])
    /// The walk under way; nil while the hero stands at the end of `hero`.
    private(set) var walk: Walk?
    /// Point the way to the next dungeon and to the quests' places while they are off screen.
    fileprivate(set) var signposts: [Beacon] = []
    /// Whose signpost is up: changes far less often than where it stands.
    fileprivate(set) var signposted: Set<String> = []

    struct Walk: Equatable {
        let start: Date
        let duration: Double

        /// 0…1 of the road, with a soft start and stop.
        func progress(at date: Date) -> CGFloat {
            let k = min(1, max(0, date.timeIntervalSince(start) / duration))
            return CGFloat(k * k * (3 - 2 * k))
        }
        func isOver(at date: Date) -> Bool { date.timeIntervalSince(start) >= duration }
    }

    // MARK: Not drawn by SwiftUI

    /// The places the signposts lead to, the most important first.
    @ObservationIgnored var signpostTargets: [BeaconTarget] = []
    /// Clear part of the screen for the signposts.
    @ObservationIgnored var clearArea = CGRect.zero
    /// Mist per land: where, and 1 = closed … 0 = open.
    @ObservationIgnored private var mist: [String: (veil: (center: CGPoint, radius: CGFloat), now: Double, target: Double)] = [:]
    @ObservationIgnored var onTouch: () -> Void = {}
    /// Lightning over the land: the storm is the city's own (`WeatherClock`). `isOmen`:
    /// the strike showed He Who Remembers (`Omen`).
    @ObservationIgnored var onStrike: (_ isOmen: Bool) -> Void = { _ in }
    @ObservationIgnored fileprivate weak var driver: WorldStageController?
    /// Asked for before the screen has a size.
    @ObservationIgnored fileprivate var waiting: Flight?
    @ObservationIgnored var isStill = false
    /// Whoever walks the land and what lies about on it.
    @ObservationIgnored let folk = WorldFolk()
    /// The map of the world lies over the land: nothing is drawn under it.
    @ObservationIgnored var isCovered = false

    struct Flight {
        var center: CGPoint
        var zoom: CGFloat
        var duration: Double
        /// Free screen height to give up at the bottom, for the card.
        var cardHeight: CGFloat
        /// Into a gate: past the normal zoom limit.
        var isDive = false
    }

    /// Pt per world unit at zoom 1.
    static let unit: CGFloat = 1.07
    static let seconds = (glance: 0.7, ride: 1.2, arrival: 2.4)

    func fly(_ flight: Flight) {
        guard let driver, driver.isReady else {
            waiting = flight
            return
        }
        driver.start(isStill ? Flight(center: flight.center, zoom: flight.zoom, duration: 0,
                                      cardHeight: flight.cardHeight, isDive: flight.isDive) : flight)
    }

    /// The whole world, top to bottom.
    func showAll(duration: Double) {
        fly(Flight(center: CGPoint(x: driver?.camera.center.x ?? WorldMap.size.width / 2, y: WorldMap.size.height / 2),
                   zoom: 0, duration: duration, cardHeight: 0))
    }

    /// Points of the screen per world unit now.
    var pointsPerUnit: CGFloat { driver?.camera.zoom ?? zoom * Self.unit }

    /// Keeps a point in sight over a card of this height, at the zoom he is at. Moves
    /// nothing if it can be seen already.
    func keep(_ point: CGPoint, above cardHeight: CGFloat, below header: CGFloat) {
        guard let driver, driver.isReady else { return }
        let camera = driver.camera, height = driver.view.bounds.height
        let y = (point.y - camera.center.y) * camera.zoom + height / 2
        let floor = height - cardHeight - LayoutConstants.spaceLG
        guard y > floor || y < header else { return }
        let wanted = (header + floor) / 2
        fly(Flight(center: CGPoint(x: camera.center.x, y: point.y + (height / 2 - wanted) / camera.zoom),
                   zoom: camera.zoom / Self.unit, duration: Self.seconds.glance, cardHeight: cardHeight))
    }

    /// The card went down: its room under the land goes too.
    func cardClosed() { driver?.dropFoot() }

    /// Puts the hero down at a place.
    func stand(at place: WorldPlace) {
        walk = nil
        hero = WorldRoute([WorldMap.stand(of: place)])
    }

    /// Walks the hero along the roads. `isFollowed`: the camera goes with them.
    func walk(along route: WorldRoute, duration: Double, isFollowed: Bool) {
        hero = route
        guard !isStill, route.length > 0 else {
            walk = nil
            return
        }
        walk = Walk(start: Date(), duration: duration)
        if isFollowed { driver?.isFollowing = true }
    }

    /// A land's mist. `lifts` lets it blow away instead of vanishing.
    func setMist(_ id: String, veil: (center: CGPoint, radius: CGFloat), isClosed: Bool, lifts: Bool) {
        let target: Double = isClosed ? 1 : 0
        let now = lifts ? (mist[id]?.now ?? 1) : target
        mist[id] = (veil, now, target)
    }

    fileprivate func veils(step: Double) -> [SIMD4<Float>] {
        mist.keys.sorted().compactMap { id in
            guard var land = mist[id] else { return nil }
            let gap = land.target - land.now
            if gap != 0 {
                land.now += min(abs(gap), step / 1.9) * (gap < 0 ? -1 : 1)
                mist[id] = land
            }
            guard land.now > 0 else { return nil }
            return SIMD4(Float(land.veil.center.x), Float(land.veil.center.y), Float(land.veil.radius), Float(land.now))
        }
    }
}

// MARK: - SwiftUI bridge

struct WorldStageView<Pins: View>: UIViewControllerRepresentable {
    let stage: WorldStage
    let pins: Pins

    func makeUIViewController(context: Context) -> WorldStageController {
        let controller = WorldStageController(stage: stage, pins: AnyView(pins))
        stage.driver = controller
        return controller
    }

    func updateUIViewController(_ controller: WorldStageController, context: Context) {
        controller.setPins(AnyView(pins))
    }
}

/// The system's own scroll view carries the pins and does the panning, the
/// coasting and the pinch; the painting is drawn behind it from wherever it is.
final class WorldStageController: UIViewController, UIScrollViewDelegate {
    private let stage: WorldStage
    private let canvas = WorldCanvas()
    private let scroll = WorldScrollView()
    private let ground = UIView()
    private let host: UIHostingController<AnyView>
    private var link: CADisplayLink?
    private var memoryWatch: NSObjectProtocol?
    private var clock: Double = 0
    private var lastTick: CFTimeInterval?
    private var frameStep: Double = 0
    private var lastTouch: CFTimeInterval = 0

    private struct Trip {
        let from: WorldCamera
        let to: WorldCamera
        let start: CFTimeInterval
        let duration: Double
    }
    private var trip: Trip?
    /// The room under the land the card on screen needs. A bigger one shrinks
    /// to it little by little (`settleFoot`), or the land would jump.
    private var footGoal: CGFloat = 0

    init(stage: WorldStage, pins: AnyView) {
        self.stage = stage
        host = UIHostingController(rootView: pins)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit {
        link?.invalidate()
        if let memoryWatch { NotificationCenter.default.removeObserver(memoryWatch) }
    }

    func setPins(_ pins: AnyView) { host.rootView = pins }

    // MARK: Set up

    private var groundSize: CGSize {
        CGSize(width: WorldMap.size.width * WorldStage.unit, height: WorldMap.size.height * WorldStage.unit)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(DarkFantasyTheme.worldDark)
        view.clipsToBounds = true
        view.addSubview(canvas)

        scroll.delegate = self
        scroll.backgroundColor = .clear
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsVerticalScrollIndicator = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.scrollsToTop = false
        // The land ends at the edge of the screen: nothing behind it to see.
        scroll.bounces = false
        scroll.bouncesZoom = false
        scroll.maximumZoomScale = Self.maxZoom
        view.addSubview(scroll)

        ground.frame = CGRect(origin: .zero, size: groundSize)
        ground.backgroundColor = .clear
        scroll.addSubview(ground)
        scroll.contentSize = groundSize

        addChild(host)
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        // The names stand on plates of a fixed height: the phone's text size
        // must not grow them. A hosting controller of its own takes that size
        // from UIKit, past the root's `.dynamicTypeSize`.
        host.view.minimumContentSizeCategory = .large
        host.view.maximumContentSizeCategory = .large
        host.view.frame = ground.bounds
        ground.addSubview(host.view)
        host.didMove(toParent: self)

        canvas.frameState = { [weak self] in
            guard let self else { return (WorldCamera(center: .zero, zoom: 1), 0, [], CitySky(.skullMoon)) }
            let step = self.frameStep
            self.frameStep = 0
            // The sky over the land is the sky over the city.
            let sky = WeatherClock.shared.sky(step: step, isStill: self.stage.isStill)
            return (self.camera, self.clock, self.stage.veils(step: step), sky)
        }
        canvas.folk = { [weak self] camera, view, veils in
            guard let folk = self?.stage.folk else { return ([], []) }
            return (folk.sprites(camera: camera, view: view, veils: veils), folk.darkFires)
        }
        canvas.onStrike = { [weak self] isOmen in self?.stage.onStrike(isOmen) }
    }

    /// Close enough for what lies about (`WorldFolk.findsShow`) to be as big as a finger. It was
    /// 1.7 before there was anything to look at.
    private static let maxZoom: CGFloat = 2.5
    private static let diveZoom: CGFloat = 4

    /// The whole height of the world fits, and the land still fills the screen.
    private var minZoom: CGFloat {
        max(view.bounds.height / groundSize.height, view.bounds.width / groundSize.width)
    }

    var isReady: Bool { view.bounds.height > 0 && scroll.bounds.height > 0 }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        canvas.frame = view.bounds
        guard scroll.frame != view.bounds, view.bounds.height > 0 else { return }
        scroll.frame = view.bounds
        scroll.minimumZoomScale = minZoom
        if let waiting = stage.waiting {
            stage.waiting = nil
            stage.fly(waiting)
        }
    }

    // MARK: Clock

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        canvas.wake()
        if memoryWatch == nil {
            memoryWatch = NotificationCenter.default.addObserver(
                forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { if let self, self.link == nil { self.canvas.rest() } }
            }
        }
        guard link == nil else { return }
        lastTick = nil
        let link = CADisplayLink(target: WorldTicker { [weak self] in self?.tick($0) }, selector: #selector(WorldTicker.tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        link?.invalidate()
        link = nil
        if ArtMemory.givesBackAtOnce { canvas.rest() }
    }

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let step = min(0.05, now - (lastTick ?? now))
        lastTick = now
        if stage.isCovered { return }
        if !stage.isStill { clock += step }
        frameStep += step
        stage.folk.step(step, isStill: stage.isStill)
        advanceTrip(now: now)
        followHero()
        settleFoot(step: step)
        updateSignposts()
        updateNearSpots()
        // Water runs well at 30; the finger and the flight get 60.
        let isBusy = trip != nil || scroll.isTracking || scroll.isDecelerating || scroll.isZooming || now - lastTouch < 1
        let rate: Float = isBusy ? GraphicsLoad.frameRate : 30
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate > 30 ? 120 : 30, preferred: rate)
        }
        canvas.setNeedsLayout()
    }

    // MARK: Camera

    var camera: WorldCamera {
        let zoom = scroll.zoomScale * WorldStage.unit
        guard zoom > 0 else { return WorldCamera(center: .zero, zoom: 1) }
        return WorldCamera(
            center: CGPoint(x: (scroll.contentOffset.x + scroll.bounds.width / 2) / zoom,
                            y: (scroll.contentOffset.y + scroll.bounds.height / 2) / zoom),
            zoom: zoom
        )
    }

    private func set(_ camera: WorldCamera) {
        scroll.zoomScale = camera.zoom / WorldStage.unit
        scroll.contentOffset = inside(CGPoint(x: camera.center.x * camera.zoom - scroll.bounds.width / 2,
                                              y: camera.center.y * camera.zoom - scroll.bounds.height / 2))
    }

    /// The nearest place where the land covers the whole screen.
    private func inside(_ offset: CGPoint) -> CGPoint {
        let zoom = scroll.zoomScale
        let right = max(0, groundSize.width * zoom - scroll.bounds.width)
        let bottom = max(0, groundSize.height * zoom - scroll.bounds.height + scroll.contentInset.bottom)
        return CGPoint(x: min(max(offset.x, 0), right), y: min(max(offset.y, 0), bottom))
    }

    /// A pinch at the edge can still push past it.
    private func keepInside() {
        let offset = inside(scroll.contentOffset)
        if abs(offset.x - scroll.contentOffset.x) > 0.5 || abs(offset.y - scroll.contentOffset.y) > 0.5 {
            scroll.contentOffset = offset
        }
    }

    /// The card is gone: the land slides back down over the room it had.
    func dropFoot() { footGoal = 0 }

    private func settleFoot(step: Double) {
        let foot = scroll.contentInset.bottom
        guard trip == nil, foot > footGoal else { return }
        let speed: CGFloat = max(foot * 9, 160)
        let next: CGFloat = foot - speed * CGFloat(step)
        scroll.contentInset.bottom = stage.isStill ? footGoal : max(footGoal, next)
        keepInside()
    }

    func start(_ flight: WorldStage.Flight) {
        isFollowing = false
        scroll.setContentOffset(scroll.contentOffset, animated: false)
        scroll.maximumZoomScale = flight.isDive ? Self.diveZoom : Self.maxZoom
        // The last row of the world can still climb over the card.
        footGoal = flight.cardHeight
        scroll.contentInset.bottom = max(scroll.contentInset.bottom, footGoal)
        let zoom = (flight.isDive ? Self.diveZoom : max(minZoom, min(Self.maxZoom, flight.zoom))) * WorldStage.unit
        let half = CGSize(width: scroll.bounds.width / 2 / zoom, height: scroll.bounds.height / 2 / zoom)
        let foot = flight.cardHeight / zoom
        var center = flight.center
        if !flight.isDive {
            center.x = min(max(center.x, half.width), max(half.width, WorldMap.size.width - half.width))
            center.y = min(max(center.y, half.height), max(half.height, WorldMap.size.height - half.height + foot))
        }
        let target = WorldCamera(center: center, zoom: zoom)
        guard flight.duration > 0 else {
            trip = nil
            set(target)
            return
        }
        trip = Trip(from: camera, to: target, start: CACurrentMediaTime(), duration: flight.duration)
    }

    private func advanceTrip(now: CFTimeInterval) {
        guard let trip else { return }
        // Typed all the way: Xcode on CI finds `log` and `*` ambiguous otherwise.
        let k: Double = min(1, max(0, (now - trip.start) / trip.duration))
        let rest: Double = 2 - 2 * k
        let ease = CGFloat(k < 0.5 ? 4 * k * k * k : 1 - rest * rest * rest / 2)
        let zoom: CGFloat = trip.from.zoom * pow(trip.to.zoom / trip.from.zoom, ease)
        set(WorldCamera(
            center: CGPoint(x: trip.from.center.x + (trip.to.center.x - trip.from.center.x) * ease,
                            y: trip.from.center.y + (trip.to.center.y - trip.from.center.y) * ease),
            zoom: zoom
        ))
        if k >= 1 { self.trip = nil }
    }

    /// The camera keeps the walking hero in the middle.
    var isFollowing = false {
        didSet { if isFollowing { trip = nil } }
    }

    private func followHero() {
        guard isFollowing else { return }
        guard let walk = stage.walk else {
            isFollowing = false
            return
        }
        let now = Date()
        let hero = stage.hero.step(at: walk.progress(at: now)).point
        var next = camera
        next.center.x += (hero.x - next.center.x) * 0.08
        next.center.y += (hero.y + 40 - next.center.y) * 0.08
        next.zoom += (WorldStage.unit - next.zoom) * 0.08
        set(next)
        if walk.isOver(at: now) { isFollowing = false }
    }

    private func updateSignposts() {
        var next: [Beacon] = []
        if !stage.signpostTargets.isEmpty, trip == nil, !isFollowing {
            let camera = camera
            let seen = stage.signpostTargets.map { target in
                BeaconTarget(id: target.id,
                             point: CGPoint(x: (target.point.x - camera.center.x) * camera.zoom + scroll.bounds.width / 2,
                                            y: (target.point.y - camera.center.y) * camera.zoom + scroll.bounds.height / 2),
                             captionWidth: target.captionWidth)
            }
            // Between the header and the circles, with room for the whole bubble.
            let area = stage.clearArea
            let top = area.minY - 146 + QuestMarks.reach
            let sight = CGRect(x: 30, y: top, width: area.maxX - 20, height: scroll.bounds.height - top - 40)
            next = BeaconLayout.place(seen, in: area, sight: sight)
        }
        if stage.signposts != next { stage.signposts = next }
        let ids = Set(next.map(\.id))
        if stage.signposted != ids { stage.signposted = ids }
    }

    /// A thing opens its marker once it is well on the screen.
    private func updateNearSpots() {
        var near: Set<String> = []
        if !stage.isFar {
            let camera = camera
            let area = view.bounds.inset(by: UIEdgeInsets(top: 118, left: 22, bottom: 40, right: 22))
            for spot in WorldMap.spots {
                let point = CGPoint(x: (spot.point.x - camera.center.x) * camera.zoom + scroll.bounds.width / 2,
                                    y: (spot.point.y - camera.center.y) * camera.zoom + scroll.bounds.height / 2)
                if area.contains(point) { near.insert(spot.id) }
            }
        }
        if stage.nearSpots != near { stage.nearSpots = near }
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
        let isFar = scrollView.zoomScale < 0.6
        if stage.isFar != isFar { stage.isFar = isFar }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { touched() }
    func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) { touched() }

    private func touched() {
        trip = nil
        isFollowing = false
        lastTouch = CACurrentMediaTime()
        stage.onTouch()
        dropFoot()
    }
}

/// Pins must not swallow a drag that starts on them.
private final class WorldScrollView: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}

/// A display link holds its target; this keeps it from holding the screen.
private final class WorldTicker {
    private let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func tick(_ link: CADisplayLink) { action(link) }
}
