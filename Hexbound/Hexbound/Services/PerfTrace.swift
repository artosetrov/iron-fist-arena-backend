import OSLog
import QuartzCore
import UIKit

/// Times the waits a player feels: launch → hub, forging a hero, entering the
/// city, opening a fight.
///
/// Each span is an `os_signpost` interval (Instruments → os_signpost,
/// category `perf`) and one line in the console when it ends:
///
///     [perf] forgeToHub: 412 ms, longest frame 183 ms, frames over 100 ms: 1
///
/// The longest frame is what "it froze" means: a blocked main thread delays the
/// next display-link tick. It is watched for one more second after the screen
/// arrives, because a new screen's artwork is decoded on its first frames.
/// The display link lives only while a span is open, so this costs nothing the
/// rest of the time and stays on in Release, where the numbers count.
@MainActor
final class PerfTrace: NSObject {
    static let shared = PerfTrace()

    enum Span: String {
        /// The app's first task → the hub's first frame.
        case launch
        /// "Forge a Hero" → the creation screen.
        case openForge
        /// FORGE HERO → the server's hero is there.
        case forge
        /// Leaving creation (or the lore pages after it) → the hub.
        case forgeToHub
        /// "Enter as …" at the gate → the hub.
        case gateToHub
        /// The fight screen opens → the first round can be played.
        case fightOpen
        /// A living dungeon is pushed → its first picture.
        case livingDungeon
        /// FIGHT is pressed → the round's first blow begins. With a picked face
        /// this used to hold two requests one after the other.
        case round

        var signpostName: StaticString {
            switch self {
            case .launch: "launch"
            case .openForge: "openForge"
            case .forge: "forge"
            case .forgeToHub: "forgeToHub"
            case .gateToHub: "gateToHub"
            case .fightOpen: "fightOpen"
            case .livingDungeon: "livingDungeon"
            case .round: "round"
            }
        }
    }

    private struct Run {
        let start: CFTimeInterval
        let signpost: OSSignpostIntervalState
        var arriveRequested = false
        var arrivedAt: CFTimeInterval?
        var longestFrame: CFTimeInterval = 0
        var slowFrames = 0
    }

    private static let settle: CFTimeInterval = 1
    private static let slowFrame: CFTimeInterval = 0.1
    /// A span nobody closed (the player walked away) is dropped, not reported.
    private static let abandonAfter: CFTimeInterval = 60

    private let signposter: OSSignposter
    private let logger: Logger
    private var runs: [Span: Run] = [:]
    private var link: CADisplayLink?
    private var lastTick: CFTimeInterval = 0

    private override init() {
        let subsystem = Bundle.main.bundleIdentifier ?? "hexbound"
        signposter = OSSignposter(subsystem: subsystem, category: "perf")
        logger = Logger(subsystem: subsystem, category: "perf")
        super.init()
        // In the background the display link stops: the gap is not a freeze.
        NotificationCenter.default.addObserver(
            self, selector: #selector(dropAll),
            name: UIApplication.willResignActiveNotification, object: nil
        )
    }

    /// `restart: false` keeps a span that is already open (a step that is
    /// entered twice on one wait, like FIGHT with a picked face).
    func begin(_ span: Span, restart: Bool = true) {
        if runs[span] != nil {
            guard restart else { return }
            drop(span)
        }
        runs[span] = Run(
            start: CACurrentMediaTime(),
            signpost: signposter.beginInterval(span.signpostName)
        )
        startLink()
    }

    /// The screen the span waits for is on its way: the next frame closes it.
    /// Does nothing when the span isn't open.
    func arrive(_ span: Span) {
        runs[span]?.arriveRequested = true
    }

    /// A piece of work that held the main thread, timed by whoever did it:
    ///
    ///     [perf] tableWarmUp: 212 ms
    func note(_ name: String, seconds: CFTimeInterval) {
        let ms = Int((seconds * 1000).rounded())
        signposter.emitEvent("held", "\(name, privacy: .public) \(ms) ms")
        logger.notice("[perf] \(name, privacy: .public): \(ms) ms")
    }

    func arriveAtHub() {
        arrive(.launch)
        arrive(.forgeToHub)
        arrive(.gateToHub)
    }

    /// The span ended somewhere else (an error, the sign-in screen).
    func drop(_ span: Span) {
        guard let run = runs.removeValue(forKey: span) else { return }
        // Arrived and only settling: its interval is over, ending it twice traps in Debug.
        if run.arrivedAt == nil { signposter.endInterval(span.signpostName, run.signpost, "dropped") }
        stopLinkIfIdle()
    }

    @objc private func dropAll() {
        for span in Array(runs.keys) { drop(span) }
    }

    // MARK: - Waiting for a free thread

    /// Returns once three ticks in a row land on time: the main thread is free, and
    /// an animation started now will not freeze half-way.
    static func waitForCalmMainThread(maxWait: Double) async {
        let clock = ContinuousClock()
        let start = clock.now
        var calm = 0
        while calm < 3, clock.now - start < .seconds(maxWait), !Task.isCancelled {
            let t0 = clock.now
            try? await Task.sleep(for: .milliseconds(16))
            calm = clock.now - t0 < .milliseconds(34) ? calm + 1 : 0
        }
    }

    // MARK: - Frames

    private func startLink() {
        guard link == nil else { return }
        lastTick = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func stopLinkIfIdle() {
        guard runs.isEmpty else { return }
        link?.invalidate()
        link = nil
    }

    @objc private func tick() {
        let now = CACurrentMediaTime()
        let previous = lastTick
        lastTick = now

        for span in Array(runs.keys) {
            guard var run = runs[span] else { continue }
            // A span opened between two ticks owns only its part of the gap.
            let frame = now - max(previous, run.start)
            run.longestFrame = max(run.longestFrame, frame)
            if frame > Self.slowFrame { run.slowFrames += 1 }

            if run.arriveRequested, run.arrivedAt == nil {
                run.arrivedAt = now
                signposter.endInterval(span.signpostName, run.signpost)
            }
            runs[span] = run

            if let arrivedAt = run.arrivedAt {
                if now - arrivedAt >= Self.settle {
                    report(span, run, arrivedAt: arrivedAt)
                    runs[span] = nil
                }
            } else if now - run.start > Self.abandonAfter {
                drop(span)
            }
        }
        stopLinkIfIdle()
    }

    private func report(_ span: Span, _ run: Run, arrivedAt: CFTimeInterval) {
        let total = Int(((arrivedAt - run.start) * 1000).rounded())
        let longest = Int((run.longestFrame * 1000).rounded())
        logger.notice("[perf] \(span.rawValue, privacy: .public): \(total) ms, longest frame \(longest) ms, frames over 100 ms: \(run.slowFrames)")
    }
}

// MARK: - Requests

/// One line per request to the game's server, and an `os_signpost` interval
/// (Instruments → os_signpost, category `net`):
///
///     [net] POST /api/pvp/dice/resolve 200 in 187 ms, 3.1 KB
///
/// A tap that waits for the server waits at least this long, so it is the
/// number to read next to a `[perf]` span. Debug-level: kept in memory only,
/// shown by Xcode and by Console when it streams the device.
struct NetTrace {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "hexbound"
    private static let logger = Logger(subsystem: subsystem, category: "net")
    private static let signposter = OSSignposter(subsystem: subsystem, category: "net")

    private let method: String
    private let endpoint: String
    private let start = ContinuousClock.now
    private let signpost: OSSignpostIntervalState

    init(method: String, endpoint: String) {
        self.method = method
        self.endpoint = endpoint
        // Its own id: requests overlap (the hub asks for several things at once).
        signpost = Self.signposter.beginInterval(
            "request", id: Self.signposter.makeSignpostID(),
            "\(method, privacy: .public) \(endpoint, privacy: .public)"
        )
    }

    /// `status` nil: no answer came (offline, a timeout, cancelled).
    func end(status: Int?, bytes: Int) {
        Self.signposter.endInterval("request", signpost)
        let elapsed = ContinuousClock.now - start
        let ms = Int((Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15).rounded())
        let answer = status.map(String.init) ?? "no answer"
        let size = String(format: "%.1f KB", Double(bytes) / 1024)
        Self.logger.debug("[net] \(method, privacy: .public) \(endpoint, privacy: .public) \(answer, privacy: .public) in \(ms) ms, \(size, privacy: .public)")
    }
}
