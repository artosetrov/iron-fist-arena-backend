import Foundation
import CoreGraphics
import UIKit

/// How hard the pictures work the phone: Settings → Graphics.
///
/// The renderers read it on every frame, some of them off the main actor's
/// types, so it is a plain copy of what `SettingsManager` holds, written and
/// read on the main thread only. The defaults are the game as it always was.
enum GraphicsLoad {
    struct Choice: Equatable {
        /// 30 or 60 while something moves; at rest the scenes keep 30 anyway.
        var frames = 60
        /// 0 low, 1 mid, 2 high.
        var sharpness = 1
        var weather = true
        var shake = true
        /// The townsfolk on both sides of the duel table (`DuelStands`), their shouts and what they throw.
        var crowd = true
        var easesOff = true
        /// The sky over the city and the land outside it; nil: the hour picks.
        var sky: CityWeather? = nil
    }

    /// Views that draw embers and fog watch this key themselves.
    static let weatherKey = "graphics.weather"

    static var choice = Choice()

    static var frameRate: Float { isTired ? 30 : Float(choice.frames) }

    /// Pixels a point. The paintings hold about 2.2, so high stops at 2.5:
    /// three would cost half as much again and show nothing new.
    static var pixelsPerPoint: CGFloat {
        let wanted: CGFloat = [1.5, 2, 2.5][min(max(choice.sharpness, 0), 2)]
        return isTired && condition.isHot ? min(wanted, 1.5) : wanted
    }

    static var drawsWeather: Bool { choice.weather }
    static var shakes: Bool { choice.shake }
    static var seatsCrowd: Bool { choice.crowd }

    #if DEBUG
    /// The phone's bench compares two finenesses of the duel in one run (`BattleBenchView`).
    static var benchPixels: CGFloat?
    #endif

    // MARK: Heat and Low Power Mode

    private struct Condition {
        var isHot = false
        var savesPower = false

        static var now: Condition {
            let phone = ProcessInfo.processInfo
            return Condition(isHot: phone.thermalState == .serious || phone.thermalState == .critical,
                             savesPower: phone.isLowPowerModeEnabled)
        }
    }

    private static var condition = Condition.now
    private static var watchers: [NSObjectProtocol] = []

    private static var isTired: Bool { choice.easesOff && (condition.isHot || condition.savesPower) }

    /// Once, at launch.
    static func watchPhone() {
        guard watchers.isEmpty else { return }
        condition = .now
        watchers = [ProcessInfo.thermalStateDidChangeNotification, .NSProcessInfoPowerStateDidChange].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                condition = .now
            }
        }
    }
}

extension UIView {
    /// A RealityKit view draws three pixels a point unless told otherwise. It asks Settings → Graphics
    /// like the other scenes. In the middle of a fight it only gets coarser, when the phone has grown
    /// hot: every change makes its buffers anew.
    @MainActor func followGraphicsLoad(fromStart: Bool = false) {
        var wanted = min(GraphicsLoad.pixelsPerPoint, UIScreen.main.scale)
        #if DEBUG
        if let asked = GraphicsLoad.benchPixels { wanted = min(asked, UIScreen.main.scale) }
        #endif
        if fromStart ? contentScaleFactor != wanted : contentScaleFactor > wanted { contentScaleFactor = wanted }
    }
}
