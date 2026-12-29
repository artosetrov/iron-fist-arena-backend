import SwiftUI

/// Which side of the wooden piece is seen (Art, 2026-12-29: "from the front, from behind
/// and from the side, everywhere they are"): going away up the map its back, coming down
/// or standing its face, going across its side. The side and the face look to the right
/// as painted. The living dungeons turn theirs the same way in `core.js` (`turnHero`).
struct FigurineTurn: Equatable {
    enum Side: String {
        case front = "", back = "-back", side = "-side"
    }

    var side: Side = .front
    var isLeftward = false

    static let standing = FigurineTurn()

    init() {}

    /// Along a way on the screen, y down.
    init(along way: CGVector) {
        isLeftward = way.dx < 0
        if abs(way.dy) < abs(way.dx) * 0.7 {
            side = .side
        } else {
            side = way.dy < 0 ? .back : .front
        }
    }

    /// The hooded piece without a hero has only its face.
    func asset(of figurine: String) -> String {
        figurine == Character.plainFigurine ? figurine : figurine + side.rawValue
    }
}

/// The hero's piece on a map. When the road bends it is turned on its base, as a
/// hand turns it: it narrows, and widens again seen from the other side.
struct FigurinePiece: View {
    let figurine: String
    let turn: FigurineTurn

    @State private var shown: FigurineTurn?
    @State private var width: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let half = 0.08

    var body: some View {
        let seen = shown ?? turn
        Image(seen.asset(of: figurine))
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .scaleEffect(x: (seen.isLeftward ? -1 : 1) * width)
            .onAppear { shown = turn }
            .onChange(of: turn) { _, next in
                guard !reduceMotion else {
                    shown = next
                    return
                }
                withAnimation(.easeIn(duration: Self.half)) { width = 0.12 } completion: {
                    shown = next
                    withAnimation(.easeOut(duration: Self.half)) { width = 1 }
                }
            }
    }
}
