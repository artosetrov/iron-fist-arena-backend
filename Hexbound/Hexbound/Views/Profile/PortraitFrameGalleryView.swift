import SwiftUI

/// FRAMES tab of the appearance editor: a try-on (2026-12-19, the canvas board
/// "Рамка героя: примерка"). The hero stands at the top in the frame tried on;
/// beside him its name, where it comes from, one button (WORN / WEAR / BUY ·
/// price / NOT EARNED YET) and the wallet. Below, every frame: a tap tries it on.
/// Buying sends the price out of the wallet to the hero.
struct PortraitFrameGalleryView: View {
    @Bindable var vm: PortraitFramesViewModel

    private static let stageSize = CGSize(width: 150, height: 230)
    private static let thumbWidth: CGFloat = 72
    /// Tallest canvas (arena-grandmaster, 1.35) — keeps every tile one height.
    private static let thumbHeight: CGFloat = thumbWidth * 1.36

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM),
        count: 3
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LayoutConstants.sectionGap) {
                HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                    stage
                    info
                }

                if vm.isLoading && vm.visibleFrames.isEmpty {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                        .frame(maxWidth: .infinity)
                        .padding(.top, LayoutConstants.spaceLG)
                } else {
                    LazyVGrid(columns: columns, spacing: LayoutConstants.spaceMS) {
                        tile(key: nil, art: .standard, name: "Standard", status: standardStatus)
                        ForEach(vm.visibleFrames) { entry in
                            if let art = PortraitFrameArt.named(entry.key) {
                                tile(key: entry.key, art: art, name: entry.name, status: vm.status(of: entry))
                            }
                        }
                    }
                }

                Text("Cosmetic only — stats don't change. Bought frames stay on the account; trophies come from bosses and arena ranks.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceSM)
            .padding(.bottom, LayoutConstants.spaceMD)
        }
        .task { await vm.load() }
    }

    private var standardStatus: PortraitFrameStatus {
        vm.equippedKey == nil ? .equipped : .owned
    }

    // MARK: - Stage: the hero in the frame tried on

    @ViewBuilder
    private var stage: some View {
        if let char = vm.character {
            HeroDollPortrait(
                name: char.characterName,
                characterClass: char.characterClass,
                avatar: char.avatar,
                level: char.level,
                frameKey: vm.previewKey,
                prestige: char.prestige,
                size: Self.stageSize
            ) { EmptyView() }
            .frame(width: Self.stageSize.width, height: Self.stageSize.height)
            .animation(.easeInOut(duration: MotionConstants.fast), value: vm.previewKey)
            // where a purchase's coins fly to
            .flightAnchor(PortraitFramesViewModel.stageAnchor)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your hero in the \(vm.previewName) frame")
        }
    }

    // MARK: - Info: name, where it comes from, the one button, the wallet

    private var info: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            Text("FRAME ON THE HERO")
                .font(DarkFantasyTheme.body.weight(.semibold))
                .foregroundStyle(DarkFantasyTheme.textTertiary)
            Text(vm.previewName.uppercased())
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(vm.previewHow)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            actionButton
                .padding(.top, LayoutConstants.space2XS)

            if let char = vm.character {
                CurrencyDisplay(gold: char.gold, gems: char.gems ?? 0, size: .compact)
                    .wallet()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var actionButton: some View {
        switch vm.previewStatus {
        case .equipped:
            Button("WORN") {}
                .buttonStyle(.primary)
                .disabled(true)
        case .owned:
            Button("WEAR") { vm.actOnPreview() }
                .buttonStyle(.primary)
        case .gold(let price):
            Button { vm.actOnPreview() } label: { buyLabel(price: price, gems: false) }
                .buttonStyle(.primary)
                .accessibilityLabel("Buy for \(price) gold")
        case .gems(let price):
            Button { vm.actOnPreview() } label: { buyLabel(price: price, gems: true) }
                .buttonStyle(.primary)
                .accessibilityLabel("Buy for \(price) gems")
        case .dungeon, .rank:
            Button("NOT EARNED YET") {}
                .buttonStyle(.ghost)
                .disabled(true)
        }
    }

    private func buyLabel(price: Int, gems: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text("BUY")
            Image(gems ? "icon-gems" : "icon-gold")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .accessibilityHidden(true)
            Text(price.formatted())
        }
    }

    // MARK: - Tiles

    private func tile(key: String?, art: PortraitFrameArt, name: String, status: PortraitFrameStatus) -> some View {
        let tried = vm.previewKey == key
        return Button {
            vm.pick(key)
        } label: {
            VStack(spacing: LayoutConstants.spaceXS) {
                PortraitFrameThumb(art: art, width: Self.thumbWidth) { heroPortrait }
                    .frame(width: Self.thumbWidth, height: Self.thumbHeight, alignment: .bottom)
                    .opacity(status.isLocked ? 0.55 : 1)
                Text(name)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                statusLabel(status)
                    .frame(height: LayoutConstants.iconMD)
            }
            .padding(.vertical, LayoutConstants.spaceMS)
            .padding(.horizontal, LayoutConstants.spaceSM + 2)
            .frame(maxWidth: .infinity)
            .background(ForgedPanel(small: true))
            .overlay {
                if tried {
                    GeometryReader { geo in
                        ItemSlotCorners(side: geo.size.width, height: geo.size.height)
                    }
                }
            }
        }
        .buttonStyle(ItemSlotPressStyle())
        .accessibilityLabel("\(name), \(status.spokenText)")
        .accessibilityAddTraits(tried ? .isSelected : [])
    }

    @ViewBuilder
    private func statusLabel(_ status: PortraitFrameStatus) -> some View {
        switch status {
        case .equipped:
            Text("WORN").font(DarkFantasyTheme.body.weight(.semibold)).foregroundStyle(DarkFantasyTheme.goldBright)
        case .owned:
            Text("OWNED").font(DarkFantasyTheme.body.weight(.semibold)).foregroundStyle(DarkFantasyTheme.success)
        case .gold(let p):
            CurrencyDisplay(gold: p, size: .mini, currencyType: .gold, animated: false)
        case .gems(let p):
            CurrencyDisplay(gold: 0, gems: p, size: .mini, currencyType: .gems, animated: false)
        case .dungeon, .rank:
            HStack(spacing: LayoutConstants.space2XS) {
                Image("icon-padlock")
                    .resizable()
                    .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                    .accessibilityHidden(true)
                Text(isRank(status) ? "RANK" : "BOSS")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
        }
    }

    private func isRank(_ status: PortraitFrameStatus) -> Bool {
        if case .rank = status { return true }
        return false
    }

    @ViewBuilder
    private var heroPortrait: some View {
        if let char = vm.character {
            AvatarImageView(skinKey: char.avatar, characterClass: char.characterClass, size: 120, standsInFrame: true)
        } else {
            DarkFantasyTheme.bgTertiary
        }
    }
}
