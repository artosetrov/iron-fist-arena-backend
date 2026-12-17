import SwiftUI

/// FRAMES tab of the appearance editor: every portrait frame with the hero's own
/// portrait in its window, what it costs or how it is earned, and the plain ring
/// ("No frame") first. Owned frames equip on tap.
struct PortraitFrameGalleryView: View {
    @Bindable var vm: PortraitFramesViewModel

    private static let thumbWidth: CGFloat = 96
    /// Tallest canvas (arena-grandmaster, 1.35) — keeps every tile one height.
    private static let thumbHeight: CGFloat = thumbWidth * 1.36

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM),
        count: 3
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
                Text("Worn around your portrait in every duel. Cosmetic only — stats don't change.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if vm.isLoading && vm.visibleFrames.isEmpty {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                        .frame(maxWidth: .infinity)
                        .padding(.top, LayoutConstants.spaceLG)
                } else {
                    LazyVGrid(columns: columns, spacing: LayoutConstants.spaceSM) {
                        noFrameTile
                        ForEach(vm.visibleFrames) { entry in
                            if let art = PortraitFrameArt.named(entry.key) {
                                frameTile(entry, art: art)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceSM)
            .padding(.bottom, LayoutConstants.spaceMD)
        }
        .sheet(item: $vm.pendingPurchase) { entry in
            purchaseSheet(entry)
                .presentationDetents([.height(560), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(DarkFantasyTheme.bgSecondary)
        }
        .task { await vm.load() }
    }

    // MARK: - Tiles

    private var noFrameTile: some View {
        let selected = vm.equippedKey == nil
        return Button {
            vm.takeOff()
        } label: {
            tileChrome(selected: selected, dimmed: false) {
                heroPortrait
                    .frame(width: Self.thumbWidth * 0.74, height: Self.thumbWidth * 0.74 * 1.14)
                    .clipShape(DicePortraitArchShape())
                    .overlay(DicePortraitArchShape().stroke(DarkFantasyTheme.gold.opacity(0.85), lineWidth: 2))
                    .frame(width: Self.thumbWidth, height: Self.thumbHeight, alignment: .bottom)
            } name: {
                "No frame"
            } status: {
                Text(selected ? "Equipped" : "Plain ring")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(selected ? DarkFantasyTheme.success : DarkFantasyTheme.textSecondary)
            }
        }
        .buttonStyle(.scalePress)
        .accessibilityLabel("No frame, \(selected ? "equipped" : "plain ring")")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func frameTile(_ entry: PortraitFrameEntry, art: PortraitFrameArt) -> some View {
        let status = vm.status(of: entry)
        let selected = status == .equipped
        return Button {
            vm.tap(entry)
        } label: {
            tileChrome(selected: selected, dimmed: status.isLocked) {
                PortraitFrameThumb(art: art, width: Self.thumbWidth) { heroPortrait }
                    .frame(width: Self.thumbWidth, height: Self.thumbHeight, alignment: .bottom)
                    .overlay(alignment: .topTrailing) {
                        if status.isLocked {
                            Image("icon-padlock")
                                .resizable()
                                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                                .accessibilityHidden(true)
                        }
                    }
            } name: {
                entry.name
            } status: {
                statusLabel(status)
            }
        }
        .buttonStyle(.scalePress)
        .accessibilityLabel("\(entry.name), \(status.spokenText)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func tileChrome<Art: View, Status: View>(
        selected: Bool,
        dimmed: Bool,
        @ViewBuilder art: () -> Art,
        name: () -> String,
        @ViewBuilder status: () -> Status
    ) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            art()
                .opacity(dimmed ? 0.55 : 1)
            Text(name())
                .font(DarkFantasyTheme.body.bold())
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            status()
                .frame(height: LayoutConstants.iconMD)
        }
        .padding(.vertical, LayoutConstants.spaceSM)
        .padding(.horizontal, LayoutConstants.spaceXS)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .fill(DarkFantasyTheme.bgDarkPanel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(
                    selected ? DarkFantasyTheme.goldBright : DarkFantasyTheme.borderMedium.opacity(DarkFantasyTheme.opacityStrong),
                    lineWidth: selected ? 3 : 1.5
                )
        )
    }

    @ViewBuilder
    private func statusLabel(_ status: PortraitFrameStatus) -> some View {
        switch status {
        case .equipped:
            Text("Equipped").font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.success)
        case .owned:
            Text("Owned").font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.goldBright)
        case .gold(let p):
            CurrencyDisplay(gold: p, size: .mini, currencyType: .gold, animated: false)
        case .gems(let p):
            CurrencyDisplay(gold: 0, gems: p, size: .mini, currencyType: .gems, animated: false)
        case .dungeon:
            Text("Dungeon").font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.textSecondary)
        case .rank(let tier):
            Text(tier).font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.textSecondary)
        }
    }

    @ViewBuilder
    private var heroPortrait: some View {
        if let char = vm.character {
            AvatarImageView(skinKey: char.avatar, characterClass: char.characterClass, size: 160)
        } else {
            DarkFantasyTheme.bgTertiary
        }
    }

    // MARK: - Purchase sheet

    @ViewBuilder
    private func purchaseSheet(_ entry: PortraitFrameEntry) -> some View {
        let status = vm.status(of: entry)
        let affordable = vm.canAfford(status)
        VStack(spacing: LayoutConstants.spaceMD) {
            Text("CONFIRM PURCHASE")
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .padding(.top, LayoutConstants.spaceLG)

            if let art = PortraitFrameArt.named(entry.key) {
                PortraitFrameThumb(art: art, width: 150) { heroPortrait }
                    .accessibilityHidden(true)
            }

            VStack(spacing: LayoutConstants.spaceXS) {
                Text(entry.name)
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text("Cosmetic only — stats don't change")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }

            HStack {
                Text("Price")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer()
                statusLabel(status)
            }
            .padding(LayoutConstants.spaceMD)
            .background(
                RoundedRectangle(cornerRadius: LayoutConstants.panelRadius)
                    .fill(DarkFantasyTheme.bgTertiary)
            )
            .padding(.horizontal, LayoutConstants.spaceMD)

            HStack(spacing: LayoutConstants.spaceSM) {
                Button("CANCEL") {
                    vm.pendingPurchase = nil
                }
                .buttonStyle(.ghost)

                if affordable {
                    Button("BUY & EQUIP") {
                        vm.confirmPurchase()
                    }
                    .buttonStyle(.primary)
                } else {
                    // No dead end: short on currency → straight to the shop.
                    Button("GET MORE") {
                        vm.pendingPurchase = nil
                        vm.openShop()
                    }
                    .buttonStyle(.primary)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceMD)

            Spacer(minLength: 0)
        }
    }
}
