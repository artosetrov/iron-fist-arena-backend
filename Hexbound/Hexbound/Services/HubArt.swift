import SwiftUI
import UIKit

/// The city's paintings, unpacked before the hub is on screen.
///
/// `Image("name")` unpacks a PNG on the first frame that draws it. For a new
/// hero that frame held the whole city at once (every building, the terrain),
/// and the game froze on the way out of hero creation (tech audit 2026-12-22,
/// T1). `prewarmCity` does that work on a background thread while a ceremony is
/// playing; the hub then draws the unpacked copies. Without a prewarm nothing
/// breaks: the image is unpacked on first draw, as before.
@MainActor
enum HubArt {
    static let terrain = "bg-hub"
    static let dungeonTerrain = "bg-dungeon-map"

    /// `NSCache`, so memory pressure can take the unpacked copies back.
    private static let unpacked = NSCache<NSString, UIImage>()
    private static var inFlight: Set<String> = []

    /// The painting, unpacked if it was prewarmed.
    static func image(_ name: String) -> UIImage? {
        unpacked.object(forKey: name as NSString) ?? UIImage(named: name)
    }

    /// Everything the city shows a hero of this level.
    static func prewarmCity(level: Int) {
        let buildings = defaultCityBuildings
            .filter { $0.route != nil }
            .map { building -> String in
                guard !BuildingUnlockConfig.isUnlocked(building.id, characterLevel: level) else {
                    return building.imageName
                }
                return SealedArt.name(for: building.imageName) ?? building.imageName
            }
        prewarm([terrain] + buildings, priority: .userInitiated)
    }

    static func prewarm(_ names: [String], priority: TaskPriority) {
        let missing = names.filter { name in
            unpacked.object(forKey: name as NSString) == nil && !inFlight.contains(name)
        }
        guard !missing.isEmpty else { return }
        inFlight.formUnion(missing)
        Task.detached(priority: priority) {
            for name in missing {
                let ready = UIImage(named: name)?.preparingForDisplay()
                await MainActor.run {
                    if let ready { unpacked.setObject(ready, forKey: name as NSString) }
                    inFlight.remove(name)
                }
            }
        }
    }
}
