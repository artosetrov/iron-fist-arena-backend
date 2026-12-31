import Combine
import RealityKit
import SwiftUI
import UIKit

// The first frame of a fight: what the engine's start costs, and a texture asked for right after it.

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

func solid(_ color: UIColor, side: Int = 4) -> CGImage {
    let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; f.preferredRange = .standard
    return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { c in
        color.setFill(); c.fill(CGRect(x: 0, y: 0, width: side, height: side))
    }.cgImage!
}

@MainActor
final class Lab {
    let mode = ProcessInfo.processInfo.environment["PROBE"] ?? "start"
    var view: ARView!
    var ticks = 0, longest = 0.0, last = CACurrentMediaTime()
    var link: CADisplayLink?
    var bag: Set<AnyCancellable> = []

    @objc func tick() { let now = CACurrentMediaTime(); longest = max(longest, now - last); last = now; ticks += 1 }
    func gap() -> String { defer { longest = 0; ticks = 0; last = CACurrentMediaTime() }; return String(format: "main thread meanwhile: %d frames, the longest gap %.0f ms", ticks, longest * 1000) }

    func start(in window: UIView) {
        say("mode \(mode), iOS \(UIDevice.current.systemVersion)")
        link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
        took("the engine and its first view") { view = ARView(frame: window.bounds, cameraMode: .nonAR, automaticallyConfigureSession: false) }
        took("no motion blur, no background") {
            view.environment.background = .color(.clear); view.isOpaque = false
            view.renderOptions.insert(.disableMotionBlur); view.renderOptions.insert(.disableDepthOfField)
        }
        let root = AnchorEntity(world: .zero)
        took("lights") {
            let key = DirectionalLight(); key.light.intensity = 3200; key.shadow = .init(maximumDistance: 14, depthBias: 1.6); key.look(at: .zero, from: [-3, 9, 3], relativeTo: nil); root.addChild(key)
            for _ in 0..<2 { let p = PointLight(); p.light.intensity = 16000; root.addChild(p) }
            let camera = PerspectiveCamera(); camera.position = [0, 0, 6]; root.addChild(camera)
        }
        took("three simple boxes") { for i in 0..<3 { root.addChild(ModelEntity(mesh: .generateBox(size: 0.3 + Float(i)), materials: [SimpleMaterial(color: .brown, roughness: 0.8, isMetallic: false)])) } }
        var dot: TextureResource?
        if mode == "start" {
            took("a white dot, at once") { dot = try? TextureResource.generate(from: solid(.white), options: .init(semantic: .raw)) }
            took("a second dot") { _ = try? TextureResource.generate(from: solid(.gray), options: .init(semantic: .raw)) }
            pieces(root, dot)
        }
        took("the scene gets its pieces") { view.scene.addAnchor(root) }
        took("the view gets its place") { window.addSubview(view) }
        if mode == "later" {
            let w = CACurrentMediaTime()
            took("a white dot, asked for") {
                TextureResource.generateAsync(from: solid(.white), options: .init(semantic: .raw)).receive(on: DispatchQueue.main).sink(receiveCompletion: { _ in }, receiveValue: { [self] made in
                    MainActor.assumeIsolated {
                        say(String(format: "the dot is here after %.0f ms; ", (CACurrentMediaTime() - w) * 1000) + gap())
                        pieces(root, made)
                    }
                }).store(in: &bag)
            }
        }
        Task {
            try? await Task.sleep(for: .seconds(5))
            say(gap()); say("=== done")
            try? await Task.sleep(for: .seconds(1)); exit(0)
        }
    }

    func pieces(_ root: Entity, _ dot: TextureResource?) {
        guard let dot else { return say("no dot") }
        let t = MaterialParameters.Texture(dot)
        func surface(_ c: UIColor) -> PhysicallyBasedMaterial {
            var m = PhysicallyBasedMaterial(); m.baseColor = .init(tint: c, texture: t); m.roughness = .init(scale: 0.5, texture: t); m.metallic = .init(scale: 0.2, texture: t); return m
        }
        took("thirty-five surfaces") { for _ in 0..<35 { let e = ModelEntity(mesh: .generatePlane(width: 0.3, height: 0.3), materials: [surface(.red)]); e.position = [Float.random(in: -1...1), Float.random(in: -1...1), 0]; root.addChild(e) } }
    }
}

final class Stage: UIViewController {
    let lab = Lab()
    var begun = false
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !begun else { return }; begun = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in lab.start(in: view) }
    }
}

struct Holder: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Stage { Stage() }
    func updateUIViewController(_ c: Stage, context: Context) {}
}

@main
struct Probe: App { var body: some SwiftUI.Scene { WindowGroup { Holder().ignoresSafeArea() } } }
