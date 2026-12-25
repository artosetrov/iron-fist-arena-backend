#if DEBUG
import SwiftUI

// MARK: - The Descent's living rooms without a server

/// Shows the snapshots of a file one after another, for the pictures of
/// `.github/workflows/descent-pictures.yml`:
///
///     DESCENT_PREVIEW=/path/to/descent_preview.json
///
/// The file is written by the real rules (`backend/tests/lib/descent-preview.test.ts`).
/// Nothing is sent. `[tour] <name>` marks a picture.
struct DescentPreviewView: View {
    static var path: String? { ProcessInfo.processInfo.environment["DESCENT_PREVIEW"].flatMap { $0.isEmpty ? nil : $0 } }

    private struct Stop: Decodable {
        let name: String
        let aim: String?
        let view: DescentSnapshot
    }

    @Environment(AppState.self) private var appState
    @State private var vm: DescentViewModel?

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let vm, let snapshot = vm.snapshot {
                DescentRunView(vm: vm, snapshot: snapshot, isActive: true, onLeave: {})
            }
        }
        .task { await walk() }
    }

    private func walk() async {
        MockData.injectIntoAppState(appState)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let stops: [Stop]
        do {
            stops = try decoder.decode([Stop].self, from: Data(contentsOf: URL(fileURLWithPath: Self.path ?? "")))
        } catch {
            print("[descent] \(error)")
            return say("broken")
        }
        let model = DescentViewModel(appState: appState, cache: nil)
        model.isPreview = true
        vm = model
        for stop in stops {
            model.snapshot = stop.view
            try? await Task.sleep(for: .seconds(stop.name.hasSuffix("fall") ? 1.6 : 3.2))
            say(stop.name)
            try? await Task.sleep(for: .seconds(4))
        }
        say("end")
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
