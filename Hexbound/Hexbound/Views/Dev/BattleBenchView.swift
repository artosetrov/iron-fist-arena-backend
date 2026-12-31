#if DEBUG
import RealityKit
import SceneKit
import SwiftUI

// MARK: - The battle bench

/// Fights whole duels by itself, one after another, and weighs them: the real screen, the real
/// model and the real requests, answered by fights the server's engine has fought
/// (`backend/scripts/battle-bench-fights.ts`). Started by `Hexbound/scripts/battle_bench.py`, or on a
/// phone from Xcode with the same variables in the scheme:
///
///     BATTLE_BENCH=100              fights in a row
///     BATTLE_BENCH_FIGHTS=/…/f.json the recorded fights; without it `battle-bench-fights.json` of the
///                                   bundle's `NPC` folder (a phone cannot read the Mac's disk)
///     BATTLE_BENCH_NET=120          how long the server thinks, ms
///     BATTLE_BENCH_STOPS=2,100      after these fights it stands still until the file named by
///     BATTLE_BENCH_ACK=/…/ack       holds the fight's number: `leaks` and `heap` look at it meanwhile
///
/// The player it plays throws after a beat, spends his Focus as the record says and presses FIGHT.
/// Every fight prints one `[bench] {…}` line, the end one more with all of them together:
///
///   • frames: the gaps between two ticks of the display link, by part of the fight. A phone shows
///     them as they are; a simulator's own frames are worth only their long gaps (a blocked main thread);
///   • main: the main thread's own processor time in a frame. It does not depend on who else is on
///     the Mac, so two builds can be compared by it;
///   • cpu: seconds of all threads for a second of the fight, what heats a phone and eats its battery;
///   • reaction: from a press to the end of the pass that draws its answer;
///   • bodies: how many times the big views were worked out anew (`BodyCount`);
///   • memory, heat and whoever did not leave with his fight.
struct BattleBenchView: View {
    static let count = ProcessInfo.processInfo.environment["BATTLE_BENCH"].flatMap(Int.init)
    static var isOn: Bool { count != nil }

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: DiceBattleViewModel?
    @State private var number = 0
    @State private var report: [String] = []
    @State private var meter = BattleMeter()
    @State private var watched: [Watched] = []

    /// Somebody who has to go when his fight is over.
    private struct Watched {
        weak var object: AnyObject?
        let name: String
        let fight: Int
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let vm {
                DiceBattleView(vm: vm).id(number)
            }
            if !report.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                        ForEach(report, id: \.self) { Text($0).font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.textPrimary) }
                    }
                    .padding(LayoutConstants.screenPadding)
                }
            }
        }
        .task { await run() }
    }

    private func run() async {
        UIApplication.shared.isIdleTimerDisabled = true
        MockData.injectIntoAppState(appState)
        TutorialManager.shared.skipAll()
        guard let fights = BenchFight.load(), !fights.isEmpty else { return Self.say(["error": "no fights to play"]) }
        let total = Self.count ?? 1
        // The launch has its own work to finish.
        await pause(3)
        meter.start()
        Self.say(["begin": total, "footprint": BattleMeter.footprint(), "phone": UIDevice.current.name,
                  "system": UIDevice.current.systemVersion, "scale": UIScreen.main.scale, "hz": UIScreen.main.maximumFramesPerSecond])
        var broken = 0
        for i in 0..<total {
            number = i + 1
            if let error = await fight(fights[i % fights.count]) {
                broken += 1
                Self.say(["fight": number, "error": error])
                vm?.cancel()
                vm = nil
                await pause(2)
                if broken >= 5 { break }
            }
            await stand()
        }
        finish(broken: broken)
    }

    // MARK: One fight

    /// Plays one fight to its end; the reason when it could not.
    private func fight(_ fight: BenchFight) async -> String? {
        BenchServer.open(fight)
        meter.open()
        let hero = FighterProfile(snapshot: fight.attacker), rival = FighterProfile(snapshot: fight.defender)
        let model = DiceBattleViewModel(
            appState: appState, attackerCharacterId: fight.attacker.id, defenderCharacterId: fight.defender.id,
            attackerMaxHp: fight.attacker.maxHp, defenderMaxHp: fight.defender.maxHp,
            opponentType: fight.isBoss ? .dungeonBoss : .pvp, dungeonRunId: fight.isBoss ? "bench" : nil,
            attackerProfile: hero, defenderProfile: rival
        )
        let began = CACurrentMediaTime()
        meter.part = .opening
        vm = model
        guard await until(30, { model.awaitingThrow && model.match != nil && !model.versusBeat }) else {
            return "never opened: \(model.phase)"
        }
        let opened = CACurrentMediaTime() - began
        watch(model)
        var clashes: [Double] = []

        for (i, round) in fight.rounds.enumerated() {
            meter.part = .throwing
            await pause(0.35)
            await react("throw") { model.table?.throwNow() }
            guard await until(20, { model.phase.isDeciding }) else { return "round \(i + 1): the dice never lay, \(model.phase)" }
            meter.part = .choice
            if let face = round.face {
                guard await until(6, { model.choosing }) else { return "round \(i + 1): no window to choose in" }
                await pause(0.5)
                await react("choose") { model.choose(.attack, face: face) }
                await pause(0.3)
                guard model.pick != nil else { return "round \(i + 1): the face was refused" }
            } else if round.act != nil {
                guard await until(6, { model.choosing }) else { return "round \(i + 1): no window to reroll in" }
                await pause(0.5)
                await react("reroll") { model.reroll(.attack) }
                guard await until(10, { model.phase.isDeciding && model.hasActed }) else { return "round \(i + 1): the reroll never came" }
                await pause(0.3)
            } else {
                // The window opens by itself, or the round is fought without it.
                _ = await until(4) { model.choosing || !model.phase.isDeciding }
                if model.choosing { await pause(0.5) }
            }
            let struck = CACurrentMediaTime()
            if model.phase.isDeciding { await react("fight") { model.fight() } }
            meter.part = .clash
            let next = i + 2
            guard await until(90, { model.finale != nil || (model.awaitingThrow && model.round == next) || Self.isOver(model.phase) })
            else { return "round \(i + 1): the clash never ended, \(model.phase)" }
            clashes.append(CACurrentMediaTime() - struck)
            if model.finale != nil { break }
            if case .error(let message) = model.phase { return "round \(i + 1): \(message)" }
        }

        meter.part = .finale
        let fell = CACurrentMediaTime()
        guard await until(60, { Self.isOver(model.phase) }) else { return "the end never came, \(model.phase)" }
        let ended = CACurrentMediaTime() - fell
        if case .error(let message) = model.phase { return "the end: \(message)" }
        meter.part = .between
        model.cancel()
        vm = nil
        await pause(1.5)
        meter.close()
        let left = watched.filter { $0.object != nil }
        Self.say([
            "fight": number, "boss": fight.isBoss, "rounds": clashes.count, "opening": opened.rounded3,
            "clash": (clashes.reduce(0, +) / Double(max(1, clashes.count))).rounded3, "end": ended.rounded3,
            "parts": meter.fight.mapValues(\.summary), "footprint": BattleMeter.footprint(), "peak": meter.peak.rounded(),
            "heat": ProcessInfo.processInfo.thermalState.rawValue, "bodies": BodyCount.take(),
            "stayed": Dictionary(grouping: left, by: \.name).mapValues(\.count),
        ])
        return nil
    }

    /// Somebody from outside looks at the app between two fights.
    private func stand() async {
        let environment = ProcessInfo.processInfo.environment
        guard let stops = environment["BATTLE_BENCH_STOPS"], let ack = environment["BATTLE_BENCH_ACK"],
              stops.split(separator: ",").contains(where: { Int($0) == number }) else { return }
        await pause(3)
        Self.say(["stop": number, "footprint": BattleMeter.footprint()])
        let isSeen = { (try? String(contentsOfFile: ack, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } == number }
        _ = await until(600, isSeen)
    }

    private static func isOver(_ phase: DiceBattleViewModel.Phase) -> Bool {
        switch phase {
        case .finished, .error, .unavailable: return true
        default: return false
        }
    }

    /// The model, its table and the two 3D views have to be gone a moment after the fight.
    private func watch(_ model: DiceBattleViewModel) {
        watched.removeAll { $0.object == nil }
        watched.append(Watched(object: model, name: "model", fight: number))
        if let table = model.table { watched.append(Watched(object: table, name: "table", fight: number)) }
        if let stands = model.stands { watched.append(Watched(object: stands, name: "stands", fight: number)) }
        for view in Self.views3D() where !watched.contains(where: { $0.object === view }) {
            watched.append(Watched(object: view, name: view is ARView ? "arview" : "scnview", fight: number))
        }
    }

    private static func views3D() -> [UIView] {
        func inside(_ view: UIView) -> [UIView] {
            (view is ARView || view is SCNView ? [view] : []) + view.subviews.flatMap(inside)
        }
        return UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).flatMap(inside)
    }

    private func finish(broken: Int) {
        meter.stop()
        let all = meter.all.mapValues(\.summary)
        let reactions = meter.reactions.mapValues { Spread($0).summary }
        Self.say(["end": number, "broken": broken, "parts": all, "reactions": reactions, "footprint": BattleMeter.footprint()])
        report = ["\(number) fights, \(broken) broken"]
            + BattleMeter.Part.allCases.compactMap { part in all[part.rawValue].map { "\(part.rawValue): \($0)" } }
            + reactions.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }
    }

    // MARK: Hands

    /// A press, and how long its answer takes to be drawn.
    private func react(_ name: String, _ press: () -> Void) async {
        let start = CACurrentMediaTime()
        press()
        await meter.nextPass()
        meter.reactions[name, default: []].append((meter.lastPass - start) * 1000)
    }

    private func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    private func until(_ seconds: Double, _ isTrue: () -> Bool) async -> Bool {
        let end = CACurrentMediaTime() + seconds
        while !isTrue() {
            guard CACurrentMediaTime() < end, !Task.isCancelled else { return false }
            try? await Task.sleep(for: .milliseconds(16))
        }
        return true
    }

    private static func say(_ line: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: line, options: .sortedKeys) else { return }
        // Unbuffered: the watcher reads line by line.
        FileHandle.standardOutput.write(Data("[bench] ".utf8) + data + Data("\n".utf8))
    }
}

private extension Double {
    var rounded3: Double { (self * 1000).rounded() / 1000 }
}

/// How many times a view was worked out anew. One line at the top of its body:
/// `let _ = BodyCount.add("fight")`, Debug only.
@MainActor
enum BodyCount {
    private static var counts: [String: Int] = [:]

    static func add(_ name: String) { counts[name, default: 0] += 1 }

    static func take() -> [String: Int] {
        defer { counts = [:] }
        return counts
    }
}

// MARK: - The scales

/// Many numbers, told by a few of them.
struct Spread {
    private let sorted: [Double]
    init(_ list: [Double]) { sorted = list.sorted() }

    func at(_ share: Double) -> Double {
        sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * share))]
    }
    var summary: [String: Double] {
        ["n": Double(sorted.count), "p50": at(0.5).rounded3, "p95": at(0.95).rounded3, "p99": at(0.99).rounded3, "max": (sorted.last ?? 0).rounded3]
    }
}

@MainActor
final class BattleMeter: NSObject {
    enum Part: String, CaseIterable { case opening, throwing, choice, clash, finale, between }

    struct Tally {
        /// Between two frames, ms.
        var gaps: [Double] = []
        /// The main thread's processor time in a frame, ms.
        var main: [Double] = []
        /// Processor time of all threads and the clock's, s.
        var cpu = 0.0, wall = 0.0

        var summary: [String: Any] {
            let late = gaps.filter { $0 > 25 }
            return ["frame": Spread(gaps).summary, "main": Spread(main).summary,
                    "late": late.count, "over50": gaps.filter { $0 > 50 }.count, "over100": gaps.filter { $0 > 100 }.count,
                    // How much of a second is spent waiting for a frame that did not come.
                    "hitch": wall > 0 ? (late.reduce(0) { $0 + $1 - 16.7 } / wall).rounded3 : 0,
                    "heavy": main.filter { $0 > 16.7 }.count,
                    "cpu": wall > 0 ? (cpu / wall).rounded3 : 0, "wall": wall.rounded3]
        }

        static func += (a: inout Tally, b: Tally) {
            a.gaps += b.gaps
            a.main += b.main
            a.cpu += b.cpu
            a.wall += b.wall
        }
    }

    var part = Part.between { didSet { if part != oldValue { cut(oldValue) } } }
    var reactions: [String: [Double]] = [:]
    /// This fight, and all of them.
    private(set) var fight: [String: Tally] = [:]
    private(set) var all: [String: Tally] = [:]
    /// The most memory a fight has held, MB.
    private(set) var peak = 0.0
    /// When the run loop last had nothing more to do: what it was asked for is on its way to the screen.
    private(set) var lastPass = 0.0

    private var link: CADisplayLink?
    private var observer: CFRunLoopObserver?
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var lastStamp = 0.0, lastMain = 0.0
    private var cutWall = 0.0, cutCpu = 0.0
    private var ticks = 0

    func start() {
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        // After everybody, Core Animation's commit too.
        let observer = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, CFRunLoopActivity.beforeWaiting.rawValue, true, CFIndex.max) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.passed() }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        self.observer = observer
    }

    func stop() {
        link?.invalidate()
        link = nil
        if let observer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes) }
    }

    func open() {
        fight = [:]
        peak = 0
        cutWall = CACurrentMediaTime()
        cutCpu = Self.cpu()
    }

    func close() {
        cut(part)
        for (name, tally) in fight { all[name, default: Tally()] += tally }
    }

    func nextPass() async {
        await withCheckedContinuation { waiters.append($0) }
    }

    private func passed() {
        lastPass = CACurrentMediaTime()
        guard !waiters.isEmpty else { return }
        let woken = waiters
        waiters = []
        woken.forEach { $0.resume() }
    }

    private func cut(_ old: Part) {
        let now = CACurrentMediaTime(), cpu = Self.cpu()
        fight[old.rawValue, default: Tally()].wall += now - cutWall
        fight[old.rawValue, default: Tally()].cpu += cpu - cutCpu
        cutWall = now
        cutCpu = cpu
    }

    @objc private func tick(_ link: CADisplayLink) {
        let main = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1e6
        defer {
            lastStamp = link.timestamp
            lastMain = main
        }
        ticks += 1
        if ticks % 30 == 0 { peak = max(peak, Self.footprint()) }
        guard lastStamp > 0 else { return }
        fight[part.rawValue, default: Tally()].gaps.append((link.timestamp - lastStamp) * 1000)
        fight[part.rawValue, default: Tally()].main.append(main - lastMain)
    }

    /// Processor time of the whole app since its start, s.
    private static func cpu() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1e6
    }

    /// What the system counts against the app, MB: past its limit the app is killed.
    static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let answer = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return answer == KERN_SUCCESS ? (Double(info.phys_footprint) / 1_048_576).rounded() : 0
    }
}

// MARK: - The recorded server

/// One fight as the routes answered it, each answer kept as it goes over the wire.
struct BenchFight: Sendable {
    struct Round: Sendable {
        /// The zone the player buys, sent with FIGHT.
        let face: Int?
        /// What a reroll before FIGHT is answered with.
        let act: Data?
        let answer: Data
    }

    let isBoss: Bool
    let attacker: InteractiveCharacterSnapshot
    let defender: InteractiveCharacterSnapshot
    let start: Data
    let rounds: [Round]
    let complete: Data

    static func load() -> [BenchFight]? {
        let path = ProcessInfo.processInfo.environment["BATTLE_BENCH_FIGHTS"]
        let url = path.map { URL(fileURLWithPath: $0) }
            ?? Bundle.main.url(forResource: "battle-bench-fights", withExtension: "json", subdirectory: "NPC")
        guard let url, let data = try? Data(contentsOf: url),
              let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        func pack(_ value: Any?) -> Data? { value.flatMap { try? JSONSerialization.data(withJSONObject: $0) } }
        return list.compactMap { one in
            guard let start = one["start"] as? [String: Any], let opening = pack(start), let complete = pack(one["complete"]),
                  let attacker = pack(start["attacker"]).flatMap({ try? decoder.decode(InteractiveCharacterSnapshot.self, from: $0) }),
                  let defender = pack(start["defender"]).flatMap({ try? decoder.decode(InteractiveCharacterSnapshot.self, from: $0) }),
                  let rounds = one["rounds"] as? [[String: Any]] else { return nil }
            return BenchFight(
                isBoss: one["boss"] as? Bool ?? false, attacker: attacker, defender: defender, start: opening,
                rounds: rounds.compactMap { round in
                    guard let answer = pack(round["answer"]) else { return nil }
                    let change = round["change"] as? [String: Any], action = change?["action"] as? [String: Any]
                    let isSet = action?["type"] as? String == "set"
                    return Round(face: isSet ? action?["face"] as? Int : nil, act: isSet ? nil : pack(change?["answer"]), answer: answer)
                },
                complete: complete
            )
        }
    }
}

/// Stands where the server stands (`APIClient`'s session) and gives the recorded answers.
final class BenchServer: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var fight: BenchFight?
    private nonisolated(unsafe) static var round = 0
    private static let thinks = (ProcessInfo.processInfo.environment["BATTLE_BENCH_NET"].flatMap(Double.init) ?? 120) / 1000
    private static let line = DispatchQueue(label: "bench.server", qos: .userInitiated)

    static func open(_ next: BenchFight) {
        lock.withLock {
            fight = next
            round = 0
        }
    }

    private static func answer(_ path: String) -> Data? {
        lock.withLock {
            guard let fight else { return nil }
            if path.hasSuffix("/pvp/match/start") { return fight.start }
            if path.hasSuffix("/pvp/match/complete") { return fight.complete }
            guard round < fight.rounds.count else { return nil }
            if path.hasSuffix("/pvp/dice/act") { return fight.rounds[round].act }
            guard path.hasSuffix("/pvp/dice/resolve") else { return nil }
            defer { round += 1 }
            return fight.rounds[round].answer
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let body = Self.answer(url.path)
        Self.line.asyncAfter(deadline: .now() + Self.thinks) { [self] in
            guard let head = HTTPURLResponse(url: url, statusCode: body == nil ? 404 : 200, httpVersion: "HTTP/1.1",
                                             headerFields: ["Content-Type": "application/json"]) else { return }
            client?.urlProtocol(self, didReceive: head, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body ?? Data(#"{"error":"nothing recorded"}"#.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }
}
#endif
