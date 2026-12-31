import SwiftUI

/// The project's modal container.
///
/// Before 2026-10-14 there was none. Thirty-four screens each built their own
/// backdrop, centred their own card and repeated the same nine ornamental
/// modifiers with slightly different numbers — `cornerBrackets(length: 16)`
/// here, `18` there, `22` in the design-system version nobody called. The
/// backdrop alone was written four ways (`bgModal`, `bgBackdrop`,
/// `bgAbyss.opacity(0.85)`, `Color.black.opacity(0.55)`), closing behaviour
/// differed per modal, and nothing could be dismissed by swiping down.
///
/// This owns the parts that should not vary — backdrop, centring, transition,
/// dismissal — and delegates the card itself to `.modalOverlay(accent:)` in
/// `Theme/CardStyles.swift`, which already described the canonical frame. The
/// accent parameter is why that modifier went unused: modals need the colour
/// of their meaning (item rarity, danger, stamina), not always gold.
///
/// Usage:
/// ```
/// if showResult {
///     GameModal(accent: DarkFantasyTheme.danger, onDismiss: { showResult = false }) {
///         VStack { ... }
///     }
///     .zIndex(ZLayer.modal)
/// }
/// ```
struct GameModal<Content: View>: View {
    var accent: Color = DarkFantasyTheme.goldBright
    /// Confirmations and anything with a consequence set this false, so a
    /// stray tap outside cannot answer the question for the player. A tap that
    /// cancels — "stay", "keep playing" — is not an answer in that sense and
    /// can stay on.
    var dismissOnBackdropTap: Bool = true
    /// Set when a backdrop tap means something other than dismissal. The
    /// dungeon treasure modal uses it to skip its count-up animation. When
    /// this is set it replaces the dismissal entirely, and
    /// `dismissOnBackdropTap` no longer applies.
    var onBackdropTap: (() -> Void)? = nil
    var dismissOnSwipeDown: Bool = true
    var maxWidth: CGFloat = 320
    /// Scale applied to the whole card, frame included. Modals do not scale in
    /// (see TalentsTabView's note on the no-scale rule) — this exists for the
    /// dungeon treasure chest, where the bounce *is* the reward beat and the
    /// ornamental frame has to bounce with it. Leave it at 1 everywhere else.
    var cardScale: CGFloat = 1
    let onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @State private var dragOffset: CGFloat = 0

    /// Past this many points the modal closes on release.
    private static var dismissThreshold: CGFloat { 110 }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgBackdrop
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    if let onBackdropTap {
                        onBackdropTap()
                        return
                    }
                    guard dismissOnBackdropTap else { return }
                    onDismiss()
                }
                // VoiceOver reaches the card directly; the backdrop is a
                // pointer affordance, not content.
                .accessibilityHidden(true)

            content()
                .modalOverlay(accent: accent)
                .frame(maxWidth: maxWidth)
                .padding(.horizontal, LayoutConstants.screenPadding)
                .scaleEffect(cardScale)
                .offset(y: dragOffset)
                .gesture(dragGesture, including: dismissOnSwipeDown ? .all : .subviews)
        }
        // Opacity only — the project does not scale modals in (see
        // TalentsTabView's note on the no-scale rule).
        .transition(.opacity)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                // Downward only: an upward drag should not lift the card off
                // the backdrop.
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if value.translation.height > Self.dismissThreshold {
                    onDismiss()
                }
                withAnimation(MotionConstants.spring) { dragOffset = 0 }
            }
    }
}

// MARK: - Forged dialog (replaces system .alert / .confirmationDialog)

/// The painted medallion that crowns a forged dialog — it says what kind of
/// question this is before a word is read.
enum ForgedMedal {
    case skull, key, flag, scroll, padlock

    var asset: String {
        switch self {
        case .skull: "dialog-medal-skull"
        case .key: "dialog-medal-key"
        case .flag: "dialog-medal-flag"
        case .scroll: "dialog-medal-scroll"
        case .padlock: "icon-padlock"
        }
    }

    var accent: Color {
        switch self {
        case .skull, .flag: DarkFantasyTheme.danger
        default: DarkFantasyTheme.goldBright
        }
    }
}

struct ForgedDialogAction: Identifiable {
    enum Role { case primary, destructive, cancel, secondary }
    let id = UUID()
    let title: String
    var role: Role = .primary
    let action: () -> Void

    static func cancel(_ title: String = "Cancel", _ action: @escaping () -> Void = {}) -> ForgedDialogAction {
        ForgedDialogAction(title: title, role: .cancel, action: action)
    }
}

struct ForgedDialogField {
    let placeholder: String
    let text: Binding<String>
    var keyboard: UIKeyboardType = .default
    var autocapitalization: TextInputAutocapitalization = .sentences
}

/// The game's own dialog: medallion, Pirata title, forged rail, body, stacked
/// forged buttons. Destructive answers sit on crimson; the way out is always
/// the last, quietest plate.
struct ForgedDialogView: View {
    let title: String
    var medal: ForgedMedal = .scroll
    var message: String? = nil
    var field: ForgedDialogField? = nil
    let actions: [ForgedDialogAction]
    let onDismiss: () -> Void

    @FocusState private var fieldFocused: Bool

    private var cancelAction: ForgedDialogAction? { actions.first { $0.role == .cancel } }

    var body: some View {
        GameModal(
            accent: medal.accent,
            dismissOnBackdropTap: cancelAction != nil,
            dismissOnSwipeDown: cancelAction != nil,
            onDismiss: { run(cancelAction) }
        ) {
            VStack(spacing: LayoutConstants.spaceMD) {
                Image(medal.asset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 92, height: 92)
                    .shadow(color: medal.accent.opacity(0.35), radius: 14)
                    .padding(.top, -LayoutConstants.spaceXL - 46)
                    .accessibilityHidden(true)

                Text(title)
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                ForgedDivider(railHeight: 7)
                    .frame(height: 14)
                    .padding(.horizontal, LayoutConstants.spaceLG)

                if let message {
                    Text(message)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, LayoutConstants.spaceXS)
                }

                if let field {
                    TextField(field.placeholder, text: field.text)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .keyboardType(field.keyboard)
                        .textInputAutocapitalization(field.autocapitalization)
                        .autocorrectionDisabled()
                        .focused($fieldFocused)
                        .forgedInput(focused: fieldFocused)
                }

                // A long list of answers (a report's reasons) scrolls on a short phone.
                ViewThatFits(in: .vertical) {
                    answers
                    ScrollView(showsIndicators: false) { answers }
                }
                .padding(.top, LayoutConstants.spaceXS)
            }
            .padding(.top, LayoutConstants.spaceXL)
        }
        .zIndex(ZLayer.modal)
    }

    private var answers: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ForEach(ordered) { action in
                button(for: action)
            }
        }
    }

    /// Answers first, the way out last.
    private var ordered: [ForgedDialogAction] {
        actions.filter { $0.role != .cancel } + actions.filter { $0.role == .cancel }
    }

    @ViewBuilder
    private func button(for action: ForgedDialogAction) -> some View {
        let tap = { run(action) }
        switch action.role {
        case .primary: Button(action.title, action: tap).buttonStyle(PrimaryButtonStyle())
        case .destructive: Button(action.title, action: tap).buttonStyle(DangerButtonStyle())
        case .secondary: Button(action.title, action: tap).buttonStyle(SecondaryButtonStyle())
        case .cancel: Button(action.title, action: tap).buttonStyle(GhostButtonStyle())
        }
    }

    /// The answer runs first, then the dialog closes: a dialog bound to
    /// data ("the hero to delete") clears that data when it closes.
    private func run(_ action: ForgedDialogAction?) {
        action?.action()
        onDismiss()
    }
}

/// Hosts the dialog over the screen that asks it. Game screens are full-bleed
/// with the navigation bar hidden, so an overlay covers the whole phone.
private struct ForgedDialogHost: ViewModifier {
    @Binding var isPresented: Bool
    let make: () -> ForgedDialogView

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    make().transition(.opacity)
                }
            }
            .animation(.easeOut(duration: MotionConstants.overlayFade), value: isPresented)
    }
}

extension View {
    /// A forged replacement for `.alert` / `.confirmationDialog`.
    func forgedDialog(
        _ title: String,
        isPresented: Binding<Bool>,
        medal: ForgedMedal = .scroll,
        message: String? = nil,
        field: ForgedDialogField? = nil,
        actions: [ForgedDialogAction]
    ) -> some View {
        modifier(ForgedDialogHost(isPresented: isPresented) {
            ForgedDialogView(
                title: title, medal: medal, message: message, field: field,
                actions: actions, onDismiss: { isPresented.wrappedValue = false }
            )
        })
    }
}

// MARK: - The stamina refill's question

/// `GET /api/stamina/refill`: what today's next refill costs.
struct StaminaRefillQuote: Decodable, Equatable {
    /// Nil when the day's refills are used up.
    let cost: Int?
    /// The one after it; nil when this is the day's last.
    let nextCost: Int?
    /// Refills left today, this one counted.
    let left: Int
    let gems: Int
}

/// Root layer: any screen can run out of stamina, so the question is not any
/// one screen's. Nothing is taken before the price has been seen and pressed.
struct StaminaRefillLayer: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ZStack {
            if let quote = appState.staminaRefill, let cost = quote.cost {
                ForgedDialogView(
                    title: "Refill Stamina?",
                    medal: .key,
                    message: message(quote, cost: cost),
                    actions: actions(quote, cost: cost),
                    onDismiss: { appState.staminaRefill = nil }
                )
                .accessibilityAddTraits(.isModal)
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: MotionConstants.overlayFade), value: appState.staminaRefill)
    }

    private func message(_ quote: StaminaRefillQuote, cost: Int) -> String {
        let bar = "A full bar for \(cost.formatted()) gems.\nYou have \(quote.gems.formatted())."
        guard let next = quote.nextCost else { return bar + "\nThis is the last refill today." }
        return bar + "\nThe next one today costs \(next.formatted())."
    }

    private func actions(_ quote: StaminaRefillQuote, cost: Int) -> [ForgedDialogAction] {
        if quote.gems < cost {
            return [
                ForgedDialogAction(title: "Get More Gems") {
                    appState.mainPath.append(AppRoute.currencyPurchase(initialTab: 1))
                },
                .cancel("Not Now"),
            ]
        }
        return [
            ForgedDialogAction(title: "Refill for \(cost.formatted()) Gems") {
                Task { await CharacterService(appState: appState).refillStamina(expectedCost: cost) }
            },
            .cancel("Not Now"),
        ]
    }
}
