import SwiftUI

struct TabSwitcher: View {
    let tabs: [String]
    @Binding var selectedIndex: Int
    /// Optional per-tab "+N" badges. If provided, `badges.count` must equal `tabs.count`.
    /// A `nil` entry or a value `<= 0` renders no badge; positive values render a gold
    /// "+N" capsule anchored at the top-trailing corner of the matching tab cell.
    /// Using per-tab positioning (vs a single `.trailing` overlay on the whole switcher)
    /// keeps badges correctly anchored when tabs are added or reordered.
    var badges: [Int?]? = nil
    /// How `badges` read. `.points` — "+N" unspent points, gently pulsing (Hero).
    /// `.count` — plain "N" unread items, no pulse (Messages).
    var badgeStyle: BadgeStyle = .points
    /// The tab the guide can light, and under what name.
    var guideTab: (index: Int, anchor: String)?
    @Namespace private var tabNamespace
    @State private var badgePulse = false

    enum BadgeStyle {
        case points
        case count
    }

    /// How far the chosen tab's gold plate sits inside the trough.
    private static let plateInset: CGFloat = 3

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs.indices, id: \.self) { index in
                Button {
                    HapticManager.selection()
                    SFXManager.shared.play(.uiTap)
                    withAnimation(MotionConstants.tabIndicatorSlide) {
                        selectedIndex = index
                    }
                } label: {
                    // Pirata One reads in title case; older call sites still pass caps.
                    Text(tabs[index] == tabs[index] ? tabs[index].capitalized.replacingOccurrences(of: "Pvp", with: "PvP") : tabs[index])
                        .font(DarkFantasyTheme.buttonLabelCompact)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(
                            selectedIndex == index ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.textSecondary
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, LayoutConstants.spaceSM)
                        // The chosen tab is a gold plate lying in the iron trough; it slides to the next one.
                        .background {
                            if selectedIndex == index {
                                ForgedPlate(family: .gold)
                                    .padding(Self.plateInset)
                                    .matchedGeometryEffect(id: "tabIndicator", in: tabNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.scalePress)
                .guideAnchor(guideTab?.index == index ? guideTab?.anchor : nil)
                .accessibilityLabel(tabAccessibilityLabel(index))
            }
        }
        // The trough: the outline plate of the «Плита» kit.
        .background(ForgedPlate(family: .smoke))
        .compositingGroup()
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.3), radius: 4, y: 2)
        .overlay(alignment: .top) { badgeOverlay }
        .onAppear {
            guard hasAnyBadge, badgeStyle == .points else { return }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                badgePulse = true
            }
        }
        .onDisappear { badgePulse = false }
        .gesture(
            DragGesture(minimumDistance: 30, coordinateSpace: .local)
                .onEnded { value in
                    let horizontal = value.translation.width
                    let vertical = abs(value.translation.height)
                    // Only trigger if horizontal swipe is dominant
                    guard abs(horizontal) > vertical else { return }
                    if horizontal < 0 && selectedIndex < tabs.count - 1 {
                        HapticManager.selection()
                        SFXManager.shared.play(.uiTap)
                        withAnimation(MotionConstants.tabIndicatorSlide) {
                            selectedIndex += 1
                        }
                    } else if horizontal > 0 && selectedIndex > 0 {
                        HapticManager.selection()
                        SFXManager.shared.play(.uiTap)
                        withAnimation(MotionConstants.tabIndicatorSlide) {
                            selectedIndex -= 1
                        }
                    }
                }
        )
    }

    // MARK: - Badges

    private var hasAnyBadge: Bool {
        guard let badges else { return false }
        return badges.contains(where: { ($0 ?? 0) > 0 })
    }

    private func badgeCount(at index: Int) -> Int {
        guard let badges, badges.count == tabs.count else { return 0 }
        return badges[index] ?? 0
    }

    /// Unread counts are part of the tab's own label ("BATTLES, 2 unread");
    /// points keep their separate badge element, as before.
    private func tabAccessibilityLabel(_ index: Int) -> String {
        let count = badgeCount(at: index)
        guard badgeStyle == .count, count > 0 else { return tabs[index] }
        return tr("\(tabs[index]), \(count) unread", "\(tabs[index]), непрочитанных: \(count)")
    }

    @ViewBuilder
    private var badgeOverlay: some View {
        if let badges, badges.count == tabs.count, hasAnyBadge {
            GeometryReader { geo in
                let tabWidth = geo.size.width / CGFloat(tabs.count)
                ForEach(tabs.indices, id: \.self) { index in
                    if let count = badges[index], count > 0 {
                        pointsBadge(count)
                            // Top-trailing corner of the tab cell, nudged inward
                            // so the capsule sits over the cell — not between cells.
                            .position(
                                x: tabWidth * CGFloat(index) + tabWidth - LayoutConstants.spaceMD,
                                // Lifted so the stud clears the label: "+122"
                                // sat on STATUS / TALENTS (QA 2026-12-20, B28).
                                y: -LayoutConstants.spaceSM
                            )
                            .accessibilityLabel("\(count) \(tabs[index].lowercased()) points available")
                            .accessibilityHidden(badgeStyle == .count)
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }

    /// The kit's red stud (`fk-stud`) with the count on it (2026-12-19, the Hero board).
    /// Two digits and more stretch it sideways a little.
    private func pointsBadge(_ count: Int) -> some View {
        Text(badgeStyle == .points ? "+\(count)" : (count > 99 ? "99+" : "\(count)"))
            .font(DarkFantasyTheme.badge)
            .foregroundStyle(DarkFantasyTheme.badgeStudInk)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 0, y: 1)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 5)
            .frame(minWidth: 24, minHeight: 24)
            .background(Image(decorative: "fk-stud").resizable())
            .shadow(
                color: DarkFantasyTheme.danger.opacity(badgePulse ? 0.7 : 0.15),
                radius: badgePulse ? 8 : 3
            )
    }
}
