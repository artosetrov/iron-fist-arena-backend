import Metal
import ObjectiveC
import SwiftUI
import UIKit

// What RenderBox loads onto the GPU while a Canvas draws the same pictures frame after frame.

enum Meter {
    static var uploads = 0, bytes = 0, displays = 0, cpu = 0.0
    static func reset() { (uploads, bytes, displays, cpu) = (0, 0, 0, 0) }

    static func threadTime() -> Double {
        var t = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t)
        return Double(t.tv_sec) * 1000 + Double(t.tv_nsec) / 1e6
    }

    static func hook() {
        guard let device = MTLCreateSystemDefaultDevice() else { return print("no device") }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 16, height: 16, mipmapped: false)
        guard let texture = device.makeTexture(descriptor: d), let kind: AnyClass = object_getClass(texture) else { return }
        print("textures are", kind)
        let short = NSSelectorFromString("replaceRegion:mipmapLevel:withBytes:bytesPerRow:")
        if let method = class_getInstanceMethod(kind, short) {
            typealias Old = @convention(c) (AnyObject, Selector, MTLRegion, Int, UnsafeRawPointer, Int) -> Void
            let old = unsafeBitCast(method_getImplementation(method), to: Old.self)
            let new: @convention(block) (AnyObject, MTLRegion, Int, UnsafeRawPointer, Int) -> Void = { me, region, level, from, row in
                uploads += 1
                bytes += region.size.height * row
                old(me, short, region, level, from, row)
            }
            method_setImplementation(method, imp_implementationWithBlock(new))
        }
        if let layer = NSClassFromString("RBLayer"), let method = class_getInstanceMethod(layer, NSSelectorFromString("display")) {
            typealias Old = @convention(c) (AnyObject, Selector) -> Void
            let old = unsafeBitCast(method_getImplementation(method), to: Old.self)
            let new: @convention(block) (AnyObject) -> Void = { me in
                let start = threadTime()
                old(me, NSSelectorFromString("display"))
                cpu += threadTime() - start
                displays += 1
            }
            method_setImplementation(method, imp_implementationWithBlock(new))
        } else { print("no RBLayer") }
    }
}


let cell = CGSize(width: 77, height: 86)
let screen = UIScreen.main.bounds.size
let spanTop: CGFloat = 130, spanBottom: CGFloat = min(620, UIScreen.main.bounds.height - 60)

func person(_ i: Int, _ ctx: CGContext, _ r: CGRect) {
    UIColor(hue: CGFloat(i % 48) / 48, saturation: 0.7, brightness: 0.8, alpha: 1).setFill()
    ctx.fillEllipse(in: r.insetBy(dx: 6, dy: 6))
    UIColor.white.setFill()
    ctx.fill(CGRect(x: r.midX - 5, y: r.midY - 2, width: 10, height: 4))
}

func bitmap(_ size: CGSize, prepared: Bool = false, _ paint: (CGContext) -> Void) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = min(3, UIScreen.main.scale)
    format.opaque = false
    let image = UIGraphicsImageRenderer(size: size, format: format).image { paint($0.cgContext) }
    return prepared ? image.preparingForDisplay() ?? image : image
}

let count = 40
let people: [UIImage] = (0..<count).map { i in bitmap(cell) { person(i, $0, CGRect(origin: .zero, size: cell)) } }
let place = CGSize(width: cell.width + 2, height: cell.height + 2)
let columns = 8, rows = 5
let sheetSize = CGSize(width: place.width * CGFloat(columns), height: place.height * CGFloat(rows))
let crowdSheet: UIImage = bitmap(sheetSize, prepared: true) { ctx in
    for i in 0..<count {
        person(i, ctx, CGRect(x: CGFloat(i % columns) * place.width + 1, y: CGFloat(i / columns) * place.height + 1, width: cell.width, height: cell.height))
    }
}

enum Way: String, CaseIterable {
    case nobody = "nobody"
    case large = "one canvas as the screen"
    case band = "one canvas, wide and as high as the stands"
    case strips = "two narrow canvases"
    case largeSheet = "one canvas as the screen, a sheet"
    case stripsSheet = "two narrow canvases, a sheet"
}

struct Stage: View {
    let way: Way
    var rate = 60.0
    var hasNeighbour = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if way != .nobody { crowd }
            if hasNeighbour {
                TimelineView(.animation) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { ctx, _ in
                        ctx.fill(Path(ellipseIn: CGRect(x: 100 + sin(t) * 50, y: 10, width: 30, height: 30)), with: .color(.red))
                    }
                }
                .frame(width: 300, height: 300)
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }

    private var crowd: some View {
        TimelineView(.animation(minimumInterval: 1 / rate)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            switch way {
            case .nobody: EmptyView()
            case .large, .largeSheet:
                Canvas { ctx, _ in
                    drawings += 1
                    for right in [false, true] { stand(right, ctx, t) }
                    fade(ctx)
                }
            case .band:
                Canvas { context, _ in
                    drawings += 1
                    var ctx = context
                    ctx.translateBy(x: 0, y: -spanTop + 10)
                    for right in [false, true] { stand(right, ctx, t) }
                    fade(ctx)
                }
                .frame(width: screen.width, height: spanBottom - spanTop + 10)
                .offset(y: spanTop - 10)
            case .strips, .stripsSheet:
                strip(false, t).overlay(alignment: .topLeading) { strip(true, t) }
            }
        }
    }

    private func strip(_ right: Bool, _ t: Double) -> some View {
        let left = right ? screen.width - 132 : 0, top = spanTop - 10
        return Canvas { context, _ in
            if !right { drawings += 1 }
            var ctx = context
            ctx.translateBy(x: -left, y: -top)
            stand(right, ctx, t)
            fade(ctx)
        }
        .frame(width: 132, height: spanBottom - top)
        .offset(x: left, y: top)
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }

    private func fade(_ context: GraphicsContext) {
        var ctx = context
        ctx.blendMode = .destinationOut
        ctx.fill(Path(CGRect(x: 0, y: 0, width: screen.width, height: spanTop + 45)),
                 with: .linearGradient(Gradient(colors: [.black, .black.opacity(0)]), startPoint: CGPoint(x: 0, y: spanTop - 10), endPoint: CGPoint(x: 0, y: spanTop + 45)))
        ctx.fill(Path(CGRect(x: 0, y: spanBottom - 70, width: screen.width, height: max(0, screen.height - spanBottom + 70))),
                 with: .linearGradient(Gradient(colors: [.black.opacity(0), .black]), startPoint: CGPoint(x: 0, y: spanBottom - 70), endPoint: CGPoint(x: 0, y: spanBottom)))
    }

    private func stand(_ right: Bool, _ context: GraphicsContext, _ t: Double) {
        var ctx = context
        if right {
            ctx.translateBy(x: screen.width, y: 0)
            ctx.scaleBy(x: -1, y: 1)
        }
        ctx.fill(Path(CGRect(x: 0, y: spanTop, width: 29, height: spanBottom - spanTop)), with: .color(.black))
        for k in 0..<(count / 2) {
            let i = (right ? count / 2 : 0) + k, near = k % 2 == 0
            var c = ctx
            c.translateBy(x: (near ? -29 : -52) + 15 + sin(t * 2 + Double(i)) * 1.5,
                          y: spanTop + CGFloat(k / 2) * (spanBottom - spanTop) / CGFloat(count / 4) + 86 + sin(t * 3 + Double(i)))
            c.rotate(by: .degrees(sin(t * 3 + Double(i)) * 3))
            let r = CGRect(x: -15, y: -86, width: cell.width, height: cell.height)
            if way == .largeSheet || way == .stripsSheet {
                c.translateBy(x: r.minX - 1, y: r.minY - 1)
                let part = CGRect(x: CGFloat(i % columns) / CGFloat(columns), y: CGFloat(i / columns) / CGFloat(rows), width: 1 / CGFloat(columns), height: 1 / CGFloat(rows))
                c.fill(Path(CGRect(origin: .zero, size: place)), with: .tiledImage(Image(uiImage: crowdSheet), sourceRect: part))
            } else {
                c.draw(Image(uiImage: people[i]), in: r)
            }
        }
    }
}

nonisolated(unsafe) var drawings = 0

@MainActor final class Ticker: NSObject {
    var frames = 0, hold = 0.0
    private var link: CADisplayLink?
    func start() {
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }
    @objc func tick() {
        frames += 1
        if hold > 0 { usleep(UInt32(hold * 1e6)) }
    }
}

struct Root: View {
    @State private var step = -1
    @State private var ticker = Ticker()
    /// The way, how often it is drawn, a canvas beside it at 60, how long every frame is held up.
    static let steps: [(way: Way, rate: Double, near: Bool, hold: Double)] = {
        var all: [(way: Way, rate: Double, near: Bool, hold: Double)] = []
        for (rate, near, hold) in [(24.0, false, 0.0), (24, true, 0), (30, false, 0), (30, true, 0), (60, false, 0), (60, true, 0), (24, false, 0.06), (24, true, 0.06), (24, false, 0.025), (24, true, 0.025)] {
            for way in Way.allCases { all.append((way, rate, near, hold)) }
        }
        return all
    }()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if Self.steps.indices.contains(step) {
                Stage(way: Self.steps[step].way, rate: Self.steps[step].rate, hasNeighbour: Self.steps[step].near).ignoresSafeArea().id(step)
            }
        }
        .ignoresSafeArea()
        .task {
            Meter.hook()
            ticker.start()
            print("PROBE", UIDevice.current.systemVersion, UIScreen.main.scale, screen)
            try? await Task.sleep(for: .seconds(2))
            for i in Self.steps.indices {
                let now = Self.steps[i]
                step = i
                ticker.hold = now.hold
                try? await Task.sleep(for: .seconds(1.5))
                Meter.reset()
                (drawings, ticker.frames) = (0, 0)
                let start = CACurrentMediaTime(), main = Meter.threadTime()
                try? await Task.sleep(for: .seconds(4))
                let time = CACurrentMediaTime() - start, work = Meter.threadTime() - main
                let drawn = Double(max(1, drawings))
                print(String(format: "PROBE %@ at %.0f%@%@: %.0f frames a second, %.0f drawings, %.1f loads a drawing, %.1f MB a second, main thread %.0f ms a second",
                             now.way.rawValue as NSString, now.rate, (now.near ? ", a neighbour" : "") as NSString, (now.hold > 0 ? ", held up \(Int(now.hold * 1000)) ms" : "") as NSString,
                             Double(ticker.frames) / time, Double(drawings) / time, Double(Meter.uploads) / drawn, Double(Meter.bytes) / time / 1e6, work / time))
                step = -1
                try? await Task.sleep(for: .seconds(0.4))
            }
            print("PROBE done")
            exit(0)
        }
    }
}

@main struct Probe: App {
    var body: some Scene { WindowGroup { Root() } }
}
