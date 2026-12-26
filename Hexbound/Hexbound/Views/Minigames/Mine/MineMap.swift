import CoreGraphics
import Foundation

// MARK: - What stands where

/// The painting `mine-world` in mine units: 1000 across, y down. A new painting
/// needs these numbers, the wheel's hub in `LivingMine.metal` and the lamps in
/// `MineScene`.
enum MineMap {
    static let size = CGSize(width: 1000, height: 1791.7)

    struct Cave {
        /// What the camera shows of it.
        let box: CGRect
        let floor: Double
        /// The rails: from the far end to the shaft.
        let far: Double
        let near: Double
        let tag: CGPoint
        /// Where the miner digs, and which way he looks.
        let miner: Double
        let minerFacing: Double
        /// The boards over it while it is shut.
        let gate: CGPoint
        let gateWidth: Double
    }

    /// Tunnel by tunnel, as `GoldMineViewModel.mineNames`.
    static let caves: [Cave] = [
        Cave(box: CGRect(x: 585, y: 440, width: 415, height: 320), floor: 710, far: 905, near: 612,
             tag: CGPoint(x: 742, y: 470), miner: 925, minerFacing: 1, gate: CGPoint(x: 785, y: 735), gateWidth: 340),
        Cave(box: CGRect(x: 0, y: 590, width: 440, height: 390), floor: 948, far: 128, near: 392,
             tag: CGPoint(x: 245, y: 655), miner: 112, minerFacing: -1, gate: CGPoint(x: 226, y: 966), gateWidth: 335),
        Cave(box: CGRect(x: 575, y: 850, width: 425, height: 330), floor: 1118, far: 900, near: 640,
             tag: CGPoint(x: 760, y: 905), miner: 905, minerFacing: 1, gate: CGPoint(x: 790, y: 1128), gateWidth: 335),
    ]

    static let vault = CGRect(x: 60, y: 1070, width: 380, height: 320)
    static let vaultTag = CGPoint(x: 245, y: 1130)
    static let chest = CGPoint(x: 235, y: 1292)
    static let foreman = CGRect(x: 160, y: 235, width: 170, height: 157)
    /// Heroes with more tunnels than the painting has caves (an old allowance) keep them by the lake.
    static let lake = CGRect(x: 250, y: 1400, width: 500, height: 380)
    static let lakeTag = CGPoint(x: 500, y: 1450)

    static let shaft: Double = 500
    /// Where the cage waits, at the top of the shaft.
    static let top: Double = 390

    static func box(of tunnel: Int) -> CGRect { tunnel < caves.count ? caves[tunnel].box : lake }
    static func tag(of tunnel: Int) -> CGPoint {
        guard tunnel >= caves.count else { return caves[tunnel].tag }
        return CGPoint(x: lakeTag.x, y: lakeTag.y + CGFloat(tunnel - caves.count) * 70)
    }
}

// MARK: - Finds

/// A thing in the rock with a story. No reward: gold has to come from the server.
struct MineFind: Identifiable {
    let id: String
    let point: CGPoint
    let radius: CGFloat
    /// Seen only once this tunnel is open.
    var tunnel: Int?
    let title: (en: String, ru: String)
    let story: (en: String, ru: String)

    /// Found on this device.
    private static let key = "mine.finds"

    static var found: Set<String> { Set(UserDefaults.standard.stringArray(forKey: key) ?? []) }

    static func mark(_ id: String) {
        var all = found
        guard all.insert(id).inserted else { return }
        UserDefaults.standard.set(all.sorted(), forKey: key)
    }
}
