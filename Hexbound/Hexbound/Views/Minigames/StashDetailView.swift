import SwiftUI

// MARK: - Stash Detail View

/// The shared chest in the hero's room over the tavern: the same one that stands beside his
/// bag (`ChestSection`).
struct StashDetailView: View {
    @Environment(AppState.self) private var appState
    @State private var vm: StashViewModel?
    /// The room the chest stands in: it grows with it.
    @State private var room: UIImage?

    private var isCovered: Bool { vm?.showItemDetail == true || vm?.isShopOpen == true }

    var body: some View {
        ZStack {
            ScreenBackdrop(picture: room)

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
                Text("Your Chest")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .steppedAside(isCovered)
            }
        }
        .task(id: ChestStore.shared.tier) { room = await TavernRoom.of(tier: ChestStore.shared.tier).picture() }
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
