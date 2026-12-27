import SwiftUI

// MARK: - Layer 1: Inline Feedback System
// Replaces ~100 unnecessary toasts with on-element visual feedback.
// Pattern: flash border on element + floating text + haptic = user knows action succeeded.

/// Floating text that drifts upward and fades out (e.g., "+120 gold", "EQUIPPED", "+50 HP").
struct FloatingFeedbackText: View {
    let text: String
    let color: Color
    @Binding var isVisible: Bool

    @State private var offsetY: CGFloat = 0
    @State private var opacity: Double = 0

    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.cardTitle)
            .foregroundStyle(color)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 3, y: 1)
            .offset(y: offsetY)
            .opacity(opacity)
            .onChange(of: isVisible) { _, visible in
                if visible {
                    // Reset
                    offsetY = 0
                    opacity = 1
                    // Animate float up + fade
                    withAnimation(.easeOut(duration: 1.0)) {
                        offsetY = -28
                    }
                    withAnimation(.easeOut(duration: 1.0).delay(0.5)) {
                        opacity = 0
                    }
                    // Auto-hide after animation
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        isVisible = false
                    }
                }
            }
            .allowsHitTesting(false)
    }
}

// MARK: - View Modifiers for Convenience

extension View {

}
