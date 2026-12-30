#if DEBUG
import SwiftUI

// MARK: - The tavern without a server

/// Opens the tavern straight from the launch and walks it, for the pictures of
/// `.github/workflows/tavern-pictures.yml`:
///
///     TAVERN_PREVIEW=1       the walk; `[tour] <name>` marks a picture
///     TAVERN_PREVIEW=hand    only the tavern, to tap it by hand
///
/// No server answers: the counter is filled with the prices of level 20.
struct TavernPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["TAVERN_PREVIEW"] }

    /// What the walk asks of the tavern in a finger's stead.
    enum Ask {
        case look(CGFloat), tap(String), bar(TavernBarState), closeAll
    }

    /// Set by `TavernDetailView`.
    static var ask: ((Ask) -> Void)?

    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var isReady = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if isReady {
                NavigationStack { TavernDetailView() }
            }
        }
        .task {
            MockData.injectIntoAppState(appState)
            language = .ru
            isReady = true
            if Self.mode == "1" { await walk() }
        }
    }

    private static func counter(_ held: TavernDrink?) -> TavernBarState {
        let mugs = held?.mugs ?? 0
        let prices = [528, 792, 1320, 2640, 2112]
        let offers = TavernDrink.allCases.enumerated().map { index, drink -> TavernBarState.Offer in
            var why: String?
            if drink == held || (drink.mugs > 0 && drink.mugs <= mugs) {
                why = "drunk"
            } else if held != nil, drink.mugs == 0 || mugs == 0 {
                why = "no_mixing"
            } else if drink.mugs > mugs + 1 {
                why = "too_early"
            }
            return TavernBarState.Offer(id: drink.rawValue, price: prices[index], refusal: why)
        }
        return TavernBarState(held: held?.rawValue, killers: ["Lich King Verath"], drinks: offers)
    }

    @MainActor private func walk() async {
        try? await Task.sleep(for: .seconds(8))
        Self.ask?(.bar(Self.counter(nil)))
        for (name, x) in [("stairs", 330), ("the bar", 1830), ("the balcony", 2500), ("the table", 3100), ("the fire", 4672)] as [(String, CGFloat)] {
            Self.ask?(.look(x))
            await stop(name)
        }
        Self.ask?(.look(2300))
        for id in ["skeleton", "orc", "wolf", "smoker"] {
            Self.ask?(.tap(id))
            // The bubble stands four seconds.
            await stop("a word from the " + id, after: 0.8)
            try? await Task.sleep(for: .seconds(4))
        }
        Self.ask?(.look(1500))
        Self.ask?(.tap("groth"))
        await stop("a talk with Grotmund")
        Self.ask?(.tap("bar"))
        await stop("his counter")
        for drink in [TavernDrink.beer3, .water, .blood] {
            Self.ask?(.bar(Self.counter(drink)))
            await stop("the counter after " + drink.rawValue)
            Self.ask?(.closeAll)
            await stop("the hall after " + drink.rawValue)
            Self.ask?(.tap("bar"))
        }
        Self.ask?(.closeAll)
        Self.ask?(.tap("door"))
        await stop("up to the room")
        Self.ask?(.closeAll)
        language = .en
        Self.ask?(.bar(Self.counter(.beer1)))
        Self.ask?(.tap("bar"))
        await stop("the counter in English")
        say("end")
    }

    @MainActor private func stop(_ name: String, after seconds: Double = 3) async {
        try? await Task.sleep(for: .seconds(seconds))
        say(name)
        await photographed()
    }

    /// The photographer's note of the last picture it took (`scripts/living_tour.py`).
    private static var ackPath: String? { ProcessInfo.processInfo.environment["TOUR_ACK"] }
    /// How many pictures the walk has asked for.
    private static var pictures = 0

    /// Waits until this stop's picture is taken; without a photographer, a moment to look.
    @MainActor private func photographed() async {
        guard let path = Self.ackPath else {
            try? await Task.sleep(for: .seconds(6))
            return
        }
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(500))
            let note = try? String(contentsOfFile: path, encoding: .utf8)
            let taken = Int(note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 0
            if taken >= Self.pictures { return }
        }
    }

    private func say(_ name: String) {
        Self.pictures += 1
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
