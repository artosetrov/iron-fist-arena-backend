import AVFoundation
import CoreImage
import SwiftUI

/// Where the film lies on the screen, and what of it other layers need.
enum FateDragon {
    /// His feet hit the tower.
    static let lands: Double = 2.27
    /// Heights in the film's frame: the soles, the open mouth.
    private static let soles: CGFloat = 0.715
    private static let mouthY: CGFloat = 0.53

    /// 9 : 16, as wide as the screen; on short screens it slides up so that
    /// the feet stay on the tower.
    static func frame(in size: CGSize) -> CGRect {
        let w = min(size.width, size.height * 0.62)
        let h = w * 16 / 9
        return CGRect(x: (size.width - w) / 2, y: min(0, size.height * 0.585 - h * soles), width: w, height: h)
    }

    static func ground(in size: CGSize) -> CGPoint {
        let f = frame(in: size)
        return CGPoint(x: f.midX, y: f.minY + f.height * soles)
    }

    static func mouth(in size: CGSize) -> CGPoint {
        let f = frame(in: size)
        return CGPoint(x: f.midX - f.width * 0.005, y: f.minY + f.height * mouthY)
    }
}

/// The Fate Dragon, drawn frame by frame: he dives, slams down on the tower,
/// roars fire and leaps away (Art, 2026-12-22: "анимации дракона топорные,
/// нет ни ног, ни хвоста"). It replaced a cut-out body with wings on hinges.
///
/// `fate-dragon.mp4` carries colour on the left half and the matte on the
/// right; `FilmView` joins them into a picture with a real alpha. The scene's
/// clock stays the master: the film is told where to be when the clock starts
/// or jumps, and runs beside it.
@MainActor
final class FateDragonFilm {
    /// Story time of the film's first frame.
    static let opens: Double = 0.82
    /// He stands in his resting pose here: the one place where the idle can cut in.
    static let rests: Double = 4.82
    /// The last frame of the story part, he is out of the picture.
    static let closes: Double = 12.35

    /// The idle lies behind the story in the same file; it starts and ends in
    /// the resting pose.
    private static let idleFrom: Double = 278.0 / 24.0
    private static let idleTo: Double = 421.0 / 24.0

    let player: AVPlayer
    private var idleWatch: Any?

    init() {
        player = AVPlayer()
        player.isMuted = true
        player.actionAtItemEnd = .pause
        player.automaticallyWaitsToMinimizeStalling = false
        player.preventsDisplaySleepDuringVideoPlayback = false
        guard let url = Bundle.main.url(forResource: "fate-dragon", withExtension: "mp4") else { return }
        Task { [weak self] in
            let asset = AVURLAsset(url: url)
            guard let composition = await Self.matte(asset) else { return }
            let item = AVPlayerItem(asset: asset)
            item.videoComposition = composition
            self?.player.replaceCurrentItem(with: item)
            self?.catchUp()
        }
    }

    /// Where the film was told to be before its file was ready.
    private var due: (time: Double, at: Date)?

    /// Runs the film from this moment of the story.
    func play(from story: Double) {
        stopIdle()
        let time = max(0, story - Self.opens)
        guard player.currentItem != nil else {
            due = (time, .now)
            return
        }
        due = nil
        run(from: time)
    }

    /// The server is late: he breathes, sways and lashes his tail until it answers.
    func idle() {
        guard player.currentItem != nil else { return }
        stopIdle()
        run(from: Self.idleFrom)
        idleWatch = player.addBoundaryTimeObserver(
            forTimes: [NSValue(time: Self.time(Self.idleTo))], queue: .main
        ) { [weak self] in
            MainActor.assumeIsolated { self?.run(from: Self.idleFrom) }
        }
    }

    func stop() {
        stopIdle()
        due = nil
        player.pause()
    }

    private func catchUp() {
        guard let due else { return }
        self.due = nil
        run(from: due.time + Date.now.timeIntervalSince(due.at))
    }

    private func run(from time: Double) {
        player.seek(to: Self.time(time), toleranceBefore: .zero, toleranceAfter: .zero)
        player.play()
    }

    private func stopIdle() {
        if let idleWatch { player.removeTimeObserver(idleWatch) }
        idleWatch = nil
    }

    private static func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }

    /// Left half through the right half.
    private nonisolated static func matte(_ asset: AVAsset) async -> AVVideoComposition? {
        // No colour management: the matte is a number, not a grey.
        let context = CIContext(options: [.workingColorSpace: NSNull(), .cacheIntermediates: false])
        let composition = try? await AVMutableVideoComposition.videoComposition(with: asset) { request in
            let whole = request.sourceImage.extent
            let half = CGRect(x: 0, y: 0, width: whole.width / 2, height: whole.height)
            let colour = request.sourceImage.cropped(to: half)
            let mask = request.sourceImage
                .cropped(to: half.offsetBy(dx: half.width, dy: 0))
                .transformed(by: CGAffineTransform(translationX: -half.width, y: 0))
            let cut = colour.applyingFilter("CIBlendWithMask", parameters: [
                kCIInputBackgroundImageKey: CIImage(color: .clear).cropped(to: half),
                kCIInputMaskImageKey: mask,
            ])
            request.finish(with: cut, context: context)
        }
        guard let composition else { return nil }
        composition.renderSize = CGSize(width: 1080, height: 1920)
        return composition
    }

    /// The film's layer, see-through where the matte is black.
    struct FilmView: UIViewRepresentable {
        let film: FateDragonFilm

        final class LayerView: UIView {
            override static var layerClass: AnyClass { AVPlayerLayer.self }
        }

        func makeUIView(context: Context) -> LayerView {
            let view = LayerView()
            view.isOpaque = false
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
            if let layer = view.layer as? AVPlayerLayer {
                layer.player = film.player
                layer.videoGravity = .resize
                layer.pixelBufferAttributes = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            }
            return view
        }

        func updateUIView(_ view: LayerView, context: Context) {}

        static func dismantleUIView(_ view: LayerView, coordinator: ()) {
            (view.layer as? AVPlayerLayer)?.player = nil
        }
    }
}
