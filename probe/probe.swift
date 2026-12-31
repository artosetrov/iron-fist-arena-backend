import RealityKit
import SwiftUI
import UIKit

// Which kinds of material the engine has to build while the main thread waits, and how to come by them otherwise.

func cpu() -> Double {
    var t = timespec()
    clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t)
    return Double(t.tv_sec) * 1000 + Double(t.tv_nsec) / 1e6
}

func say(_ s: String) { print(s); fflush(stdout) }

@discardableResult
func took(_ what: String, _ work: () -> Void) -> Double {
    let c = cpu(), w = CACurrentMediaTime()
    work()
    let wall = (CACurrentMediaTime() - w) * 1000
    say(String(format: "%8.1f cpu %8.1f wall  ", cpu() - c, wall) + what)
    return wall
}

func picture(_ color: UIColor) -> CGImage {
    let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
    return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { c in
        color.setFill(); c.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
        UIColor.white.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 20, y: 20, width: 80, height: 80))
    }.cgImage!
}

@MainActor
final class Lab {
    let view: ARView
    let root = AnchorEntity(world: .zero)
    var ticks = 0, longest = 0.0, last = CACurrentMediaTime()
    var link: CADisplayLink?
    var a: TextureResource!, b: TextureResource!
    let mode = ProcessInfo.processInfo.environment["PROBE"] ?? "map"

    init() {
        view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.scene.addAnchor(root)
        let camera = PerspectiveCamera(); camera.position = [0, 0, 3]; root.addChild(camera)
        root.addChild(DirectionalLight())
        link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
    }

    @objc func tick() { let now = CACurrentMediaTime(); longest = max(longest, now - last); last = now; ticks += 1 }
    func gap() -> String { defer { longest = 0; ticks = 0; last = CACurrentMediaTime() }; return String(format: "main thread meanwhile: %d frames, the longest gap %.0f ms", ticks, longest * 1000) }

    func run() async {
        say("mode \(mode), iOS \(UIDevice.current.systemVersion)")
        try? await Task.sleep(for: .seconds(3))
        a = try! TextureResource.generate(from: picture(.red), options: .init(semantic: .color))
        b = try! TextureResource.generate(from: picture(.black), options: .init(semantic: .raw))
        switch mode {
        case "map": await map()
        case "paths": await paths()
        case "programs":
            #if PROGRAMS
            if #available(iOS 18.0, *) { await programs() } else { say("no programs before iOS 18") }
            #else
            say("built without programs")
            #endif
        case "views": await views()
        default: say("?")
        }
        say("=== done")
        try? await Task.sleep(for: .seconds(1))
        exit(0)
    }

    // MARK: every set of parameters

    let features = ["BC", "R", "M", "E", "BL", "T", "CC"]

    func set(_ f: String, on m: inout PhysicallyBasedMaterial) {
        switch f {
        case "BC": m.baseColor = .init(tint: .white, texture: .init(a))
        case "BCt": m.baseColor = .init(tint: .brown)
        case "R": m.roughness = .init(floatLiteral: 0.5)
        case "M": m.metallic = .init(floatLiteral: 0.2)
        case "E": m.emissiveColor = .init(texture: .init(a))
        case "Ec": m.emissiveColor = .init(color: .red)
        case "EI": m.emissiveIntensity = 1.2
        case "BL": m.blending = .transparent(opacity: .init(scale: 1, texture: .init(b)))
        case "T": m.opacityThreshold = 0.5
        case "CC": m.clearcoat = 0.35
        case "CR": m.clearcoatRoughness = 0.25
        default: break
        }
    }

    func map() async {
        say("=== the last parameter's price, smaller sets first")
        for size in 1...features.count {
            for bits in 0..<(1 << features.count) where bits.nonzeroBitCount == size {
                let chosen = features.indices.filter { bits & (1 << $0) != 0 }.map { features[$0] }
                var m = PhysicallyBasedMaterial()
                for f in chosen.dropLast() { set(f, on: &m) }
                let w = CACurrentMediaTime()
                set(chosen.last!, on: &m)
                let ms = (CACurrentMediaTime() - w) * 1000
                say(String(format: "%7.1f  ", ms) + chosen.joined(separator: "+"))
                await Task.yield()
            }
            if size == 5 { break }
        }
    }

    func paths() async {
        say("=== as the game goes")
        func path(_ name: String, _ steps: [String]) {
            var m = PhysicallyBasedMaterial(); var out = "", all = 0.0
            for f in steps {
                let w = CACurrentMediaTime(); set(f, on: &m); let ms = (CACurrentMediaTime() - w) * 1000
                out += String(format: " %@ %.0f", f, ms); all += ms
            }
            say(String(format: "%7.0f  ", all) + name + ":" + out)
            let e = ModelEntity(mesh: .generateBox(size: 0.2), materials: [m]); e.position = [Float.random(in: -1...1), Float.random(in: -1...1), 0]; root.addChild(e)
        }
        path("texture alone", ["BC"])
        path("texture and blend", ["BC", "BL"])
        path("die's face by the old order", ["BC", "E", "R", "M"])
        path("rune's face", ["BC", "E", "EI", "R", "M"])
        path("solid", ["BCt", "R", "M"])
        path("solid again", ["BCt", "R", "M"])
        path("blood", ["BC", "BL", "R", "M", "T"])
        path("shard's face", ["BC", "R", "M", "CC", "CR"])
        path("shard's edge", ["BCt", "R", "M", "Ec", "EI"])
        try? await Task.sleep(for: .seconds(3))
        say(gap())
    }

    // MARK: the programs of iOS 18

    #if PROGRAMS
    @available(iOS 18.0, *)
    func programs() async {
        _ = gap()
        func timed(_ name: String, _ make: () async -> PhysicallyBasedMaterial.Program) async -> PhysicallyBasedMaterial.Program {
            let w = CACurrentMediaTime(); let p = await make()
            say(String(format: "%8.0f ms  program ", (CACurrentMediaTime() - w) * 1000) + name + "; " + gap()); return p
        }
        let plain = await timed("plain") { await .init(descriptor: .init()) }
        dump(PhysicallyBasedMaterial.Program.Descriptor())
        var d = PhysicallyBasedMaterial.Program.Descriptor()
        d.blendMode = .alpha
        let clear = await timed("see-through") { await .init(descriptor: d) }
        for (name, program) in [("plain", plain), ("see-through", clear)] {
            var m: PhysicallyBasedMaterial!
            took("material of \(name)") { m = PhysicallyBasedMaterial(program: program) }
            for f in ["BC", "R", "M", "E", "EI", "T", "CC", "CR"] { took("   " + f) { set(f, on: &m) } }
            let e = ModelEntity(mesh: .generateBox(size: 0.4), materials: [m]); root.addChild(e)
            try? await Task.sleep(for: .seconds(1))
            say(gap())
        }
        var u: UnlitMaterial!
        let w = CACurrentMediaTime()
        var ud = UnlitMaterial.Program.Descriptor(); ud.blendMode = .alpha
        let up = await UnlitMaterial.Program(descriptor: ud)
        say(String(format: "%8.0f ms  unlit see-through program; ", (CACurrentMediaTime() - w) * 1000) + gap())
        took("unlit of it") { u = UnlitMaterial(program: up) }
        took("   colour") { u.color = .init(tint: .white, texture: .init(a)) }
        took("   blending") { u.blending = .transparent(opacity: .init(scale: 1, texture: .init(b))) }
    }
    #endif

    // MARK: what a view leaves behind

    func views() async {
        func look(_ n: Int) async { say("LOOK \(n)"); try? await Task.sleep(for: .seconds(25)) }
        let window = view.window!
        func fight(emptied: Bool) async {
            var other: ARView? = ARView(frame: CGRect(x: 0, y: 0, width: 200, height: 200), cameraMode: .nonAR, automaticallyConfigureSession: false)
            let home = AnchorEntity(world: .zero); other!.scene.addAnchor(home)
            for _ in 0..<40 { home.addChild(ModelEntity(mesh: .generateBox(size: 0.1), materials: [SimpleMaterial(color: .red, isMetallic: false)])) }
            window.addSubview(other!)
            try? await Task.sleep(for: .milliseconds(400))
            if emptied { let all = Array(other!.scene.anchors); other!.scene.anchors.removeAll(); all.forEach { $0.children.removeAll() } }
            other!.removeFromSuperview(); other = nil
            try? await Task.sleep(for: .milliseconds(200))
        }
        await look(1)
        for _ in 0..<10 { await fight(emptied: false) }
        await look(2)
        for _ in 0..<10 { await fight(emptied: true) }
        await look(3)
    }
}

struct Stage: UIViewRepresentable {
    let lab: Lab
    func makeUIView(context: Context) -> ARView { lab.view }
    func updateUIView(_ v: ARView, context: Context) {}
}

struct Screen: View {
    @State private var lab = Lab()
    var body: some View { Stage(lab: lab).ignoresSafeArea().task { await lab.run() } }
}

@main
struct Probe: App { var body: some SwiftUI.Scene { WindowGroup { Screen() } } }
