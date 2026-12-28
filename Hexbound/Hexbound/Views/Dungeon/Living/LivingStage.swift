import SwiftUI
import UIKit

// MARK: - Stage

/// A living dungeon on screen: what it shows now, and what the screen may ask of
/// it. The scripts own the picture and the order of events (`game.js`); the app
/// owns the words, the buttons and everything that counts.
@MainActor @Observable
final class LivingStage {
    /// Which screen it is. A number is a place, 1…10, unless said otherwise.
    enum Screen: Equatable {
        /// The art is still being unpacked.
        case loading
        /// A scene plays; a tap skips it.
        case film
        /// The map: the hero stands at the next boss. The number is how many are slain.
        case map(Int)
        /// A place up close: a slain one's, a closed one, or one who waits.
        case card(Int)
        /// The boss has burst in and stands before the player.
        case meet(Int)
        /// The room of a slain one.
        case calm(Int)
        /// A look into a closed room: a shape and two eyes.
        case dark(Int)
        /// FIGHT was pressed: he comes at the camera.
        case clash
        /// Back from the table, he burns down.
        case fall(Int)
        /// His grave, and what lies behind it, wait for a finger.
        case loot(Int)
        /// Only his grave is left: time for the reward card.
        case won(Int)
        /// Back from the table, he still stands.
        case lost(Int)

        init?(_ name: String, _ place: Int) {
            switch name {
            case "film": self = .film
            case "map": self = .map(place)
            case "card": self = .card(place)
            case "meet": self = .meet(place)
            case "calm": self = .calm(place)
            case "dark": self = .dark(place)
            case "clash": self = .clash
            case "fall": self = .fall(place)
            case "loot": self = .loot(place)
            case "won": self = .won(place)
            case "lost": self = .lost(place)
            default: return nil
            }
        }
    }

    /// A thing in a slain one's room that a finger can open.
    enum Thing: String, CaseIterable {
        case grave, chest, sack, gem
    }

    /// The words of the world, for the app's own cards.
    struct Story: Decodable {
        struct Place: Decodable {
            let name: String
            let lore: String
        }
        let places: [Place]
        /// The ten ways: "The rope bridge".
        let bridges: [String]
        /// What a way does when it appears: "is laid".
        let rises: String
        /// What is left in a slain one's room.
        let rest: String
        /// The victory card's button: "Move on"; after the last boss: "Look up".
        let deeper: String
        let last: String
        /// Under the name when everybody is slain.
        let quiet: String
        /// The first words on the map.
        let hello: String
    }

    struct Line: Equatable, Identifiable {
        let id = UUID()
        let text: String
        let seconds: Double
    }

    // MARK: Shown

    private(set) var screen = Screen.loading
    private(set) var story: Story?
    /// Where the hero stands on the map, 1…10: on a free lap he goes where he likes.
    private(set) var here = 1
    /// What the place says, in the upper third of the screen.
    private(set) var line: Line?
    /// Something in the scripts or the art failed: the old screens take over.
    private(set) var isBroken = false
    #if DEBUG
    private(set) var meter: String?
    #endif

    // Counters, not closures: a closure of the screen kept here would keep the
    // whole world alive after the screen is gone.
    /// Goes up when he has come at the camera and it is dark: lay the table.
    private(set) var strikes = 0
    /// Goes up when the last boss's scene has played out.
    private(set) var endings = 0
    /// What has been opened in this room, in order.
    private(set) var opened: [Thing] = []
    /// Where the last finger left the picture, on screen: a thing of the loot is
    /// opened there, and its coins fly from that spot.
    @ObservationIgnored var lastTouch: CGPoint?
    /// A hidden thing has just been picked up at this place.
    private(set) var pick: Pick?
    struct Pick: Equatable {
        let id = UUID()
        let place: Int
    }

    // MARK: Not drawn

    @ObservationIgnored let dungeonId: String
    @ObservationIgnored fileprivate weak var canvas: LivingCanvas?
    @ObservationIgnored private(set) var script: LivingScript?
    @ObservationIgnored private var renderer: LivingRenderer?
    /// Made when the world opens: a screen's struct is built more often than it is shown.
    @ObservationIgnored private var sound: LivingSound?
    @ObservationIgnored private var volumes: (music: Float, effects: Float) = (0, 0)
    @ObservationIgnored private var opening: LivingScript.Opening?
    @ObservationIgnored private var isOpen = false
    /// Off while another screen lies over it.
    @ObservationIgnored var isAwake = true {
        didSet {
            guard isAwake != oldValue else { return }
            if isAwake { sound?.wake() } else { sound?.sleep() }
            canvas?.setRunning(isAwake)
        }
    }

    init(dungeonId: String) {
        self.dungeonId = dungeonId
    }

    // MARK: Opening

    func open(_ opening: LivingScript.Opening) async {
        guard self.opening == nil else { return }
        self.opening = opening
        #if DEBUG
        LivingPreviewView.stage = self
        #endif
        PerfTrace.shared.begin(.livingDungeon)
        let world = LivingWorlds.art(of: dungeonId), figurine = opening.figurine
        let sound = LivingSound(world: world)
        sound.setVolumes(music: volumes.music, effects: volumes.effects)
        self.sound = sound
        // Pipelines and the noise: off the main thread, the screen is still dark.
        let made = await Task.detached(priority: .userInitiated) { () -> LivingRendererBox in
            guard let device = MTLCreateSystemDefaultDevice(), let art = LivingArt(device: device, world: world, figurine: figurine) else { return .init(renderer: nil) }
            return .init(renderer: LivingRenderer(device: device, art: art))
        }.value
        guard !Task.isCancelled else { return }
        guard let renderer = made.renderer, let script = LivingScript(dungeonId: dungeonId, art: renderer.art, sound: sound) else {
            isBroken = true
            return
        }
        self.renderer = renderer
        self.script = script
        script.onTell = { [weak self] in self?.told($0, $1, $2) }
        if isAwake { sound.wake() }
        canvas?.use(renderer, script)
        startIfReady()
    }

    /// The scripts place things by the size of the screen, so it has to be known first.
    fileprivate func startIfReady() {
        guard !isOpen, let script, let opening, let size = canvas?.bounds.size, size.width > 0, size.height > 0 else { return }
        isOpen = true
        script.call("resize", Double(size.width), Double(size.height))
        script.open(opening)
    }

    func close() {
        canvas?.close()
        sound?.close()
        renderer?.art.close()
        script = nil
        renderer = nil
        sound = nil
    }

    func setVolumes(music: Float, effects: Float) {
        volumes = (music, effects)
        sound?.setVolumes(music: music, effects: effects)
    }

    private func told(_ name: String, _ text: String, _ number: Double) {
        switch name {
        case "screen":
            guard let next = Screen(text, Int(number)), next != screen else { return }
            screen = next
        case "say": line = Line(text: text, seconds: number / 1000)
        case "here": here = Int(number)
        case "world": story = try? JSONDecoder().decode(Story.self, from: Data(text.utf8))
        case "ready": PerfTrace.shared.arrive(.livingDungeon)
        case "struck": strikes += 1
        case "loot": if let thing = Thing(rawValue: text) { opened.append(thing) }
        case "find": pick = Pick(place: Int(number))
        case "cleared": endings += 1
        case "broken": isBroken = true
        default: break
        }
    }

    // MARK: Asked by the screen

    /// A scene is long: straight to its end.
    func skip() { script?.call("skip") }
    /// The big button of the map: into the next boss's room.
    func go() { script?.call("go") }
    /// The whole world, or back to the hero.
    func world() { script?.call("world") }
    /// The button of a place's card: into that room.
    func visit() { script?.call("visit") }
    func closeCard() { script?.call("closeCard") }
    /// Out of a room, back to the map.
    func back() { script?.call("back") }
    /// FIGHT: he comes at the camera; `strikes` follows.
    func strike() { script?.call("strike") }
    /// No fight after all: he steps back into his room.
    func stay() { script?.call("stay") }
    /// Back from the table: won, or lost.
    /// `things`: what waits in the room; none, and the reward card comes at once.
    func fell(_ things: [Thing]) {
        opened = []
        script?.call("fell", things.map(\.rawValue))
    }
    /// Opens a thing without a finger on the picture (VoiceOver).
    func take(_ thing: Thing) { script?.call("take", thing.rawValue) }
    /// What still lies hidden at the ten places.
    func hide(_ things: [String?]) { script?.call("hide", LivingScript.list(things)) }
    /// Picks a hidden thing up without a finger on the picture (VoiceOver).
    func find(at place: Int) { script?.call("find", place) }
    /// Everybody in a cleared dungeon stands up again.
    func wake() { script?.call("wake") }
    func lost() { script?.call("lost") }
    /// The reward is taken: the next way is born and the hero walks on.
    func deeper() { script?.call("deeper") }
    /// A different number of slain ones than it opened with.
    /// `free`: who they are, where every place is open.
    func jump(to slain: Int, free: [Int]?) {
        if let free { script?.call("jump", slain, free) } else { script?.call("jump", slain) }
    }
    /// The card of a place, from the row of portraits.
    func look(at place: Int) { script?.call("look", place) }

    // MARK: From the canvas

    fileprivate func noteFaults() {
        // One slip may pass unseen; a script that fails again and again has lost its way.
        if let faults = script?.faults, faults > 5, !isBroken { isBroken = true }
    }

    #if DEBUG
    /// The pictures of the preview: a finger below the thing hidden where the hero stands.
    func holdTorch(_ isHeld: Bool) { script?.call("holdTorch", isHeld ? 1 : 0) }
    func toggleMeter() {
        meter = meter == nil ? "Measuring" : nil
        canvas?.isMeasuring = meter != nil
    }
    /// One second of drawing.
    struct Reading {
        var fps, slowest, script, gpu, sharpness: Double
    }

    fileprivate func read(_ reading: Reading) {
        guard meter != nil else { return }
        meter = String(format: "%.0f fps · slowest %.0f ms · script %.1f ms · gpu %.1f ms · sharpness %.0f%%",
                       reading.fps, reading.slowest * 1000, reading.script * 1000, reading.gpu * 1000, reading.sharpness * 100)
        if LivingPreviewView.dungeonId != nil { LivingPreviewView.readings.append(reading) }
    }
    #endif
}

/// A renderer made on another thread, handed over once.
private struct LivingRendererBox: @unchecked Sendable { let renderer: LivingRenderer? }

// MARK: - SwiftUI bridge

struct LivingStageView: UIViewRepresentable {
    let stage: LivingStage

    func makeUIView(context: Context) -> LivingCanvas {
        let canvas = LivingCanvas(stage: stage)
        stage.canvas = canvas
        return canvas
    }

    func updateUIView(_ canvas: LivingCanvas, context: Context) {}

    static func dismantleUIView(_ canvas: LivingCanvas, coordinator: ()) { canvas.setRunning(false) }
}

/// The layer the renderer draws into, its clock and the fingers on it.
final class LivingCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    private weak var stage: LivingStage?
    private var renderer: LivingRenderer?
    private var script: LivingScript?
    private var link: CADisplayLink?
    private var lastTick: CFTimeInterval?
    private var isRunning = true
    /// Fingers get small numbers, the scripts keep them in a map.
    private var fingers: [ObjectIdentifier: Int] = [:]
    private var nextFinger = 1

    init(stage: LivingStage) {
        self.stage = stage
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        backgroundColor = .black
        isAccessibilityElement = false
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = true
        // The paintings hold about two pixels a point; 3x would only cost battery.
        metalLayer.contentsScale = LivingRenderer.pixelsPerPoint
        metalLayer.contentsGravity = .resize
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit { link?.invalidate() }

    func use(_ renderer: LivingRenderer, _ script: LivingScript) {
        metalLayer.device = renderer.device
        self.renderer = renderer
        self.script = script
        updateLink()
    }

    /// Nothing of the world stays with a view that SwiftUI may keep for a while.
    func close() {
        setRunning(false)
        renderer = nil
        script = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        script?.call("resize", Double(bounds.width), Double(bounds.height))
        stage?.startIfReady()
    }

    // MARK: Clock

    func setRunning(_ isRunning: Bool) {
        self.isRunning = isRunning
        updateLink()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateLink()
    }

    private func updateLink() {
        let isWanted = isRunning && window != nil && script != nil
        if isWanted, link == nil {
            lastTick = nil
            let link = CADisplayLink(target: LivingTicker { [weak self] in self?.tick($0) }, selector: #selector(LivingTicker.tick))
            link.add(to: .main, forMode: .common)
            self.link = link
        } else if !isWanted, let link {
            link.invalidate()
            self.link = nil
            releaseFingers()
        }
    }

    private func tick(_ link: CADisplayLink) {
        guard let script, let renderer, bounds.width > 0 else { return }
        let now = link.timestamp
        let step = min(0.05, now - (lastTick ?? now))
        #if DEBUG
        measure(gap: now - (lastTick ?? now))
        let started = CACurrentMediaTime()
        #endif
        lastTick = now
        script.frame(step: step) { frame in
            #if DEBUG
            scriptTime += CACurrentMediaTime() - started
            #endif
            renderer.draw(frame, in: metalLayer, view: bounds.size)
        }
        stage?.noteFaults()
        // Candles and mist run well at 30; a finger, a scene and a flight get 60.
        let isBusy = script.isLively
        let rate: Float = isBusy ? GraphicsLoad.frameRate : 30
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate > 30 ? 120 : 30, preferred: rate)
        }
    }

    // MARK: Fingers

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            fingers[ObjectIdentifier(touch)] = nextFinger
            nextFinger += 1
        }
        send(touches, .down)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, .move) }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = touches.first { stage?.lastTouch = touch.location(in: nil) }
        send(touches, .up)
        touches.forEach { fingers[ObjectIdentifier($0)] = nil }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        send(touches, .cancelled)
        touches.forEach { fingers[ObjectIdentifier($0)] = nil }
    }

    private func send(_ touches: Set<UITouch>, _ kind: LivingScript.Touch) {
        for touch in touches {
            guard let finger = fingers[ObjectIdentifier(touch)] else { continue }
            script?.touch(kind, finger: finger, at: touch.location(in: self), time: touch.timestamp)
        }
    }

    /// The screen was covered with a finger still on it: its end never arrives here.
    private func releaseFingers() {
        for finger in fingers.values { script?.touch(.cancelled, finger: finger, at: .zero, time: CACurrentMediaTime()) }
        fingers = [:]
    }

    // MARK: Meter

    #if DEBUG
    var isMeasuring = false { didSet { (gaps, worst, elapsed, scriptTime) = (0, 0, 0, 0) } }
    private var gaps = 0
    private var worst = 0.0
    private var elapsed = 0.0
    private var scriptTime = 0.0

    /// Three quick taps on the dungeon's name: how fast it runs on this very phone.
    private func measure(gap: Double) {
        guard isMeasuring, gap > 0 else { return }
        gaps += 1
        elapsed += gap
        worst = max(worst, gap)
        guard elapsed >= 1, let cost = renderer?.cost else { return }
        stage?.read(.init(fps: Double(gaps) / elapsed, slowest: worst, script: scriptTime / Double(gaps),
                          gpu: cost.gpu, sharpness: Double(cost.sharpness)))
        (gaps, worst, elapsed, scriptTime) = (0, 0, 0, 0)
    }
    #endif
}

/// A display link holds its target; this keeps it from holding the screen.
private final class LivingTicker {
    private let action: (CADisplayLink) -> Void
    init(_ action: @escaping (CADisplayLink) -> Void) { self.action = action }
    @objc func tick(_ link: CADisplayLink) { action(link) }
}
