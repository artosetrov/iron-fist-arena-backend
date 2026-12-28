import SwiftUI

/// Subtle horizontal shimmer effect for premium/featured cards.
/// Usage: `.shimmer()` for gold, `.shimmer(color: .cyan)` for gems.
/// Use `isActive: false` to conditionally disable without removing the modifier.
struct ShimmerModifier: ViewModifier {
    let color: Color
    let duration: Double
    let isActive: Bool
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        if isActive {
            content
                .overlay(
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, color.opacity(0.08), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width)
                        .offset(x: phase * geo.size.width)
                    }
                    // The sweep is decoration. Without this it caught taps as
                    // it slid across the button it decorates — the reward
                    // card's CONTINUE ignored taps until it moved on
                    // (QA 2026-12-16).
                    .allowsHitTesting(false)
                    // Nor for VoiceOver: the sweep stretched the button's frame
                    // past its plate, and its centre fell beside the word.
                    .accessibilityHidden(true)
                )
                .clipped()
                .onAppear {
                    withAnimation(
                        .easeInOut(duration: duration)
                        .repeatForever(autoreverses: false)
                    ) {
                        phase = 1
                    }
                }
        } else {
            content
        }
    }
}

extension View {
    /// Add a shimmer sweep effect. Default: gold color, 4s cycle, always active.
    func shimmer(
        color: Color = DarkFantasyTheme.gold,
        duration: Double = 4,
        isActive: Bool = true
    ) -> some View {
        modifier(ShimmerModifier(color: color, duration: duration, isActive: isActive))
    }
}
