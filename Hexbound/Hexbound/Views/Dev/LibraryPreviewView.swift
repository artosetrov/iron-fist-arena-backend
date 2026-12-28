#if DEBUG
import SwiftUI

// MARK: - The Library without a server

/// Opens the Library straight from the launch for a hero of level 25 and walks it, for the
/// pictures of `.github/workflows/library-pictures.yml`:
///
///     LIBRARY_PREVIEW=1        the walk; `[tour] <name>` marks a picture
///     LIBRARY_PREVIEW=hand     the shelves only, to try it by hand
///     LIBRARY_PREVIEW=world    the same, and the seals lead out: the map and the city's houses
///
/// The text is the live one, from the site: the walk needs the internet.
struct LibraryPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["LIBRARY_PREVIEW"] }

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var isBookOpen = true
    @State private var model = LoreLibraryModel()
    @State private var isReady = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if isReady {
                if Self.mode == "world" { world } else { LoreLibraryView(model: model) }
            }
        }
        .task {
            MockData.injectIntoAppState(appState)
            cache.cacheDungeonProgress(["training_camp": 10])
            isReady = true
            if Self.mode == "1" { await walk() }
        }
    }

    private var world: some View {
        @Bindable var state = appState
        return NavigationStack(path: $state.mainPath) {
            Button("The Book") { isBookOpen = true }
                .buttonStyle(.secondary)
                .padding(LayoutConstants.screenPadding)
                .navigationDestination(for: AppRoute.self) { MainRouterView.destination(for: $0) }
                .fullScreenCover(isPresented: $isBookOpen) {
                    LoreLibraryView().environment(appState).environment(cache)
                }
        }
    }

    private func walk() async {
        for _ in 0..<60 where !model.isLoaded { try? await Task.sleep(for: .seconds(1)) }
        guard model.isLoaded else { return say("broken") }
        await stop("shelves")
        model.take(LoreVolume.volumes[0])
        try? await Task.sleep(for: .milliseconds(700))
        say("cover")
        await photographed()
        await stop("contents")
        model.turn(to: "the-right-hand")
        await stop("the right hand")
        model.showContents()
        await stop("contents again")
        // The menu of the whole Book: another volume, the marks, and back to the page.
        model.pick(LoreVolume.volumes[2])
        await stop("the city from the small shelf")
        if !model.isMarked(.entry("the-right-hand")) { model.toggleMark(.entry("the-right-hand")) }
        model.show(.marks)
        await stop("bookmarks")
        model.goBack()
        try? await Task.sleep(for: .seconds(2))
        model.showContents()
        try? await Task.sleep(for: .seconds(2))
        // A place with a game: the rules under the story.
        for (page, steps) in [("cracked-shore", [0, 2]), ("standing-stones", [2, 4]), ("arena", [1, 3])] {
            model.turn(to: page)
            await stop(page)
            for step in steps {
                model.howToStep = step
                await stop("\(page) \(step)")
            }
        }
        // The list of the deeds: from its row in the contents, down to a place's rules and back.
        model.showContents()
        try? await Task.sleep(for: .seconds(2))
        model.pick(LoreVolume.volumes[LoreVolume.placesId])
        await stop("the places")
        model.turnToDeeds()
        await stop("the deeds")
        model.turnToRules(of: "pine-trail", deed: "pines")
        await stop("the rules from the deeds")
        model.goBack()
        await stop("the deeds again")
        // The arrow on a page: straight to the shelves.
        model.goBack()
        await stop("shelves again")
        model.take(LoreVolume.crafts[3])
        await stop("a craft")
        model.goBack()
        try? await Task.sleep(for: .seconds(2))
        model.takeScrolls()
        await stop("scrolls")
        say("end")
    }

    private static var ackPath: String? { ProcessInfo.processInfo.environment["TOUR_ACK"] }
    /// How many pictures the walk has asked for.
    private static var pictures = 0

    private func stop(_ name: String) async {
        try? await Task.sleep(for: .seconds(3))
        say(name)
        await photographed()
    }

    /// Waits until this stop's picture is taken: here one can take a minute, and the walk
    /// was three stops further by then. Without a photographer, a moment to look.
    private func photographed() async {
        guard let path = Self.ackPath else {
            try? await Task.sleep(for: .seconds(5))
            return
        }
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(500))
            let taken = (try? String(contentsOfFile: path, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= Self.pictures { return }
        }
    }

    private func say(_ name: String) {
        Self.pictures += 1
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
