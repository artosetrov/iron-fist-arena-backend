import RealityKit
import SwiftUI
import UIKit

// The game's materials by the old recipes and by new ones: what they cost, and whether they look the same.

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

func solid(_ color: UIColor, side: Int = 4) -> CGImage {
    let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; f.preferredRange = .standard
    return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { c in
        color.setFill(); c.fill(CGRect(x: 0, y: 0, width: side, height: side))
    }.cgImage!
}

func picture(_ color: UIColor, _ spot: UIColor) -> CGImage {
    let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; f.preferredRange = .standard
    return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { c in
        color.setFill(); c.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
        spot.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 20, y: 20, width: 80, height: 80))
    }.cgImage!
}

@MainActor
final class Lab {
    let view: ARView
    let root = AnchorEntity(world: .zero)
    let camera = PerspectiveCamera()
    var ticks = 0, longest = 0.0, last = CACurrentMediaTime()
    var link: CADisplayLink?
    var art: TextureResource!, mask: TextureResource!, white: TextureResource!
    let mode = ProcessInfo.processInfo.environment["PROBE"] ?? "new"

    init() {
        view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(.darkGray)
        view.scene.addAnchor(root)
        camera.position = [0, 0, 3]; root.addChild(camera)
        let key = DirectionalLight(); key.light.intensity = 3200; key.look(at: .zero, from: [-3, 4, 3], relativeTo: nil); root.addChild(key)
        let spot = PointLight(); spot.light.intensity = 20000; spot.light.attenuationRadius = 9; spot.position = [1.5, 1, 2]; root.addChild(spot)
        link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
    }

    @objc func tick() { let now = CACurrentMediaTime(); longest = max(longest, now - last); last = now; ticks += 1 }
    func gap() -> String { defer { longest = 0; ticks = 0; last = CACurrentMediaTime() }; return String(format: "main thread meanwhile: %d frames, the longest gap %.0f ms", ticks, longest * 1000) }

    func run() async {
        say("mode \(mode), iOS \(UIDevice.current.systemVersion)")
        try? await Task.sleep(for: .seconds(3))
        art = try! TextureResource.generate(from: picture(.red, .white), options: .init(semantic: .color))
        mask = try! TextureResource.generate(from: picture(.black, .white), options: .init(semantic: .raw))
        white = try! TextureResource.generate(from: solid(.white), options: .init(semantic: .raw))
        _ = gap()
        switch mode {
        case "new": await fresh()
        case "threshold": await blood(program: false)
        case "program": await blood(program: true)
        case "coat": await coat(texture: false)
        case "coatpic": await coat(texture: true)
        case "looks": await looks()
        case "views": await views()
        default: say("?")
        }
        say(gap()); say("=== done")
        try? await Task.sleep(for: .seconds(1))
        exit(0)
    }

    // MARK: recipes

    func face(old: Bool) -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = .init(tint: .white, texture: .init(art)); m.emissiveColor = .init(texture: .init(art)); m.emissiveIntensity = 0.4
        if old { m.roughness = .init(floatLiteral: 0.5); m.metallic = .init(floatLiteral: 0.2) }
        else { m.roughness = .init(scale: 0.5, texture: .init(white)); m.metallic = .init(scale: 0.2, texture: .init(white)) }
        return m
    }

    func plain(old: Bool, _ color: UIColor, _ rough: Float, _ metal: Float) -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        if old { m.baseColor = .init(tint: color); m.roughness = .init(floatLiteral: rough); m.metallic = .init(floatLiteral: metal) }
        else { m.baseColor = .init(tint: color, texture: .init(white)); m.roughness = .init(scale: rough, texture: .init(white)); m.metallic = .init(scale: metal, texture: .init(white)) }
        return m
    }

    func edge(old: Bool) -> PhysicallyBasedMaterial {
        var m = plain(old: old, UIColor(red: 0.55, green: 0.41, blue: 0.23, alpha: 1), 0.36, 0.8)
        let glow = UIColor(red: 1, green: 0.55, blue: 0.2, alpha: 1)
        if old { m.emissiveColor = .init(color: glow) }
        else { m.emissiveColor = .init(texture: .init(try! TextureResource.generate(from: solid(glow), options: .init(semantic: .color)))) }
        m.emissiveIntensity = 0.7
        return m
    }

    func shard(old: Bool) -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = .init(tint: .white, texture: .init(art))
        if old { m.roughness = 0.55; m.metallic = 0.05; m.clearcoat = 0.35; m.clearcoatRoughness = 0.25 }
        else {
            m.roughness = .init(scale: 0.55, texture: .init(white)); m.metallic = .init(scale: 0.05, texture: .init(white))
            m.clearcoat = .init(scale: 0.35, texture: .init(white)); m.clearcoatRoughness = .init(scale: 0.25, texture: .init(white))
        }
        return m
    }

    func stain(old: Bool, _ start: PhysicallyBasedMaterial = PhysicallyBasedMaterial()) -> PhysicallyBasedMaterial {
        var m = start
        m.baseColor = .init(tint: .white, texture: .init(art))
        if old { m.roughness = .init(floatLiteral: 0.3); m.metallic = .init(floatLiteral: 0) }
        else { m.roughness = .init(scale: 0.3, texture: .init(white)); m.metallic = .init(scale: 0, texture: .init(white)) }
        m.blending = .transparent(opacity: .init(scale: 1, texture: .init(mask)))
        m.opacityThreshold = 0.5
        return m
    }

    func show(_ m: any RealityKit.Material) {
        let e = ModelEntity(mesh: .generateBox(size: 0.2), materials: [m]); e.position = [Float.random(in: -1...1), Float.random(in: -1...1), 0]; root.addChild(e)
    }

    func fresh() async {
        say("=== the new recipes, one after another, nothing made before")
        took("unlit, colour and mask") { var u = UnlitMaterial(color: .black); u.blending = .transparent(opacity: .init(scale: 0.85, texture: .init(mask))); show(u) }
        took("unlit, picture and mask") { var u = UnlitMaterial(); u.color = .init(tint: .white, texture: .init(art)); u.blending = .transparent(opacity: .init(scale: 1, texture: .init(mask))); show(u) }
        took("unlit, colour and number") { var u = UnlitMaterial(color: .orange); u.blending = .transparent(opacity: .init(floatLiteral: 0.4)); show(u) }
        took("simple") { show(SimpleMaterial(color: .brown, roughness: 0.7, isMetallic: false)) }
        took("face") { show(face(old: false)) }
        took("solid") { show(plain(old: false, .brown, 0.7, 0)) }
        took("edge") { show(edge(old: false)) }
        took("shard") { show(shard(old: false)) }
        took("stain") { show(stain(old: false)) }
        took("face again") { show(face(old: false)) }
        try? await Task.sleep(for: .seconds(3))
    }

    func blood(program: Bool) async {
        if program, #available(iOS 18.0, *) {
            var d = PhysicallyBasedMaterial.Program.Descriptor(); d.blendMode = .alpha
            let w = CACurrentMediaTime(); let p = await PhysicallyBasedMaterial.Program(descriptor: d)
            say(String(format: "%.0f ms the program; ", (CACurrentMediaTime() - w) * 1000) + gap())
            took("stain of the program") { show(stain(old: false, PhysicallyBasedMaterial(program: p))) }
            took("stain of the program, numbers") { show(stain(old: true, PhysicallyBasedMaterial(program: p))) }
        } else {
            took("stain at once") { show(stain(old: false)) }
        }
        try? await Task.sleep(for: .seconds(2))
    }

    func coat(texture: Bool) async {
        took(texture ? "coat by pictures" : "coat by numbers") { show(shard(old: !texture)) }
        try? await Task.sleep(for: .seconds(2))
    }

    // MARK: looks

    func looks() async {
        let thing = ModelEntity(mesh: .generateBox(size: 1.1, cornerRadius: 0.12)); thing.orientation = simd_quatf(angle: 0.6, axis: simd_normalize([0.4, 1, 0.1])); root.addChild(thing)
        func shot(_ m: any RealityKit.Material) async -> [UInt8] {
            thing.model?.materials = [m]
            try? await Task.sleep(for: .milliseconds(1500))
            let image: UIImage? = await withCheckedContinuation { c in view.snapshot(saveToHDR: false) { c.resume(returning: $0) } }
            guard let cg = image?.cgImage else { return [] }
            var out = [UInt8](repeating: 0, count: 300 * 300 * 4)
            let ctx = CGContext(data: &out, width: 300, height: 300, bitsPerComponent: 8, bytesPerRow: 1200, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.interpolationQuality = .none
            ctx.draw(cg, in: CGRect(x: 150 - CGFloat(cg.width) * 150 / CGFloat(cg.width), y: 0, width: 300, height: 300))
            return out
        }
        func compare(_ name: String, _ a: any RealityKit.Material, _ b: any RealityKit.Material) async {
            let one = await shot(a), two = await shot(b), again = await shot(a)
            func far(_ x: [UInt8], _ y: [UInt8]) -> String {
                guard x.count == y.count, !x.isEmpty else { return "no picture" }
                var most = 0, sum = 0, off = 0
                for i in x.indices { let d = abs(Int(x[i]) - Int(y[i])); most = max(most, d); sum += d; if d > 2 { off += 1 } }
                return "most \(most)/255, mean \(String(format: "%.4f", Double(sum) / Double(x.count))), over 2/255: \(off)"
            }
            say("\(name): old/new \(far(one, two)); old/old \(far(one, again)); lit pixels \(one.indices.filter { $0 % 4 == 0 && one[$0] > 90 }.count)")
        }
        await compare("face", face(old: true), face(old: false))
        await compare("body, bronze", plain(old: true, UIColor(red: 0.45, green: 0.3, blue: 0.16, alpha: 1), 0.35, 0.6), plain(old: false, UIColor(red: 0.45, green: 0.3, blue: 0.16, alpha: 1), 0.35, 0.6))
        await compare("wood", plain(old: true, UIColor(red: 0.56, green: 0.4, blue: 0.24, alpha: 1), 0.85, 0), plain(old: false, UIColor(red: 0.56, green: 0.4, blue: 0.24, alpha: 1), 0.85, 0))
        await compare("edge", edge(old: true), edge(old: false))
        await compare("shard", shard(old: true), shard(old: false))
        await compare("stain", stain(old: true), stain(old: false))
        if #available(iOS 18.0, *) {
            var d = PhysicallyBasedMaterial.Program.Descriptor(); d.blendMode = .alpha
            let p = await PhysicallyBasedMaterial.Program(descriptor: d)
            await compare("stain, program", stain(old: true), stain(old: false, PhysicallyBasedMaterial(program: p)))
        }
    }

    // MARK: what a view leaves behind

    func views() async {
        func look(_ n: Int) async { say("LOOK \(n)"); try? await Task.sleep(for: .seconds(45)) }
        let window = view.window!
        func fight(_ kind: Int) async {
            var other: ARView? = ARView(frame: CGRect(x: 0, y: 0, width: 200, height: 200), cameraMode: .nonAR, automaticallyConfigureSession: false)
            let home = AnchorEntity(world: .zero); other!.scene.addAnchor(home)
            var all: [ModelEntity] = []
            for _ in 0..<40 { let e = ModelEntity(mesh: .generateBox(size: 0.1), materials: [SimpleMaterial(color: .red, isMetallic: false)]); home.addChild(e); all.append(e) }
            window.addSubview(other!)
            try? await Task.sleep(for: .milliseconds(400))
            // 1: thrown out one by one while the view is on; 2: the whole scene emptied at the end; 3: switched off, not thrown out
            if kind == 1 { all.forEach { $0.removeFromParent() } }
            if kind == 2 { let anchors = Array(other!.scene.anchors); other!.scene.anchors.removeAll(); anchors.forEach { $0.children.removeAll() } }
            if kind == 3 { all.forEach { $0.isEnabled = false } }
            all = []
            try? await Task.sleep(for: .milliseconds(200))
            other!.removeFromSuperview(); other = nil
            try? await Task.sleep(for: .milliseconds(200))
        }
        for kind in 0...3 { await look(kind); for _ in 0..<10 { await fight(kind) } }
        await look(4)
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
