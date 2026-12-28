#if DEBUG
import SwiftUI

/// Throwaway branch: hero creation, the dragon's cards and the small signs, photographed.
struct FaceDoorPreviewView: View {
    static var isOn: Bool { ProcessInfo.processInfo.environment["FACE_DOOR_PREVIEW"] == "1" }

    private enum Screen { case nothing, forge }

    @Environment(AppState.self) private var appState
    @State private var vm = OnboardingViewModel()
    @State private var screen: Screen = .nothing
    @State private var number = 0

    private static let looks = ["human": "human_m_knight", "orc": "orc_m_brute", "skeleton": "skeleton_m_bone_warrior",
                                "demon": "demon_m_infernal", "dogfolk": "dogfolk_m_alpha"]

    var body: some View {
        NavigationStack {
            ZStack {
                DarkFantasyTheme.bgAbyss.ignoresSafeArea()
                switch screen {
                case .nothing: EmptyView()
                case .forge: OnboardingDetailView(vm: vm)
                }
            }
        }
        .task { await tour() }
    }

    private func tour() async {
        MockData.injectIntoAppState(appState)
        IntroFilm.markSeen()
        vm.allSkins = Self.looks.map { origin, key in
            AppearanceSkin(id: key, skinKey: key, name: key, origin: origin, gender: "male", rarity: "common",
                           priceGold: 0, priceGems: 0, imageUrl: nil, imageKey: key, isDefault: true, sortOrder: 0, owned: true)
        }
        vm.selectedSkinKey = "human_m_knight"
        try? await Task.sleep(for: .seconds(2))
        screen = .forge
        await stop("race human")
        withAnimation(MotionConstants.smooth) { vm.selectOrigin(.demon) }
        await stop("race demon")
        withAnimation(MotionConstants.smooth) { vm.step = 1; vm.selectedClass = .tank }
        await stop("class tank")
        withAnimation(MotionConstants.smooth) { vm.step = 2; vm.characterName = "Stormfirebreaker" }
        await stop("long name")
        say("end")
    }

    private func stop(_ name: String, after seconds: Double = 5) async {
        try? await Task.sleep(for: .seconds(seconds))
        number += 1
        say(name)
        guard let path = ProcessInfo.processInfo.environment["TOUR_ACK"] else { return }
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(300))
            let taken = (try? String(contentsOfFile: path, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= number { return }
        }
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
