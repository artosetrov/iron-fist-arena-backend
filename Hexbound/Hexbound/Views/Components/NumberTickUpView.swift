import SwiftUI

// MARK: - Animated Number Counter (see docs/07_ui_ux/MOTION_AND_JUICE_AUDIT.md §3.9)
// Smoothly interpolates between old and new values.
// Usage: NumberTickUpView(value: viewModel.gold, style: .gold)

// MARK: - Tick Up Styles

// MARK: - Compact Variant for Inline Use

/// Small inline counter for currency displays, HP text, etc.
struct NumberTickUpText: View {
    let value: Int
    var color: Color = DarkFantasyTheme.textPrimary
    var font: Font = DarkFantasyTheme.body
    var duration: Double = MotionConstants.tickUpShort

    @State private var displayValue: Double = 0

    var body: some View {
        Text("\(Int(displayValue).formatted())")
            .font(font)
            .foregroundStyle(color)
            .monospacedDigit()
            .contentTransition(.numericText(value: displayValue))
            .onAppear { displayValue = Double(value) }
            .onChange(of: value) { _, newVal in
                withAnimation(.easeOut(duration: duration)) {
                    displayValue = Double(newVal)
                }
            }
    }
}
