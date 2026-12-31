import RealityKit
import SwiftUI
import UIKit

// What a new material costs, step by step, and whether another thread may pay for it.

func cpu() -> Double {
    var t = timespec()
    clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t)
    return Double(t.tv_sec) * 1000 + Double(t.tv_nsec) / 1e6
}

func say(_ s: String) { print(s); fflush(stdout) }

func took(_ what: String, _ work: () -> Void) {
    let c = cpu(), w = CACurrentMediaTime()
    work()
    say(String(format: "%8.1f cpu %8.1f wall  ", cpu() - c, (CACurrentMediaTime() - w) * 1000) + what)
}

func picture(_ color: UIColor) -> CGImage {
    let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
    return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { c in
        color.setFill(); c.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
        UIColor.white.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 20, y: 20, width: 80, height: 80))
    }.cgImage!
}

/// The fields of a material that decide its shader, as the engine keeps them.
func key(_ m: Any) -> String {
    var out: [String] = []
    func walk(_ any: Any, _ path: String, _ depth: Int) {
        guard depth < 5 else { return }
        for child in Mirror(reflecting: any).children {
            let name = path + "." + (child.label ?? "?")
            let kind = String(describing: type(of: child.value))
            if kind.contains("ShaderParameters") { out.append("\(name): \(child.value)"); continue }
            walk(child.value, name, depth + 1)
        }
    }
    walk(m, "", 0)
    return out.joined(separator: " | ")
}

@MainActor
final class Lab {
    let view: ARView
    let root = AnchorEntity(world: .zero)
    var ticks = 0, longest = 0.0, last = CACurrentMediaTime()
    var link: CADisplayLink?

    init() {
        view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.scene.addAnchor(root)
        let camera = PerspectiveCamera(); camera.position = [0, 0, 3]; root.addChild(camera)
        let light = DirectionalLight(); root.addChild(light)
        link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
    }

    @objc func tick() { let now = CACurrentMediaTime(); longest = max(longest, now - last); last = now; ticks += 1 }
    func gap() -> String { defer { longest = 0; ticks = 0 }; return String(format: "main thread meanwhile: %d frames, the longest gap %.0f ms", ticks, longest * 1000) }

    func show(_ m: any RealityKit.Material) {
        let e = ModelEntity(mesh: .generateBox(size: 0.2), materials: [m]); e.position = [Float.random(in: -1...1), Float.random(in: -1...1), 0]; root.addChild(e)
    }

    func run() async {
        try? await Task.sleep(for: .seconds(3))
        let a = try! await TextureResource.generate(from: picture(.red), options: .init(semantic: .color))
        let b = try! await TextureResource.generate(from: picture(.black), options: .init(semantic: .raw))
        _ = gap()
        say("=== PBR, the first time")
        var p: PhysicallyBasedMaterial!
        took("PhysicallyBasedMaterial()") { p = PhysicallyBasedMaterial() }
        say(key(p!))
        took("roughness 0.5") { p.roughness = .init(floatLiteral: 0.5) }
        say(key(p!))
        took("metallic 0.2") { p.metallic = .init(floatLiteral: 0.2) }
        say(key(p!))
        took("roughness 0.92") { p.roughness = .init(floatLiteral: 0.92) }
        took("metallic 0") { p.metallic = .init(floatLiteral: 0) }
        say(key(p!))
        took("metallic 0.7") { p.metallic = .init(floatLiteral: 0.7) }
        took("baseColor tint") { p.baseColor = .init(tint: .red) }
        say(key(p!))
        took("baseColor texture") { p.baseColor = .init(tint: .white, texture: .init(a)) }
        say(key(p!))
        took("emissive texture") { p.emissiveColor = .init(texture: .init(a)) }
        say(key(p!))
        took("emissive intensity") { p.emissiveIntensity = 1.2 }
        say(key(p!))
        took("blending") { p.blending = .transparent(opacity: .init(scale: 1, texture: .init(b))) }
        say(key(p!))
        took("threshold") { p.opacityThreshold = 0.5 }
        say(key(p!))
        took("clearcoat") { p.clearcoat = 0.35 }
        say(key(p!))
        took("clearcoat roughness") { p.clearcoatRoughness = 0.25 }
        say(key(p!))
        show(p)
        say("=== PBR, other orders")
        took("new") { p = PhysicallyBasedMaterial() }
        took("texture first") { p.baseColor = .init(tint: .white, texture: .init(a)) }
        took("blending") { p.blending = .transparent(opacity: .init(scale: 1, texture: .init(b))) }
        say(key(p!))
        took("threshold") { p.opacityThreshold = 0.5 }
        took("roughness") { p.roughness = 0.3 }
        took("metallic") { p.metallic = 0.0 }
        say(key(p!))
        took("new, emissive colour") { p = PhysicallyBasedMaterial(); p.emissiveColor = .init(color: .red) }
        say(key(p!))
        took("emissive intensity 0") { p.emissiveIntensity = 0 }
        say(key(p!))
        say("=== unlit")
        var u: UnlitMaterial!
        took("UnlitMaterial()") { u = UnlitMaterial() }
        say(key(u!))
        took("UnlitMaterial(color:)") { u = UnlitMaterial(color: .black) }
        say(key(u!))
        took("blending texture") { u.blending = .transparent(opacity: .init(scale: 0.85, texture: .init(b))) }
        say(key(u!))
        took("colour texture") { u.color = .init(tint: .white, texture: .init(a)) }
        say(key(u!))
        took("blending number") { u = UnlitMaterial(); u.blending = .transparent(opacity: .init(floatLiteral: 0.3)) }
        say(key(u!))
        took("SimpleMaterial") { show(SimpleMaterial(color: .brown, roughness: 0.7, isMetallic: false)) }
        try? await Task.sleep(for: .seconds(2))
        say(gap())

        say("=== the same work on another thread: shaders nobody has asked for yet")
        for (name, make) in Self.others(a, b) {
            let started = CACurrentMediaTime()
            let made: Double = await Task.detached(priority: .userInitiated) { () -> Double in
                let c = cpu(); _ = make(); return cpu() - c
            }.value
            say(String(format: "%8.1f cpu there, %8.1f wall  ", made, (CACurrentMediaTime() - started) * 1000) + name)
            say("   " + gap())
            took("   again here") { show(make()) }
        }
        try? await Task.sleep(for: .seconds(2))
        say(gap())
        say("=== a hundred at once, on many threads, while the table is drawn")
        let many = Self.others(a, b)
        await withTaskGroup(of: Void.self) { group in
            for i in 0..<400 { group.addTask(priority: .userInitiated) { _ = many[i % many.count].1() } }
        }
        say(gap())
        try? await Task.sleep(for: .seconds(2))
        #if PROGRAMS
        if #available(iOS 18.0, *) { await programs(a, b) }
        #endif
        say("=== done")
        try? await Task.sleep(for: .seconds(1))
        exit(0)
    }

    #if PROGRAMS
    @available(iOS 18.0, *)
    func programs(_ a: TextureResource, _ b: TextureResource) async {
        say("=== programs")
        var d = PhysicallyBasedMaterial.Program.Descriptor()
        say("\(d)")
        dump(d)
        let w = CACurrentMediaTime()
        let program = await PhysicallyBasedMaterial.Program(descriptor: d)
        say(String(format: "program %.0f ms; ", (CACurrentMediaTime() - w) * 1000) + gap())
        var p: PhysicallyBasedMaterial!
        took("material of the program") { p = PhysicallyBasedMaterial(program: program) }
        took("roughness") { p.roughness = 0.3 }
        took("base texture") { p.baseColor = .init(tint: .white, texture: .init(a)) }
        say(key(p!))
        _ = d
    }
    #endif

    nonisolated static func others(_ a: TextureResource, _ b: TextureResource) -> [(String, @Sendable () -> PhysicallyBasedMaterial)] {
        [
            ("sheen", { var m = PhysicallyBasedMaterial(); m.sheen = .init(tint: .red); return m }),
            ("normal", { var m = PhysicallyBasedMaterial(); m.normal = .init(texture: .init(b)); return m }),
            ("roughness texture", { var m = PhysicallyBasedMaterial(); m.roughness = .init(scale: 1, texture: .init(b)); return m }),
            ("metallic texture", { var m = PhysicallyBasedMaterial(); m.metallic = .init(scale: 1, texture: .init(b)); return m }),
            ("occlusion", { var m = PhysicallyBasedMaterial(); m.ambientOcclusion = .init(texture: .init(b)); return m }),
            ("sheen and normal", { var m = PhysicallyBasedMaterial(); m.sheen = .init(tint: .red); m.normal = .init(texture: .init(b)); return m }),
            ("clear and see-through", { var m = PhysicallyBasedMaterial(); m.blending = .transparent(opacity: 0.4); m.clearcoat = 0.4; return m }),
        ]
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
