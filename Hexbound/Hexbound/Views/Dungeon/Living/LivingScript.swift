import Foundation
import JavaScriptCore

// MARK: - The scripts of a world

/// Runs the world scripts (`Resources/LivingWorlds`): the engine `host.js`,
/// `core.js`, `rooms.js`, `game.js` and the world itself. They were written and
/// tuned as a page, a hundred boss entrances and ten ways of walking, and run
/// here word for word in JavaScriptCore; everything heavy is on this side:
/// Metal draws, vImage unpacks, AVAudioEngine plays.
///
/// iOS gives an app no JavaScript compiler. It is not needed: a frame of script
/// is about a millisecond even without one (measured 2026-12-24, Training Camp).
///
/// Main thread only.
@MainActor
final class LivingScript {
    /// What a world opens with.
    struct Opening {
        let dungeonId: String
        let slain: Int
        /// Whom, on a free lap: every place is open. nil: the first so many.
        var free: [Int]? = nil
        let isStill: Bool
        /// The long first look at the place.
        let showsFilm: Bool
        /// Said when the hero's own camp is tapped.
        let line: String
        /// The hero's wooden figure (`Character.figurineAsset`).
        let figurine: String
        /// What lies hidden at the ten places, nil where nothing does.
        var finds: [String?] = []
    }

    /// Fingers, as `touch` in game.js counts them.
    enum Touch: Int { case down, move, up, cancelled }

    /// name, text, number: see `tell` in game.js.
    var onTell: (String, String, Double) -> Void = { _, _, _ in }

    private let context: JSContext
    private let art: LivingArt
    private let sound: LivingSound
    private var functions: [String: JSValue] = [:]
    private var commands: JSValue?
    private var sprites: JSValue?
    private(set) var faults = 0

    private static let engine = ["host", "core", "rooms", "game"]

    static func hasWorld(_ dungeonId: String) -> Bool { url(dungeonId, "js", in: "worlds") != nil }

    private static func url(_ name: String, _ type: String, in folder: String? = nil) -> URL? {
        Bundle.main.url(forResource: name, withExtension: type,
                        subdirectory: ["LivingWorlds", folder].compactMap { $0 }.joined(separator: "/"))
    }

    init?(dungeonId: String, art: LivingArt, sound: LivingSound) {
        guard let context = JSContext() else { return nil }
        self.context = context
        self.art = art
        self.sound = sound
        context.name = "Living dungeon"
        context.exceptionHandler = { [weak self] _, error in
            MainActor.assumeIsolated { self?.noteFault(error?.toString() ?? "unknown", at: error?.objectForKeyedSubscript("stack")?.toString()) }
        }
        giveNative()
        for name in Self.engine {
            guard run(Self.url(name, "js")) else { return nil }
        }
        guard run(Self.url(dungeonId, "js", in: "worlds")), faults == 0 else { return nil }
        // `const` at the top of a script is no property of the global object.
        commands = context.evaluateScript("CMD")
        sprites = context.evaluateScript("SPR")
        guard commands?.isObject == true, sprites?.isObject == true else { return nil }
    }

    private func run(_ url: URL?) -> Bool {
        guard let url, let source = try? String(contentsOf: url, encoding: .utf8) else { return false }
        context.evaluateScript(source, withSourceURL: url)
        return faults == 0
    }

    private func noteFault(_ text: String, at stack: String?) {
        faults += 1
        #if DEBUG
        print("[LivingScript] \(text)\n\(stack ?? "")")
        #endif
    }

    // MARK: Talking to the scripts

    func open(_ opening: Opening) {
        guard let numbers = Self.url(opening.dungeonId, "json", in: "worlds"), let data = try? String(contentsOf: numbers, encoding: .utf8),
              let shared = Self.url("shared", "json"), let common = try? String(contentsOf: shared, encoding: .utf8)
        else {
            onTell("broken", "", 0)
            return
        }
        call("start", [
            "id": opening.dungeonId, "won": opening.slain, "still": opening.isStill, "film": opening.showsFilm,
            "line": opening.line, "data": data, "common": common,
            "finds": Self.list(opening.finds), "free": opening.free != nil, "slain": opening.free ?? [],
        ] as [String: Any])
    }

    /// Empty places as the scripts read them.
    static func list(_ things: [String?]) -> [Any] { things.map { $0 ?? NSNull() } }

    @discardableResult
    func call(_ name: String, _ arguments: Any...) -> JSValue? {
        function(name)?.call(withArguments: arguments)
    }

    func touch(_ kind: Touch, finger: Int, at point: CGPoint, time: TimeInterval) {
        call("touch", kind.rawValue, finger, Double(point.x), Double(point.y), time * 1000)
    }

    /// Does anything move fast enough to need sixty frames a second?
    var isLively: Bool { call("lively")?.toBool() ?? false }

    private func function(_ name: String) -> JSValue? {
        if let known = functions[name] { return known }
        guard let found = context.objectForKeyedSubscript(name), found.isObject else { return nil }
        functions[name] = found
        return found
    }

    /// One frame on: what it looks like is handed to `draw` and is gone after it.
    func frame(step: Double, draw: (LivingRenderer.Frame) -> Void) {
        guard let count = call("frame", step)?.toInt32(), count > 0,
              let list = floats(commands), Int(count) <= list.count, list.count > 4,
              let quads = floats(sprites)
        else { return }
        let used = min(quads.count, max(0, Int(list[4].isFinite ? list[4] : 0)) * 16)
        draw(LivingRenderer.Frame(commands: UnsafeBufferPointer(rebasing: list[0..<Int(count)]),
                                  sprites: UnsafeBufferPointer(rebasing: quads[0..<used])))
    }

    /// The memory of a Float32Array. Good until the next call into the scripts.
    private func floats(_ value: JSValue?) -> UnsafeBufferPointer<Float>? {
        guard let value, let object = JSValueToObject(context.jsGlobalContextRef, value.jsValueRef, nil) else { return nil }
        let reference = context.jsGlobalContextRef
        guard let bytes = JSObjectGetTypedArrayBytesPtr(reference, object, nil) else { return nil }
        let count = JSObjectGetTypedArrayLength(reference, object, nil)
        let offset = JSObjectGetTypedArrayByteOffset(reference, object, nil)
        return UnsafeBufferPointer(start: (bytes + offset).assumingMemoryBound(to: Float.self), count: count)
    }

    // MARK: What the scripts may call

    private func giveNative() {
        let native = JSValue(newObjectIn: context)
        let load: @convention(block) (Int, String, String, [NSNumber]) -> Void = { [weak self] id, kind, name, numbers in
            MainActor.assumeIsolated { self?.load(id, kind, name, numbers.map(\.intValue)) }
        }
        let drop: @convention(block) (Int) -> Void = { [weak self] number in
            MainActor.assumeIsolated { self?.art.drop(number) }
        }
        let tidy: @convention(block) () -> Void = { [weak self] in
            MainActor.assumeIsolated { self?.art.tidy() }
        }
        let play: @convention(block) (String, Double, Double, Double, Double) -> Void = { [weak self] name, volume, pan, rate, delay in
            MainActor.assumeIsolated { self?.sound.play(name, volume: volume, pan: pan, rate: rate, delay: delay) }
        }
        let loop: @convention(block) (String, Double, Double) -> Void = { [weak self] name, gain, seconds in
            MainActor.assumeIsolated { self?.sound.loop(name, gain: gain, seconds: seconds) }
        }
        let warm: @convention(block) ([String]) -> Void = { [weak self] names in
            MainActor.assumeIsolated { self?.sound.warm(names) }
        }
        let thud: @convention(block) (Double, Double) -> Void = { [weak self] force, pitch in
            MainActor.assumeIsolated { self?.sound.thud(force: force, pitch: pitch) }
        }
        let tell: @convention(block) (String, String, Double) -> Void = { [weak self] name, text, number in
            MainActor.assumeIsolated { self?.told(name, text, number) }
        }
        // A Swift block has to be handed over as the object it is.
        let blocks: [String: AnyObject] = [
            "load": unsafeBitCast(load, to: AnyObject.self), "drop": unsafeBitCast(drop, to: AnyObject.self),
            "tidy": unsafeBitCast(tidy, to: AnyObject.self), "play": unsafeBitCast(play, to: AnyObject.self),
            "loop": unsafeBitCast(loop, to: AnyObject.self), "warm": unsafeBitCast(warm, to: AnyObject.self),
            "thud": unsafeBitCast(thud, to: AnyObject.self), "tell": unsafeBitCast(tell, to: AnyObject.self),
        ]
        for (name, block) in blocks { native?.setObject(block, forKeyedSubscript: name as NSString) }
        context.setObject(native, forKeyedSubscript: "NATIVE" as NSString)
    }

    private func told(_ name: String, _ text: String, _ number: Double) {
        switch name {
        case "error": noteFault(text, at: nil)
        case "log":
            #if DEBUG
            print("[LivingScript] \(text)")
            #endif
        default: onTell(name, text, number)
        }
    }

    private func load(_ id: Int, _ kind: String, _ name: String, _ numbers: [Int]) {
        guard let kind = LivingRequest.Kind(rawValue: kind) else { return }
        art.load(LivingRequest(kind: kind, name: name, numbers: numbers)) { [weak self] answer in
            self?.answer(id, answer, name: name)
        }
    }

    /// The names are the ones the scripts use: C the picture, D the data, M the mask.
    private func answer(_ id: Int, _ answer: LivingAnswer?, name: String) {
        guard let answer else {
            call("answer", id, NSNull(), "no picture \(name)")
            return
        }
        var value: [String: Any] = [
            "C": answer.picture, "D": answer.data, "M": answer.mask,
            "w": Double(answer.size.width), "h": Double(answer.size.height),
        ]
        if !answer.heights.isEmpty {
            value["dep"] = bytes(answer.heights)
            value["n"] = answer.heightsAcross
            value["m"] = answer.heightsDown
        }
        if !answer.outline.isEmpty { value["alpha"] = bytes(answer.outline) }
        call("answer", id, value)
    }

    /// A Uint8Array with its own copy of the bytes.
    private func bytes(_ list: [UInt8]) -> Any {
        let memory = UnsafeMutableRawPointer.allocate(byteCount: list.count, alignment: 16)
        list.withUnsafeBytes { memory.copyMemory(from: $0.baseAddress!, byteCount: list.count) }
        let reference = context.jsGlobalContextRef
        guard let array = JSObjectMakeTypedArrayWithBytesNoCopy(reference, kJSTypedArrayTypeUint8Array, memory, list.count,
                                                                { bytes, _ in bytes?.deallocate() }, nil, nil),
              let value = JSValue(jsValueRef: array, in: context)
        else {
            // The bytes are freed by now: the block above is called on an error too.
            return list.map { NSNumber(value: $0) }
        }
        return value
    }
}
