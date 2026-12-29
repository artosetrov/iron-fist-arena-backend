import Accelerate
import ImageIO
import Metal
import UIKit

// MARK: - What the scripts ask for

/// A picture the world scripts wait for (`ask` in host.js).
struct LivingRequest {
    enum Kind: String {
        /// One painting with its data sheet: a boss's room, a place up close, the thing below.
        case painting
        /// The same, cut out of an atlas: the places from afar, the ways between them.
        case slice
        /// A boss: the figure and his part of the mask sheet.
        case boss
        /// A loose picture of this world.
        case picture
        /// A loose picture every world uses.
        case shared
    }
    let kind: Kind
    let name: String
    let numbers: [Int]
}

/// What came back. The textures are handles: the scripts only pass them around.
struct LivingAnswer {
    var picture = 0
    var data = 0
    var mask = 0
    var size = CGSize.zero
    /// Heights as a small grid, so the script knows where the ground is.
    var heights: [UInt8] = []
    var heightsAcross = 0
    var heightsDown = 0
    /// A boss seen as 64 × 64 dots of alpha: how wide he is, where his feet are.
    var outline: [UInt8] = []
}

// MARK: - Pictures

/// Reads, cuts and unpacks a world's pictures off the main thread and keeps the
/// textures by number. The files are data sets, `Assets.xcassets/LivingWorlds`.
///
/// The CPU writes every pixel, the small copies too, for the reason given at
/// `WorldRenderer.texture`: a texture filled by a GPU command can stay empty
/// without an error.
///
/// Everything here is touched on the main thread, except that it is built on
/// another one; the loader has locks of its own.
final class LivingArt: @unchecked Sendable {
    let white: MTLTexture
    let grain: MTLTexture
    private var textures: [Int: MTLTexture]
    private var next: Int
    private let loader: LivingLoader
    private let work: OperationQueue
    private var isClosed = false

    /// `world` is the folder of its art: "training-camp"; `figurine` is the hero's piece, an image set.
    init?(device: MTLDevice, world: String, figurine: String) {
        guard let white = LivingPixels.white(device), let grain = LivingPixels.grain(device), let glow = LivingPixels.glow(device)
        else { return nil }
        self.white = white
        self.grain = grain
        // The numbers host.js knows: white, noise, glow.
        textures = [1: white, 2: grain, 3: glow]
        next = 4
        loader = LivingLoader(device: device, world: world, figurine: figurine)
        work = OperationQueue()
        work.name = "app.hexbound.living.art"
        work.qualityOfService = .userInitiated
        work.maxConcurrentOperationCount = 3
    }

    deinit { work.cancelAllOperations() }

    func texture(_ number: Float) -> MTLTexture? {
        number.isFinite ? textures[Int(number)] : nil
    }

    func drop(_ number: Int) {
        guard number > 3 else { return }
        textures[number] = nil
    }

    /// The atlases have been cut up: let them go.
    func tidy() { loader.forgetAtlases() }

    /// The screen is gone, and with it a quarter of a gigabyte of paintings: at
    /// once, whoever still holds the stage, the canvas or the renderer.
    func close() {
        isClosed = true
        work.cancelAllOperations()
        textures = [:]
        loader.forgetAtlases()
    }

    @MainActor
    func load(_ request: LivingRequest, then: @escaping @MainActor (LivingAnswer?) -> Void) {
        let loader = loader
        work.addOperation { [weak self] in
            let found = loader.load(request)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, !self.isClosed else { return }
                    then(found.map { self.keep($0) })
                }
            }
        }
    }

    private func keep(_ found: LivingLoader.Found) -> LivingAnswer {
        func number(_ texture: MTLTexture?) -> Int {
            guard let texture else { return 0 }
            textures[next] = texture
            next += 1
            return next - 1
        }
        var answer = found.answer
        answer.picture = number(found.picture)
        answer.data = number(found.data)
        answer.mask = number(found.mask)
        return answer
    }
}

// MARK: - Loader

/// The part of `LivingArt` that runs on the work queue.
private final class LivingLoader: @unchecked Sendable {
    struct Found {
        var picture: MTLTexture?
        var data: MTLTexture?
        var mask: MTLTexture?
        var answer = LivingAnswer()
    }

    private let device: MTLDevice
    private let world: String
    private let figurine: String
    private let lock = NSLock()
    /// Unpacked atlases, while pieces are still being cut from them. A lock per
    /// atlas: the second one to ask waits for the first instead of unpacking it again.
    private var atlases: [String: Shelf] = [:]

    private final class Shelf: @unchecked Sendable {
        let lock = NSLock()
        var pixels: LivingPixels?
    }

    init(device: MTLDevice, world: String, figurine: String) {
        self.device = device
        self.world = world
        self.figurine = figurine
    }

    func forgetAtlases() {
        lock.lock()
        defer { lock.unlock() }
        atlases = [:]
    }

    func load(_ request: LivingRequest) -> Found? {
        switch request.kind {
        case .painting: return painting(request.name, isSolid: request.numbers.first == 1)
        case .slice: return slice(request.name, request.numbers)
        case .boss: return boss(request.name, number: request.numbers.first ?? 1)
        case .picture: return picture("lw-\(world)-\(request.name)")
        case .shared:
            // "hero", "hero-back", "hero-side": his own piece from that side
            guard request.name.hasPrefix("hero") else { return picture("lw-shared-\(request.name)") }
            return hero(String(request.name.dropFirst(4))) ?? hero("") ?? picture("lw-shared-hero")
        }
    }

    // MARK: Kinds

    private func painting(_ name: String, isSolid: Bool) -> Found? {
        guard let colour = LivingPixels(asset: "lw-\(world)-\(name)", .colour),
              let sheet = LivingPixels(asset: "lw-\(world)-\(name)-d", .grey),
              var found = unpack(sheet, x: 0, y: 0, width: sheet.width, height: sheet.height)
        else { return nil }
        found.picture = colour.texture(device, isMipmapped: true)
        return found.picture == nil ? nil : found
    }

    /// numbers: the piece in the painting (x, y, w, h), the same piece in the data sheet.
    private func slice(_ atlas: String, _ n: [Int]) -> Found? {
        guard n.count >= 8,
              let colour = shelved("lw-\(world)-\(atlas)", .colour),
              let sheet = shelved("lw-\(world)-\(atlas)-d", .grey),
              var found = unpack(sheet, x: n[4], y: n[5], width: n[6], height: n[7])
        else { return nil }
        found.picture = colour.cut(x: n[0], y: n[1], width: n[2], height: n[3])?.texture(device, isMipmapped: true)
        return found.picture == nil ? nil : found
    }

    private func boss(_ name: String, number: Int) -> Found? {
        guard let figure = LivingPixels(asset: "lw-\(world)-\(name)", .colour),
              let masks = shelved("lw-\(world)-bm", .colour)
        else { return nil }
        // Ten masks, five in a row.
        let side = masks.width / 5, index = number - 1
        var found = Found()
        found.picture = figure.texture(device, isMipmapped: true)
        found.mask = masks.cut(x: index % 5 * side, y: index / 5 * side, width: side, height: side)?.texture(device, isMipmapped: true)
        found.answer.outline = figure.outline(side: 64)
        return found.picture == nil || found.mask == nil ? nil : found
    }

    /// The player's own piece, from one side; without one the plain hood from the data sets stands in.
    private func hero(_ side: String) -> Found? {
        guard let image = UIImage(named: figurine + side)?.cgImage, let pixels = LivingPixels(image: image, .colour) else { return nil }
        return picture(pixels)
    }

    private func picture(_ asset: String) -> Found? {
        guard let pixels = LivingPixels(asset: asset, .colour) else { return nil }
        return picture(pixels)
    }

    private func picture(_ pixels: LivingPixels) -> Found? {
        var found = Found()
        found.picture = pixels.texture(device, isMipmapped: true)
        found.answer.size = CGSize(width: pixels.width, height: pixels.height)
        return found.picture == nil ? nil : found
    }

    private func shelved(_ asset: String, _ kind: LivingPixels.Kind) -> LivingPixels? {
        lock.lock()
        let shelf = atlases[asset] ?? Shelf()
        atlases[asset] = shelf
        lock.unlock()
        shelf.lock.lock()
        defer { shelf.lock.unlock() }
        if shelf.pixels == nil { shelf.pixels = LivingPixels(asset: asset, kind) }
        return shelf.pixels
    }

    // MARK: Data sheets

    /// A data sheet holds six grey maps, three in a row: slope across, slope
    /// down, height; what burns, what flows, what hangs. Two textures come out.
    private func unpack(_ sheet: LivingPixels, x: Int, y: Int, width: Int, height: Int) -> Found? {
        let w = width / 3, h = height / 2
        guard w > 0, h > 0, x >= 0, y >= 0, x + w * 3 <= sheet.width, y + h * 2 <= sheet.height else { return nil }
        func map(_ column: Int, _ row: Int) -> vImage_Buffer {
            sheet.window(x: x + column * w, y: y + row * h, width: w, height: h)
        }
        var found = Found()
        found.data = LivingPixels.merge(map(0, 0), map(1, 0), map(2, 0))?.texture(device, isMipmapped: false)
        found.mask = LivingPixels.merge(map(0, 1), map(1, 1), map(2, 1))?.texture(device, isMipmapped: false)
        guard found.data != nil, found.mask != nil else { return nil }

        let across = 96, down = max(1, Int((Double(across * h) / Double(w)).rounded()))
        let ground = map(2, 0)
        var grid = [UInt8](repeating: 0, count: across * down)
        for j in 0..<down {
            let row = Int((Double(j) + 0.5) * Double(h) / Double(down))
            for i in 0..<across {
                let column = Int((Double(i) + 0.5) * Double(w) / Double(across))
                grid[j * across + i] = ground.data.load(fromByteOffset: row * ground.rowBytes + column, as: UInt8.self)
            }
        }
        found.answer.heights = grid
        found.answer.heightsAcross = across
        found.answer.heightsDown = down
        return found
    }
}

// MARK: - Pixels

/// One unpacked picture in memory. All the heavy work is vImage's, so a debug
/// build is as fast as a release one.
final class LivingPixels: @unchecked Sendable {
    enum Kind {
        /// Red, green, blue, alpha; premultiplied.
        case colour
        /// One byte a pixel.
        case grey

        var bytes: Int { self == .colour ? 4 : 1 }
    }

    let width: Int
    let height: Int
    private let kind: Kind
    private let rowBytes: Int
    private let memory: UnsafeMutableRawPointer

    private init?(width: Int, height: Int, _ kind: Kind) {
        guard width > 0, height > 0 else { return nil }
        self.width = width
        self.height = height
        self.kind = kind
        rowBytes = (width * kind.bytes + 63) / 64 * 64
        // Zeroed: Core Graphics draws over what is there.
        guard let memory = calloc(height, rowBytes) else { return nil }
        self.memory = memory
    }

    deinit { free(memory) }

    /// Straight from the catalog's data: `UIImage` would keep a second copy.
    convenience init?(asset: String, _ kind: Kind) {
        guard let data = NSDataAsset(name: asset)?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary)
        else {
            #if DEBUG
            print("[LivingArt] no picture \(asset)")
            #endif
            return nil
        }
        self.init(image: image, kind)
    }

    convenience init?(image: CGImage, _ kind: Kind) {
        self.init(width: image.width, height: image.height, kind)
        // The picture's own colour space: its numbers arrive as they are.
        let own = image.colorSpace
        let space: CGColorSpace, info: UInt32
        switch kind {
        case .colour:
            space = own.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpaceCreateDeviceRGB()
            info = CGImageAlphaInfo.premultipliedLast.rawValue
        case .grey:
            space = own.flatMap { $0.model == .monochrome ? $0 : nil } ?? CGColorSpaceCreateDeviceGray()
            info = CGImageAlphaInfo.none.rawValue
        }
        guard let context = CGContext(data: memory, width: width, height: height, bitsPerComponent: 8, bytesPerRow: rowBytes,
                                      space: space, bitmapInfo: info) else { return nil }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }

    private var buffer: vImage_Buffer { window(x: 0, y: 0, width: width, height: height) }

    /// A part of it, in place.
    func window(x: Int, y: Int, width: Int, height: Int) -> vImage_Buffer {
        vImage_Buffer(data: memory + y * rowBytes + x * kind.bytes, height: vImagePixelCount(height),
                      width: vImagePixelCount(width), rowBytes: rowBytes)
    }

    func cut(x: Int, y: Int, width: Int, height: Int) -> LivingPixels? {
        guard x >= 0, y >= 0, x + width <= self.width, y + height <= self.height,
              let piece = LivingPixels(width: width, height: height, kind) else { return nil }
        for row in 0..<height {
            (piece.memory + row * piece.rowBytes).copyMemory(from: memory + (y + row) * rowBytes + x * kind.bytes,
                                                             byteCount: width * kind.bytes)
        }
        return piece
    }

    /// Three grey maps become red, green and blue.
    static func merge(_ red: vImage_Buffer, _ green: vImage_Buffer, _ blue: vImage_Buffer) -> LivingPixels? {
        let width = Int(red.width), height = Int(red.height)
        guard let result = LivingPixels(width: width, height: height, .colour),
              let full = LivingPixels(width: width, height: height, .grey) else { return nil }
        memset(full.memory, 255, full.rowBytes * height)
        var (r, g, b, a, out) = (red, green, blue, full.buffer, result.buffer)
        // Named for ARGB; it writes the four in the order given.
        guard vImageConvert_Planar8toARGB8888(&r, &g, &b, &a, &out, vImage_Flags(kvImageNoFlags)) == kvImageNoError else { return nil }
        return result
    }

    /// Alpha in `side` × `side` dots.
    func outline(side: Int) -> [UInt8] {
        guard kind == .colour, let small = LivingPixels(width: side, height: side, .colour) else { return [] }
        var (from, to) = (buffer, small.buffer)
        guard vImageScale_ARGB8888(&from, &to, nil, vImage_Flags(kvImageNoFlags)) == kvImageNoError else { return [] }
        return (0..<side * side).map { small.memory.load(fromByteOffset: $0 / side * small.rowBytes + $0 % side * 4 + 3, as: UInt8.self) }
    }

    func texture(_ device: MTLDevice, isMipmapped: Bool) -> MTLTexture? {
        guard kind == .colour else { return nil }
        // Halves down to a few pixels across; nothing is ever shown smaller.
        var levels = 1
        while isMipmapped, min(width, height) >> levels >= 4 { levels += 1 }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        descriptor.mipmapLevelCount = levels
        descriptor.usage = .shaderRead
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        #if DEBUG
        LivingCensus.count(texture)
        #endif
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: memory, bytesPerRow: rowBytes)
        var large = self
        for level in 1..<levels {
            guard let small = LivingPixels(width: width >> level, height: height >> level, .colour) else { return nil }
            var (from, to) = (large.buffer, small.buffer)
            guard vImageScale_ARGB8888(&from, &to, nil, vImage_Flags(kvImageNoFlags)) == kvImageNoError else { return nil }
            texture.replace(region: MTLRegionMake2D(0, 0, small.width, small.height), mipmapLevel: level,
                            withBytes: small.memory, bytesPerRow: small.rowBytes)
            large = small
        }
        return texture
    }
}

// MARK: - Made on the spot

extension LivingPixels {
    static func white(_ device: MTLDevice) -> MTLTexture? {
        guard let dot = LivingPixels(width: 1, height: 1, .colour) else { return nil }
        memset(dot.memory, 255, 4)
        return dot.texture(device, isMipmapped: false)
    }

    /// The noise every shader reads. The same dice as in the prototype, rounding
    /// included: the worlds were tuned to this very noise.
    static func grain(_ device: MTLDevice) -> MTLTexture? {
        let side = 256
        guard let noise = LivingPixels(width: side, height: side, .colour) else { return nil }
        var state = 12345.0
        for index in 0..<side * side * 4 {
            state = Double(Int64(state * 1_103_515_245 + 12_345) & 0x7fff_ffff)
            noise.memory.storeBytes(of: UInt8(truncatingIfNeeded: Int(state) >> 16), toByteOffset: index, as: UInt8.self)
        }
        return noise.texture(device, isMipmapped: false)
    }

    /// Three round lights side by side: a soft glow, a dot, a ring.
    static func glow(_ device: MTLDevice) -> MTLTexture? {
        let side = 128
        guard let sheet = LivingPixels(width: side * 3, height: side, .colour) else { return nil }
        let lights: [(inner: Double, outer: Double, stops: [(Double, Double)])] = [
            (0, 62, [(0, 1), (0.18, 0.62), (0.45, 0.2), (1, 0)]),
            (0, 60, [(0, 1), (0.6, 0.95), (1, 0)]),
            (38, 62, [(0, 0), (0.6, 0.9), (1, 0)]),
        ]
        for (index, light) in lights.enumerated() {
            for y in 0..<side {
                for x in 0..<side {
                    let dx = Double(x) + 0.5 - 64, dy = Double(y) + 0.5 - 64
                    let k = min(1, max(0, ((dx * dx + dy * dy).squareRoot() - light.inner) / (light.outer - light.inner)))
                    let next = max(1, light.stops.firstIndex { $0.0 >= k } ?? light.stops.count - 1)
                    let (a, b) = (light.stops[next - 1], light.stops[next])
                    let level = UInt8((a.1 + (b.1 - a.1) * (k - a.0) / (b.0 - a.0)) * 255)
                    let at = y * sheet.rowBytes + (index * side + x) * 4
                    for channel in 0..<4 { sheet.memory.storeBytes(of: level, toByteOffset: at + channel, as: UInt8.self) }
                }
            }
        }
        return sheet.texture(device, isMipmapped: false)
    }
}

#if DEBUG
// MARK: - Who is still here

/// Every painting that is still alive, whoever forgot to let it go: for the
/// measuring run of `LivingPreviewView`. The simulator does not count textures,
/// and a phone counts them together with everything else.
enum LivingCensus {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var paintings = 0
    nonisolated(unsafe) private static var bytes = 0
    nonisolated(unsafe) private static var key: UInt8 = 0

    /// Dies with the texture it is tied to.
    private final class Tag {
        let size: Int

        init(_ size: Int) {
            self.size = size
            LivingCensus.add(1, size)
        }

        deinit { LivingCensus.add(-1, -size) }
    }

    static func count(_ texture: MTLTexture) {
        let whole = texture.width * texture.height * 4
        objc_setAssociatedObject(texture, &key, Tag(texture.mipmapLevelCount > 1 ? whole * 4 / 3 : whole), .OBJC_ASSOCIATION_RETAIN)
    }

    static var words: String {
        lock.lock()
        defer { lock.unlock() }
        return "\(paintings) paintings, \(bytes / 1_048_576) MB"
    }

    private static func add(_ number: Int, _ size: Int) {
        lock.lock()
        defer { lock.unlock() }
        paintings += number
        bytes += size
    }
}
#endif
