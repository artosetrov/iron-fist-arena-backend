import SwiftUI

/// The App Store sent no prices: say so and offer to ask again.
struct StorePricesNotice: View {
    let isLoading: Bool
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("The App Store isn’t answering, so prices can’t be shown. Check your connection and try again.", "App Store не отвечает, поэтому цены показать нельзя. Проверь связь и попробуй ещё раз."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onRetry) {
                Text(tr("Try Again", "Ещё раз"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
            .buttonLoading(isLoading)
            .disabled(isLoading)
        }
        .padding(LayoutConstants.cardPadding)
        .frame(maxWidth: .infinity)
        .forgedPanel()
    }
}
