import SwiftUI

/// Canvas-based particle VFX overlay rendered via TimelineView for 60fps animation.
/// Placed between the main combat UI and the damage popup layer.
struct CombatVFXOverlay: View {
    let vfxManager: CombatVFXManager
    let speedMultiplier: Double

    var body: some View {
        // Not there while no effect is alive (see CombatVFXManager.isAnimating): an empty canvas
        // as large as the screen is still laid over everything in every frame.
        ZStack {
            if vfxManager.isAnimating {
                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        vfxManager.update(now: timeline.date, speed: max(0.1, speedMultiplier))
                        vfxManager.render(in: &context, size: size)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
