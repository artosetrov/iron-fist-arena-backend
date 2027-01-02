import SwiftUI

// MARK: - Stash Detail View

/// The shared chest in the tavern: the same one that stands beside the hero's bag
/// (`ChestSection`).
struct StashDetailView: View {
    @Environment(AppState.self) private var appState
    @State private var vm: StashViewModel?

    private var isCovered: Bool { vm?.showItemDetail == true || vm?.isShopOpen == true }

    var body: some View {
        ZStack {
            // The chest stands in the tavern
            ScreenBackdrop(image: "bg-tavern")

            if let vm {
                ScrollView {
                    ChestSection(vm: vm)
                        .padding(.vertical, LayoutConstants.spaceSM)
                }
                ChestOverlays(vm: vm)
            } else {
                HexPulseLoader(.compact)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton().steppedAside(isCovered)
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(tr("Your Chest", "Твой сундук"))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .steppedAside(isCovered)
            }
        }
        .onAppear {
            if vm == nil { vm = StashViewModel(appState: appState) }
            // The chest lives in the tavern — same room, same sound.
            AmbientManager.shared.setZone(.tavern)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
        }
    }
}
