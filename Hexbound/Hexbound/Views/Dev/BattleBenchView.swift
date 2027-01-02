#if DEBUG
import RealityKit
import SceneKit
import SwiftUI

// MARK: - The battle bench

/// Fights whole duels by itself, one after another, and weighs them: the real screen, the real
/// model and the real requests, answered by fights the server's engine has fought
/// (`backend/scripts/battle-bench-fights.ts`). Started by `Hexbound/scripts/battle_bench.py`; on a phone
/// by the switch in Settings → Developer, or from Xcode with the same variables in the scheme:
///
///     BATTLE_BENCH=100              fights in a row
///     BATTLE_BENCH_FROM=1           the first of them
///     BATTLE_BENCH_FIGHTS=/…/f.json the recorded fights; without it the five every debug build carries
///                                   (`battle-bench-fights.json`: a phone cannot read the Mac's disk)
///     BATTLE_BENCH_NET=120          how long the server thinks, ms
///     BATTLE_BENCH_STOPS=2,100      after these fights it stands still until the file named by
///     BATTLE_BENCH_ACK=/…/ack       holds the fight's number: `leaks` and `heap` look at it meanwhile
///     BATTLE_BENCH_CENSUS=1         counts the layers four times a second (`LayerCensus`)
///     BATTLE_BENCH_STALLS=1         asks who works on the main thread in its longest frames (`StallWatch`).
///                                   Neither of the two in a run whose times are compared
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
///   • sounds: from the call to the moment the sound is on its way, ms;
///   • bodies: how many times the big views were worked out anew (`BodyCount`);
///   • gpu: what the layers ask of it: how many are drawn aside before they are laid on the screen (a
///     filter, a mask, a shadow without an outline), and how many megapixels that is;
///   • memory, heat and whoever did not leave with his fight.
struct BattleBenchView: View {
    /// Asked for by the launch, or on the phone itself (Settings → Developer): then for the next launch alone.
    static let count: Int? = {
        if let asked = ProcessInfo.processInfo.environment["BATTLE_BENCH"].flatMap(Int.init) { return asked }
        let asked = wish
        wish = 0
        return asked > 0 ? asked : nil
    }()
    static var isOn: Bool { count != nil }

    /// How many fights the next launch shall play by itself.
    static var wish: Int {
        get { UserDefaults.standard.integer(forKey: "battle_bench_wish") }
        set { UserDefaults.standard.set(newValue, forKey: "battle_bench_wish") }
    }

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: DiceBattleViewModel?
    @State private var number = 0
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    /// What a person reads on the phone when all is fought.
    @State private var report: [String] = []
    /// The phone before the first fight: what it had in memory, how warm it was, its battery.
    @State private var before: (memory: Double, heat: ProcessInfo.ThermalState, battery: Float) = (0, .nominal, 0)
    @State private var meter = BattleMeter()
    @State private var watched: [Watched] = []
    /// A line a fight for the report.
    @State private var byFight: [String] = []
    @State private var wasRecorded = false
    /// The frames' gaps of the fights drawn as finely as the screen can, and as the settings say.
    @State private var gapsFull: [Double] = []
    @State private var gapsSet: [Double] = []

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
                    VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                        ForEach(report, id: \.self) { Text($0).font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.textPrimary) }
                        Button(language("Copy", "Скопировать")) { UIPasteboard.general.string = report.joined(separator: "\n") }
                            .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
                        Text(language("Close the game and open it again to play on", "Закрой игру и открой снова, чтобы играть дальше"))
                            .font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.textSecondary)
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
        #if targetEnvironment(simulator)
        // It is remembered: a phone's own hero keeps his lessons.
        TutorialManager.shared.skipAll()
        #endif
        // What the launch warms up for the fights (`HexboundApp`): the rest of it stays out of the bench.
        SFXManager.shared.preloadUI()
        HapticManager.prepareAll()
        DiceThrowLibrary.shared.prewarm()
        guard let fights = BenchFight.load(), !fights.isEmpty else { return Self.say(["error": "no fights to play"]) }
        let total = Self.count ?? 1
        let first = (ProcessInfo.processInfo.environment["BATTLE_BENCH_FROM"].flatMap(Int.init) ?? 1) - 1
        // The launch has its own work to finish.
        await pause(3)
        meter.start()
        SFXPlaybackEngine.onStart = { SoundMeter.add($0) }
        UIDevice.current.isBatteryMonitoringEnabled = true
        before = (BattleMeter.footprint(), ProcessInfo.processInfo.thermalState, UIDevice.current.batteryLevel)
        Self.say(["begin": total, "footprint": BattleMeter.footprint(), "phone": UIDevice.current.name,
                  "system": UIDevice.current.systemVersion, "scale": UIScreen.main.scale, "hz": UIScreen.main.maximumFramesPerSecond])
        var broken = 0
        for i in 0..<total {
            number = i + 1
            if let error = await fight(fights[(first + i) % fights.count]) {
                broken += 1
                Self.say(["fight": number, "error": error, "parts": meter.fight.mapValues(\.summary)])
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
        // In turns, so that heat and the five recorded fights are shared out evenly.
        let isFull = number % 2 == 1
        #if !targetEnvironment(simulator)
        GraphicsLoad.benchPixels = isFull ? UIScreen.main.scale : nil
        #endif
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
            guard await throwDice(model) else { return "round \(i + 1): the dice were never thrown, \(model.phase)" }
            guard await until(60, { model.phase.isDeciding }) else { return "round \(i + 1): the dice never lay, \(model.phase)" }
            meter.part = .choice
            if let face = round.face {
                guard await until(20, { model.choosing }) else { return "round \(i + 1): no window to choose in" }
                await pause(0.5)
                await react("choose") { model.choose(.attack, face: face) }
                await pause(0.3)
                guard model.pick != nil else { return "round \(i + 1): the face was refused" }
            } else if round.act != nil {
                guard await until(20, { model.choosing }) else { return "round \(i + 1): no window to reroll in" }
                await pause(0.5)
                await react("reroll") { model.reroll(.attack) }
                guard await until(60, { model.phase.isDeciding && model.hasActed }) else { return "round \(i + 1): the reroll never came" }
                await pause(0.3)
            } else {
                // The window opens by itself, or the round is fought without it.
                _ = await until(5) { model.choosing || !model.phase.isDeciding }
                if model.choosing { await pause(0.5) }
            }
            let struck = CACurrentMediaTime()
            if model.phase.isDeciding { await react("fight") { model.fight() } }
            meter.part = .clash
            let next = i + 2
            guard await until(240, { model.finale != nil || (model.awaitingThrow && model.round == next) || Self.isOver(model.phase) })
            else { return "round \(i + 1): the clash never ended, \(model.phase)" }
            clashes.append(CACurrentMediaTime() - struck)
            if model.finale != nil { break }
            if case .error(let message) = model.phase { return "round \(i + 1): \(message)" }
        }

        meter.part = .finale
        let fell = CACurrentMediaTime()
        guard await until(120, { Self.isOver(model.phase) }) else { return "the end never came, \(model.phase)" }
        let ended = CACurrentMediaTime() - fell
        if case .error(let message) = model.phase { return "the end: \(message)" }
        meter.part = .between
        model.cancel()
        vm = nil
        await pause(1.5)
        meter.close()
        let left = watched.filter { $0.object != nil }
        let gaps: [Double] = meter.fight.filter { $0.key != BattleMeter.Part.between.rawValue }.values.flatMap(\.gaps)
        byFight.append("  \(number)\(fight.isBoss ? language(" (boss)", " (босс)") : ""): \(Self.inTime(gaps)), \(Int(gaps.max() ?? 0)) \(language("ms", "мс")), \(heat(ProcessInfo.processInfo.thermalState))")
        if isFull { gapsFull += gaps } else { gapsSet += gaps }
        if UIScreen.main.isCaptured { wasRecorded = true }
        Self.say([
            "fight": number, "boss": fight.isBoss, "rounds": clashes.count, "opening": opened.rounded3,
            "clash": (clashes.reduce(0, +) / Double(max(1, clashes.count))).rounded3, "end": ended.rounded3,
            "parts": meter.fight.mapValues(\.summary), "footprint": BattleMeter.footprint(), "peak": meter.peak.rounded(),
            "heat": ProcessInfo.processInfo.thermalState.rawValue, "bodies": BodyCount.take(),
            "stayed": Dictionary(grouping: left, by: \.name).mapValues(\.count), "sounds": SoundMeter.take().summary,
        ])
        for stall in meter.takeStalls(40) { Self.say(stall) }
        return nil
    }

    /// Between two rounds the table first puts the dice back in the trays, and hears no throw until they lie there.
    private func throwDice(_ model: DiceBattleViewModel) async -> Bool {
        guard let overlay = (model.table as? DiceTableScene)?.overlay,
              await until(30, { model.awaitingThrow && overlay.awaitingThrow }) else { return false }
        await pause(0.35)
        await react("throw") { model.table?.throwNow() }
        return await until(60, { !overlay.awaitingThrow })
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
        report = told(broken: broken)
    }

    /// The run in a person's words: what a phone shows is what counts, and only a phone knows it.
    private func told(broken: Int) -> [String] {
        let fought = meter.all.filter { $0.key != BattleMeter.Part.between.rawValue }.values
        let gaps: [Double] = fought.flatMap(\.gaps)
        let main = Spread(fought.flatMap(\.main))
        let ms = language("ms", "мс")
        var lines = ["\(Self.model), iOS \(UIDevice.current.systemVersion), v\(AppConstants.appVersion) (\(AppConstants.buildNumber))"]
        lines.append(language("Fights: \(number), broken: \(broken)", "Боёв: \(number), сорвалось: \(broken)"))
        let inTime = Self.inTime(gaps), longest = Int(gaps.max() ?? 0), over50 = gaps.filter { $0 > 50 }.count
        lines.append(language("Frames in time: \(inTime), the longest \(longest) \(ms)", "Кадров вовремя: \(inTime), самый долгий \(longest) \(ms)"))
        lines.append(language("Over 50 ms: \(over50) of \(gaps.count)", "Дольше 50 мс: \(over50) из \(gaps.count)"))
        let work = String(format: "%.1f · %.1f · %.1f · %.1f", main.at(0.5), main.at(0.95), main.at(0.99), main.at(1))
        lines.append(language("Main thread a frame: \(work) \(ms)", "Главный поток на кадр: \(work) \(ms)"))
        let names: [(BattleMeter.Part, String)] = [
            (.opening, language("opening", "открытие")), (.throwing, language("throw", "бросок")), (.choice, language("choice", "выбор")),
            (.clash, language("clash", "удары")), (.finale, language("end", "финал")),
        ]
        for (part, name) in names {
            guard let tally = meter.all[part.rawValue] else { continue }
            let cores = Int((100 * tally.cpu / max(0.001, tally.wall)).rounded()), worst = Int(tally.gaps.max() ?? 0)
            lines.append("  \(name): \(Self.inTime(tally.gaps)), \(worst) \(ms), CPU \(cores)%")
        }
        #if !targetEnvironment(simulator)
        func slow(_ gaps: [Double]) -> String { "\(Self.inTime(gaps)), >50: \(gaps.filter { $0 > 50 }.count)" }
        let full = String(format: "%.1f", UIScreen.main.scale), set = String(format: "%.1f", GraphicsLoad.pixelsPerPoint)
        lines.append(language("Table at \(full)x, odd fights: \(slow(gapsFull))", "Стол \(full)x, нечётные бои: \(slow(gapsFull))"))
        lines.append(language("Table at \(set)x, even fights: \(slow(gapsSet))", "Стол \(set)x, чётные бои: \(slow(gapsSet))"))
        #endif
        lines.append(language("Fight by fight:", "По боям:"))
        lines += byFight
        for (name, list) in meter.reactions.sorted(by: { $0.key < $1.key }) {
            let all = Spread(list), usual = Int(all.at(0.5).rounded()), worst = Int(all.at(1).rounded())
            lines.append("  \(name): \(usual) · \(worst) \(ms)")
        }
        let memory = "\(Int(before.memory)) → \(Int(BattleMeter.footprint()))"
        lines.append(language("Memory: \(memory) MB", "Память: \(memory) МБ"))
        let warmth = heat(before.heat) + " → " + heat(ProcessInfo.processInfo.thermalState)
        lines.append(language("Heat: \(warmth)", "Нагрев: \(warmth)"))
        let battery = "\(Int((before.battery * 100).rounded())) → \(Int((UIDevice.current.batteryLevel * 100).rounded()))%"
        lines.append(language("Battery: \(battery)", "Батарея: \(battery)"))
        if wasRecorded { lines.append(language("The screen was being recorded: the numbers are worse than the game", "Шла запись экрана: цифры хуже, чем игра")) }
        let stayed = watched.filter { $0.object != nil }.count
        lines.append(language("Stayed after their fight: \(stayed)", "Не ушли после боя: \(stayed)"))
        return lines
    }

    private static func inTime(_ gaps: [Double]) -> String {
        String(format: "%.2f%%", 100 * Double(gaps.filter { $0 <= 25 }.count) / Double(max(1, gaps.count)))
    }

    private func heat(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return language("cool", "холодный")
        case .fair: return language("warm", "тёплый")
        case .serious: return language("hot", "горячий")
        case .critical: return language("too hot", "перегрет")
        @unknown default: return "?"
        }
    }

    /// `iPhone18,2`.
    private static let model: String = {
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix(while: { $0 != 0 }), as: UTF8.self) }
    }()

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

/// Sounds start on their own queue.
enum SoundMeter {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var list: [Double] = []

    static func add(_ milliseconds: Double) { lock.withLock { list.append(milliseconds) } }

    static func take() -> Spread {
        lock.withLock {
            defer { list = [] }
            return Spread(list)
        }
    }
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
        var census: [LayerCensus] = []
        /// Pictures drawn before they were ready (`DuelArt`).
        var missed: [String: Int] = [:]

        var summary: [String: Any] {
            let late = gaps.filter { $0 > 25 }
            var all = times(late)
            if !census.isEmpty { all["gpu"] = LayerCensus.summary(of: census) }
            if !missed.isEmpty { all["missed"] = missed }
            return all
        }

        private func times(_ late: [Double]) -> [String: Any] {
            ["frame": Spread(gaps).summary, "main": Spread(main).summary,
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
            a.census += b.census
            a.missed.merge(b.missed, uniquingKeysWith: +)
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
    private var lastStamp = 0.0, lastMain = 0.0, lastTick = 0.0
    private var cutWall = 0.0, cutCpu = 0.0
    private var ticks = 0
    private var watch: StallWatch?
    private var waker: CFRunLoopObserver?
    private var stalls: [(part: String, gap: Double, work: Double, looks: [[UInt]])] = []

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
        guard StallWatch.isOn else { return }
        let watch = StallWatch()
        let waker = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, CFRunLoopActivity.afterWaiting.rawValue, true, CFIndex.min) { _, _ in
            watch.busySince.pointee = CACurrentMediaTime()
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), waker, .commonModes)
        self.waker = waker
        self.watch = watch
    }

    func stop() {
        link?.invalidate()
        link = nil
        watch?.stop()
        for observer in [observer, waker].compactMap({ $0 }) { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes) }
    }

    /// The frames of this fight that cost the main thread the most, and what it was seen doing in them.
    func takeStalls(_ most: Int) -> [[String: Any]] {
        defer { stalls = [] }
        var known: [UInt: String] = [:]
        return stalls.sorted { $0.work > $1.work }.prefix(most).map { stall in
            // Each name once, the stacks by its number.
            var names: [String] = [], numbers: [String: Int] = [:]
            let stacks = stall.looks.map { look in
                look.enumerated().map { place, address -> Int in
                    let name = known[address] ?? StallWatch.name(of: address, isReturn: place > 0)
                    known[address] = name
                    if let number = numbers[name] { return number }
                    numbers[name] = names.count
                    names.append(name)
                    return names.count - 1
                }
            }
            return ["late": stall.gap.rounded(), "work": stall.work.rounded(), "part": stall.part, "names": names, "stacks": stacks]
        }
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
        watch?.busySince.pointee = 0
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
        fight[old.rawValue, default: Tally()].missed.merge(DuelArt.takeMissed(), uniquingKeysWith: +)
        cutWall = now
        cutCpu = cpu
    }

    @objc private func tick(_ link: CADisplayLink) {
        let main = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1e6
        let now = CACurrentMediaTime()
        defer {
            lastStamp = link.timestamp
            lastMain = main
            lastTick = now
            // Every frame is asked for anew, also when the run loop has had no rest since the last one.
            if let watch, watch.busySince.pointee > 0 { watch.busySince.pointee = now }
        }
        // A frame's worth of work and more, whether or not the frame came late.
        if let watch, lastStamp > 0, main - lastMain > 16, stalls.count < 400 {
            stalls.append((part.rawValue, (link.timestamp - lastStamp) * 1000, main - lastMain, watch.looks(from: lastTick, to: now, most: 40)))
        }
        ticks += 1
        if ticks % 30 == 0 { peak = max(peak, Self.footprint()) }
        if ticks % 15 == 0, LayerCensus.isOn { fight[part.rawValue, default: Tally()].census.append(LayerCensus()) }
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

// MARK: - Who held the main thread

/// Looks at the main thread from another one, every other millisecond while it is at work longer than
/// it should be, so that a late frame can tell who held it. Unlike `sample` it works on a phone.
final class StallWatch: @unchecked Sendable {
    static let isOn = ProcessInfo.processInfo.environment["BATTLE_BENCH_STALLS"] != nil

    private struct Look { var time = 0.0; var depth = 0; var isAtWork = false }
    private static let deep = 96, room = 4096

    /// Since when the run loop has had no rest; 0 while it waits. The main thread writes it.
    let busySince = UnsafeMutablePointer<Double>.allocate(capacity: 1)
    private let main = mach_thread_self()
    private let taken = UnsafeMutablePointer<Look>.allocate(capacity: room)
    private let frames = UnsafeMutablePointer<UInt>.allocate(capacity: room * deep)
    private var next = 0
    private var isWatching = true

    /// Made on the main thread: that is the one it looks at.
    init() {
        busySince.initialize(to: 0)
        taken.initialize(repeating: Look(), count: Self.room)
        frames.initialize(repeating: 0, count: Self.room * Self.deep)
        let watcher = Thread { [self] in
            while isWatching {
                usleep(2000)
                let since = busySince.pointee, now = CACurrentMediaTime()
                guard since > 0, now - since > 0.006 else { continue }
                let slot = next % Self.room
                let works = isAtWork()
                let depth = look(into: frames + slot * Self.deep)
                taken[slot] = Look(time: now, depth: depth, isAtWork: works)
                next += 1
            }
        }
        watcher.qualityOfService = .userInteractive
        watcher.start()
    }

    func stop() { isWatching = false }

    /// Or it waits for somebody: on a simulator mostly for the GPU, which a phone does not make it wait for.
    private func isAtWork() -> Bool {
        var info = thread_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
        let answer = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                thread_info(main, thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
            }
        }
        return answer == KERN_SUCCESS && info.run_state == TH_STATE_RUNNING
    }

    /// The main thread stands still meanwhile, perhaps in the middle of `malloc`: nothing here may allocate.
    private func look(into stack: UnsafeMutablePointer<UInt>) -> Int {
        guard thread_suspend(main) == KERN_SUCCESS else { return 0 }
        defer { thread_resume(main) }
        var state = arm_thread_state64_t()
        var count = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / MemoryLayout<natural_t>.size)
        let answer = withUnsafeMutablePointer(to: &state) { pointer in
            pointer.withMemoryRebound(to: natural_t.self, capacity: Int(count)) {
                thread_get_state(main, thread_state_flavor_t(ARM_THREAD_STATE64), $0, &count)
            }
        }
        guard answer == KERN_SUCCESS else { return 0 }
        stack[0] = UInt(state.__pc)
        var depth = 1
        var frame = UInt(state.__fp)
        while depth < Self.deep, frame != 0, frame & 7 == 0 {
            // The caller's frame, and where it goes on.
            var pair: (UInt, UInt) = (0, 0)
            var read: vm_size_t = 0
            let answer = withUnsafeMutablePointer(to: &pair) {
                vm_read_overwrite(mach_task_self_, vm_address_t(frame), 16, vm_address_t(UInt(bitPattern: $0)), &read)
            }
            guard answer == KERN_SUCCESS, pair.1 != 0 else { break }
            // Without the signature a phone puts into the upper bits.
            stack[depth] = pair.1 & 0xF_FFFF_FFFF
            depth += 1
            guard pair.0 > frame else { break }
            frame = pair.0
        }
        return depth
    }

    /// Some of the stacks it was seen at work with between two moments, evenly spread.
    func looks(from: Double, to: Double, most: Int) -> [[UInt]] {
        let last = next
        let seen = (max(0, last - Self.room + 8)..<last).map { $0 % Self.room }
            .filter { taken[$0].time >= from && taken[$0].time <= to && taken[$0].depth > 0 && taken[$0].isAtWork }
        guard !seen.isEmpty else { return [] }
        let step = max(1, seen.count / most)
        return stride(from: 0, to: seen.count, by: step).prefix(most).map { i in
            Array(UnsafeBufferPointer(start: frames + seen[i] * Self.deep, count: taken[seen[i]].depth))
        }
    }

    static func name(of address: UInt, isReturn: Bool) -> String {
        var info = Dl_info()
        guard dladdr(UnsafeRawPointer(bitPattern: isReturn ? address - 1 : address), &info) != 0 else { return String(address, radix: 16) }
        let image = info.dli_fname.map { (String(cString: $0) as NSString).lastPathComponent } ?? "?"
        guard let name = info.dli_sname else { return "\(image) \(String(address - UInt(bitPattern: info.dli_fbase), radix: 16))" }
        return "\(image) \(String(cString: name))"
    }
}

// MARK: - What the layers ask of the GPU

/// The tree as Core Animation gets it. A simulator's GPU is not a phone's, but the tree is the same.
struct LayerCensus {
    static let isOn = ProcessInfo.processInfo.environment["BATTLE_BENCH_CENSUS"] != nil

    private(set) var layers = 0
    /// Drawn aside first, then laid on the screen: how many, how many megapixels, and why.
    private(set) var aside = 0, asidePixels = 0.0
    private(set) var why: [String: Double] = [:]
    /// Megapixels of pictures, colours and canvases laid over one another.
    private(set) var drawnPixels = 0.0
    /// The large ones among them, by what they are and how big.
    private(set) var large: [String: Double] = [:]
    /// Where on the screen each one that is drawn aside stands.
    private(set) var places: [String] = []

    @MainActor init() {
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows where !window.isHidden {
                count(window.layer, on: window.layer, scale: Double(window.screen.scale))
            }
        }
    }

    @MainActor private mutating func count(_ layer: CALayer, on screen: CALayer, scale: Double) {
        guard !layer.isHidden, layer.opacity > 0.004 else { return }
        layers += 1
        let seen = layer.convert(layer.bounds, to: screen).intersection(screen.bounds)
        let pixels = seen.isNull ? 0 : Double(seen.width * seen.height) * scale * scale / 1e6
        let kids = layer.sublayers ?? []
        if layer.contents != nil || layer.backgroundColor != nil || layer is CAGradientLayer || layer is CAMetalLayer {
            drawnPixels += pixels
            if pixels > 0.4 {
                large["\(Self.name(layer)) \(Int(seen.width))x\(Int(seen.height))\(layer.isOpaque ? " opaque" : "")", default: 0] += pixels
            }
        }
        var reasons = (layer.filters ?? []).map { "\($0)".split(separator: " ").first.map(String.init) ?? "filter" }
        if layer.mask != nil { reasons.append("mask") }
        if layer.shadowOpacity > 0, layer.shadowPath == nil { reasons.append("shadow") }
        if layer.masksToBounds, layer.cornerRadius > 0, !kids.isEmpty { reasons.append("round corners") }
        if layer.opacity < 0.996, layer.allowsGroupOpacity, kids.count > 1 { reasons.append("group opacity") }
        for reason in reasons {
            aside += 1
            asidePixels += pixels
            why[reason, default: 0] += pixels
            guard pixels > 0 else { continue }
            places.append("\(reason) \(Int(seen.minX)),\(Int(seen.minY)) \(Int(seen.width))x\(Int(seen.height)) \(Self.name(layer)) \(kids.count)")
            if pixels > 0.2 { large["aside for \(reason): \(Self.name(layer)) \(Int(seen.width))x\(Int(seen.height)) of \(kids.count)", default: 0] += pixels }
        }
        for kid in kids { count(kid, on: screen, scale: scale) }
    }

    @MainActor private static func name(_ layer: CALayer) -> String {
        layer.delegate.map { "\(type(of: $0))" } ?? "\(type(of: layer))"
    }

    static func summary(of list: [LayerCensus]) -> [String: Any] {
        var all: [String: Any] = [:]
        all["layers"] = Spread(list.map { Double($0.layers) }).summary
        all["aside"] = Spread(list.map { Double($0.aside) }).summary
        all["aside_mp"] = Spread(list.map { $0.asidePixels }).summary
        all["drawn_mp"] = Spread(list.map { $0.drawnPixels }).summary
        all["why_mp"] = mean(list.map { $0.why })
        all["large_mp"] = mean(list.map { $0.large })
        all["places"] = list.isEmpty ? [] : list[list.count / 2].places
        return all
    }

    /// Of every name, over all the counts.
    private static func mean(_ list: [[String: Double]]) -> [String: Double] {
        var sums: [String: Double] = [:]
        for one in list {
            for (name, value) in one { sums[name, default: 0] += value }
        }
        let count = Double(max(1, list.count))
        return sums.mapValues { ($0 / count * 100).rounded() / 100 }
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
        let url = path.map { URL(fileURLWithPath: $0) } ?? Bundle.main.url(forResource: "battle-bench-fights", withExtension: "json")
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
