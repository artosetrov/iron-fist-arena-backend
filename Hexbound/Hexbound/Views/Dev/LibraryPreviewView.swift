#if DEBUG
import SwiftUI

// MARK: - The Library without a server

/// Opens the Library straight from the launch for a hero of level 25 and walks it, for the
/// pictures of `.github/workflows/library-pictures.yml`:
///
///     LIBRARY_PREVIEW=1        the walk; `[tour] <name>` marks a picture
///     LIBRARY_PREVIEW=hand     the shelves only, to try it by hand
///
/// The text is the live one, from the site: the walk needs the internet.
struct LibraryPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["LIBRARY_PREVIEW"] }

    @Environment(AppState.self) private var appState
    @State private var model = LoreLibraryModel()
    @State private var isReady = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if isReady { LoreLibraryView(model: model) }
        }
        .task {
            MockData.injectIntoAppState(appState)
            isReady = true
            if Self.mode != "hand" { await walk() }
        }
    }

    private func walk() async {
        for _ in 0..<60 where !model.isLoaded { try? await Task.sleep(for: .seconds(1)) }
        guard model.isLoaded else { return say("broken") }
        await stop("shelves")
        model.take(LoreVolume.volumes[0])
        try? await Task.sleep(for: .milliseconds(700))
        say("cover")
        await stop("contents")
        model.turn(to: "the-right-hand")
        await stop("the right hand")
        _ = await model.switchLanguage()
        await stop("the right hand in the other language")
        model.goBack()
        await stop("contents again")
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

    private func stop(_ name: String) async {
        try? await Task.sleep(for: .seconds(3))
        say(name)
        try? await Task.sleep(for: .seconds(2))
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
