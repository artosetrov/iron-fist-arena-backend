import SwiftUI

// The «Лента» channel of the notification system (2026-12-18, Art: "a system of
// custom notifications for every activity in the game … not a dull widget at the
// bottom").
//
// What has no place on the screen it happens on — a quest, a challenge, an error —
// arrives on a forged iron ribbon that drops from under the header: a medallion
// that says what kind of news it is, one line (two at most) and one action.
// Money does not come here: it flies to the wallet (`CurrencyFlightCenter`).
//
// `appState.showToast(...)` raises it; `ToastOverlayView` holds it at the root.

struct HeraldRibbonView: View {
    let toast: ToastMessage
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
    @State private var glint: CGFloat = -0.5

    /// The medallion sits on the ribbon's left end, over the forked tail.
    private static let medallionSize: CGFloat = 46
    /// How far the action plate hangs below the ribbon.
    static let actionDrop: CGFloat = 18

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            medallion
            lines
            Spacer(minLength: 0)
        }
        .padding(.leading, LayoutConstants.spaceXS)
        .padding(.trailing, HeraldMetrics.tailWidth + LayoutConstants.spaceXS)
        // the line sits on the plate — the ribbon's top part; the tails hang below it
        .frame(height: HeraldMetrics.plateHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: HeraldMetrics.ribbonHeight, alignment: .top)
        .background(alignment: .top) { ribbon }
        .contentShape(Rectangle())
        .onTapGesture { onDismiss() }
        .overlay(alignment: .bottomTrailing) { actionPlate }
        .offset(y: dragOffset)
        .gesture(
            DragGesture()
                .onChanged { value in
                    // only upward: back under the header
                    if value.translation.height < 0 {
                        dragOffset = value.translation.height
                    }
                }
                .onEnded { value in
                    if value.translation.height < -24 {
                        withAnimation(MotionConstants.snappy) {
                            dragOffset = -(HeraldMetrics.ribbonHeight * 2)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            onDismiss()
                        }
                    } else {
                        withAnimation(MotionConstants.spring) {
                            dragOffset = 0
                        }
                    }
                }
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: MotionConstants.ribbonGlint).delay(0.3)) {
                glint = 1.2
            }
        }
        // A ribbon with nothing to do lets taps through: it lies over a
        // screen's tabs (Hero: HERO / STATUS) and ate the tap meant for them
        // (QA 2026-12-21, B56). It still leaves on its own timer.
        .allowsHitTesting(toast.actionLabel != nil && toast.action != nil)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(toast.subtitle.isEmpty ? toast.title : "\(toast.title): \(toast.subtitle)")
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityHint("Swipe up to dismiss")
    }

    // MARK: - Ribbon

    private var ribbonArt: some View {
        Image(decorative: "herald-ribbon")
            .resizable(
                capInsets: EdgeInsets(top: 0, leading: HeraldMetrics.capInset, bottom: 0, trailing: HeraldMetrics.capInset),
                resizingMode: .stretch
            )
            .frame(height: HeraldMetrics.ribbonHeight)
    }

    /// The painted ribbon, one pass of light over it, and the light of the news' kind under it.
    private var ribbon: some View {
        ribbonArt
            .overlay {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, DarkFantasyTheme.forgedGlowCore.opacity(0.45), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.3)
                    .offset(x: glint * geo.size.width)
                    .blendMode(.screen)
                }
                .mask { ribbonArt }
                .allowsHitTesting(false)
            }
            .compositingGroup()
            .shadow(color: toast.type.color.opacity(0.4), radius: 10)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 3)
    }

    // MARK: - Medallion

    private var medallion: some View {
        ZStack {
            ForgedIconPlate(kind: .round)
                .frame(width: Self.medallionSize, height: Self.medallionSize)
            glyph
                .frame(width: Self.medallionSize * 0.52, height: Self.medallionSize * 0.52)
        }
        .compositingGroup()
        .shadow(color: toast.type.color.opacity(0.6), radius: 6)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
    }

    @ViewBuilder
    private var glyph: some View {
        if let asset = toast.type.heraldAsset {
            Image(decorative: asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
        } else {
            // No painted mark for plain news yet.
            Image(systemName: "info")
                .font(DarkFantasyTheme.iconMedium.weight(.bold))
                .foregroundStyle(DarkFantasyTheme.heraldInk)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Lines

    // The plate's iron face is 33 pt tall (5 pt under the ribbon's top edge), so
    // the lines are set tighter than their line boxes and lifted a little:
    // Oswald's capitals sit low in theirs.

    @ViewBuilder
    private var lines: some View {
        if toast.subtitle.isEmpty {
            // One line of capitals; a message too long for that is set in two
            // lines of body type instead of being cut.
            ViewThatFits(in: .horizontal) {
                titleLine
                Text(toast.title)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.heraldInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .minimumScaleFactor(0.85)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
            .padding(.bottom, 2)
        } else {
            VStack(alignment: .leading, spacing: -5) {
                titleLine
                    .minimumScaleFactor(0.75)
                Text(toast.subtitle)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.heraldSubInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
            .padding(.bottom, 4)
        }
    }

    private var titleLine: some View {
        Text(toast.title)
            .font(DarkFantasyTheme.heraldTitle)
            .textCase(nil) // Pirata One: title case, never capitals (2026-12-21)
            .tracking(0.5)
            .foregroundStyle(DarkFantasyTheme.heraldInk)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    // MARK: - Action

    /// The one thing to do about it, on a kit plate hanging under the ribbon's right end.
    @ViewBuilder
    private var actionPlate: some View {
        if let label = toast.actionLabel, let action = toast.action {
            actionButton(label: label, action: action)
                .padding(.trailing, HeraldMetrics.tailWidth - LayoutConstants.spaceSM)
                .offset(y: Self.actionDrop)
        }
    }

    @ViewBuilder
    private func actionButton(label: String, action: @escaping () -> Void) -> some View {
        if toast.type == .error {
            Button(label) {
                action()
                onDismiss()
            }
            .buttonStyle(.dangerCompact)
        } else {
            Button(label) {
                action()
                onDismiss()
            }
            .buttonStyle(.compactPrimary)
        }
    }
}

extension ToastType {
    /// The painted mark on a ribbon's medallion; `nil` = no painted mark yet.
    var heraldAsset: String? {
        switch self {
        case .achievement: return "icon-wins"
        case .levelUp: return "reward-level-up"
        case .rankUp: return "icon-fortune-x3"
        case .quest: return "hud-quests"
        case .reward: return "hud-gift"
        case .success: return "herald-mark-check"
        case .error: return "fk-mark-cross"
        case .info: return nil
        }
    }
}
