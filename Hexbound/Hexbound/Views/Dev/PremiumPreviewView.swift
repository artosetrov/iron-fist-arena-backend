#if DEBUG
import SwiftUI

// MARK: - The Premium screen without a server or a store

/// The Premium screen straight from the launch, for the pictures of
/// `.github/workflows/premium-pictures.yml`:
///
///     PREMIUM_PREVIEW=1
///
/// The prices are made up. `[tour] <name>` marks a picture.
struct PremiumPreviewView: View {
    static var isOn: Bool { ProcessInfo.processInfo.environment["PREMIUM_PREVIEW"] == "1" }

    /// The second is about the longest price a storefront writes.
    private static let walk = [("dollars", "$4.99"), ("a long price", "Rp 1.129.000,00")]

    @Environment(AppState.self) private var appState
    @State private var price = Self.walk[0].1

    var body: some View {
        NavigationStack {
            PremiumPurchaseView(previewPrice: price)
        }
        .task { await tour() }
    }

    private func tour() async {
        MockData.injectIntoAppState(appState)
        for (index, stop) in Self.walk.enumerated() {
            price = stop.1
            try? await Task.sleep(for: .seconds(8))
            say(stop.0)
            await photographed(index + 1)
        }
        say("end")
    }

    /// Waits for the photographer (`living_tour.py`); without one, a moment to look.
    private func photographed(_ number: Int) async {
        guard let path = ProcessInfo.processInfo.environment["TOUR_ACK"] else {
            try? await Task.sleep(for: .seconds(6))
            return
        }
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(500))
            let taken = (try? String(contentsOfFile: path, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= number { return }
        }
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
