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

let cell = CGSize(width: 44, height: 54)

func person(_ i: Int, _ ctx: CGContext, _ r: CGRect) {
    UIColor(hue: CGFloat(i % 48) / 48, saturation: 0.7, brightness: 0.8, alpha: 1).setFill()
    ctx.fillEllipse(in: r.insetBy(dx: 6, dy: 6))
    UIColor.white.setFill()
    ctx.fill(CGRect(x: r.midX - 5, y: r.midY - 2, width: 10, height: 4))
}

func bitmap(_ size: CGSize, _ paint: (CGContext) -> Void) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 3
    format.opaque = false
    format.preferredRange = .standard
    let image = UIGraphicsImageRenderer(size: size, format: format).image { paint($0.cgContext) }
    return image.preparingForDisplay() ?? image
}

let people: [UIImage] = (0..<144).map { i in bitmap(cell) { person(i, $0, CGRect(origin: .zero, size: cell)) } }
let sheetSize = CGSize(width: 8 * 46, height: 6 * 56)
let sheets: [UIImage] = (0..<3).map { mood in
    bitmap(sheetSize) { ctx in
        for i in 0..<48 { person(i + mood, ctx, CGRect(x: CGFloat(i % 8) * 46 + 1, y: CGFloat(i / 8) * 56 + 1, width: cell.width, height: cell.height)) }
    }
}

enum Way: String, CaseIterable {
    case one = "one picture, still"
    case many = "48 pictures, still"
    case manyMove = "48 pictures, moving"
    case manyTurn = "48 pictures, moving, turned and scaled"
    case manyResolved = "48 pictures resolved, moving"
    case sheetTiled = "a sheet as tiles, still"
    case sheetTiledTurn = "a sheet as tiles, moving, turned and scaled"
    case sheetClip = "a sheet drawn whole under a clip, moving, turned and scaled"
    case threeSheets = "three sheets as tiles, moving, turned and scaled"
}

struct Stage: View {
    let way: Way
    let pause: Double
    var rate = 60.0
    /// Another canvas beside it that never rests, as in the fight.
    var hasNeighbour = false

    var body: some View {
        ZStack {
            crowd
            if hasNeighbour {
                TimelineView(.animation) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { ctx, _ in
                        ctx.fill(Path(ellipseIn: CGRect(x: 100 + sin(t) * 50, y: 10, width: 30, height: 30)), with: .color(.red))
                    }
                }
                .frame(width: 380, height: 60)
            }
        }
    }

    private var crowd: some View {
        TimelineView(.animation(minimumInterval: 1 / rate)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, _ in
                if pause > 0 { usleep(UInt32(pause * 1e6)) }
                draw(ctx, t)
            }
        }
        .frame(width: 380, height: 700)
    }

    func draw(_ context: GraphicsContext, _ t: Double) {
        if way == .one { return context.draw(Image(uiImage: sheets[0]), in: CGRect(origin: .zero, size: sheetSize)) }
        for i in 0..<48 {
            var ctx = context
            let moves = way != .many && way != .sheetTiled
            let turns = way == .manyTurn || way == .sheetTiledTurn || way == .sheetClip || way == .threeSheets
            ctx.translateBy(x: CGFloat(i % 8) * 46 + 22, y: CGFloat(i / 8) * 80 + 54 + (moves ? sin(t * 5 + Double(i)) * 6 : 0))
            if turns {
                ctx.rotate(by: .degrees(sin(t * 3 + Double(i)) * 6))
                let k = 1 + 0.05 * sin(t * 4 + Double(i))
                ctx.scaleBy(x: k, y: k)
            }
            let r = CGRect(x: -22, y: -54, width: 44, height: 54)
            switch way {
            case .one: break
            case .many, .manyMove, .manyTurn: ctx.draw(Image(uiImage: people[i]), in: r)
            case .manyResolved: ctx.draw(ctx.resolve(Image(uiImage: people[i])), in: r)
            case .sheetTiled, .sheetTiledTurn, .threeSheets:
                let sheet = way == .threeSheets ? sheets[i % 3] : sheets[0]
                var c = ctx
                c.translateBy(x: r.minX - 1, y: r.minY - 1)
                let part = CGRect(x: CGFloat(i % 8) / 8, y: CGFloat(i / 8) / 6, width: 1 / 8, height: 1 / 6)
                c.fill(Path(CGRect(x: 0, y: 0, width: 46, height: 56)), with: .tiledImage(Image(uiImage: sheet), sourceRect: part))
            case .sheetClip:
                var c = ctx
                c.clip(to: Path(r))
                c.draw(Image(uiImage: sheets[0]), in: CGRect(x: r.minX - 1 - CGFloat(i % 8) * 46, y: r.minY - 1 - CGFloat(i / 8) * 56,
                                                             width: sheetSize.width, height: sheetSize.height))
            }
        }
    }
}

struct Root: View {
    @State private var step = -1
    static let steps: [(Way, Double, Bool)] = [60.0, 30, 24, 20, 15, 12, 10, 8, 6, 4].flatMap { rate in
        [(Way.manyTurn, rate, false), (Way.threeSheets, rate, false), (Way.manyTurn, rate, true)]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if Self.steps.indices.contains(step) {
                Stage(way: Self.steps[step].0, pause: 0, rate: Self.steps[step].1, hasNeighbour: Self.steps[step].2).id(step)
            }
        }
        .task {
            Meter.hook()
            try? await Task.sleep(for: .seconds(2))
            for i in Self.steps.indices {
                step = i
                try? await Task.sleep(for: .seconds(1.5))
                Meter.reset()
                let start = Date()
                try? await Task.sleep(for: .seconds(4))
                let time = Date().timeIntervalSince(start)
                print(String(format: "PROBE %@ at %.0f a second%@: %.0f displays a second, %.0f loads a second, %.2f loads a drawing, %.1f MB a second",
                             Self.steps[i].0.rawValue as NSString, Self.steps[i].1, (Self.steps[i].2 ? ", a neighbour at 60" : "") as NSString,
                             Double(Meter.displays) / time, Double(Meter.uploads) / time, Double(Meter.uploads) / time / Self.steps[i].1,
                             Double(Meter.bytes) / time / 1e6))
                step = -1
                try? await Task.sleep(for: .seconds(0.5))
            }
            print("PROBE done")
            exit(0)
        }
    }
}

@main struct Probe: App {
    var body: some Scene { WindowGroup { Root() } }
}
