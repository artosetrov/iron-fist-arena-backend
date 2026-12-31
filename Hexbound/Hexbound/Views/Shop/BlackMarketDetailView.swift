import SwiftUI

/// The black market — a back-alley screen whose only tenant is "The Scavenger".
///
/// Until 2026-10-14 this building existed on the hub map with `route: nil`,
/// which meant `resolvedCityBuildings` filtered it out of the map entirely
/// (it only appeared in the hub editor), and it carried an unlock level of 99
/// so the lock overlay would read "SOON". Meanwhile its actual content — the
/// Scavenger's timed contraband drop — was a widget stacked on top of the
/// shop's gear list. One building with no screen, one screen with two
/// merchants. This separates them.
///
/// Since 2026-12-24 the waiting is the show (Art: "old and boring"): the crate
/// comes down on its chain as the timer runs and can be knocked on
/// (`BlackMarketStage`); the crate's card and the counter stand under it.
struct BlackMarketDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: BlackMarketViewModel?

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()

            if let vm {
                content(vm)
                    .transaction { $0.animation = nil }

                // Claim reward ceremony
                if let rewardConfig = vm.claimRewardConfig {
                    ClaimRewardModalView(config: rewardConfig) {
                        rewardConfig.onDismiss?()
                        vm.claimRewardConfig = nil
                    }
                    .transition(.opacity)
                    .zIndex(ZLayer.ceremony)
                }
            } else {
                HexPulseLoader(.compact)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
        }
        .task {
            if vm == nil {
                vm = BlackMarketViewModel(appState: appState, cache: cache)
            }
            await vm?.load()
        }
        .onAppear {
            // Back alley behind the shop — it borrows the shop's room tone
            // until it earns art and a track of its own.
            AmbientManager.shared.setZone(.shop)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
        }
    }

    // MARK: - Content

    @ViewBuilder
    private func content(_ vm: BlackMarketViewModel) -> some View {
        VStack(spacing: 0) {
            BlackMarketStage(state: vm.contrabandState)

            currencyBar(vm)

            VStack(spacing: LayoutConstants.spaceSM) {
                ContrabandWidget(
                    state: vm.contrabandState,
                    canAfford: vm.canAfford,
                    isClaiming: vm.isClaiming,
                    onClaim: { Task { await vm.claim() } },
                    onRefresh: { Task { await vm.load() } }
                )
                lore
            }
            .padding(.vertical, LayoutConstants.spaceMS)
            .background(DarkFantasyTheme.bgAbyss.ignoresSafeArea(edges: .bottom))
        }
    }

    // MARK: - Lore

    private var lore: some View {
        Text(tr("A new crate every 2 hours. Odd crates are free, even ones cost gold.", "Новый ящик каждые 2 часа. Нечётные даром, чётные за золото."))
            .font(DarkFantasyTheme.caption)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .multilineTextAlignment(.center)
            // Two lines when it needs them: over a full counter its end was cut (QA 2026-12-29).
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Currency Bar

    @ViewBuilder
    private func currencyBar(_ vm: BlackMarketViewModel) -> some View {
        HStack(spacing: 0) {
            HeroPurse(gold: vm.gold, gems: vm.gems, opensShop: true)

            Spacer(minLength: LayoutConstants.spaceXS)

            Button {
                appState.mainPath.append(AppRoute.currencyPurchase())
            } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    GameGlyph("plus")
                        .font(DarkFantasyTheme.body.bold())
                    Text(tr("Get More", "Взять ещё"))
                }
            }
            .buttonStyle(.getMore)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceMD)
        .padding(.bottom, LayoutConstants.spaceSM)
        .background(ShopCounterBackground(style: .blackMarket))
    }
}
