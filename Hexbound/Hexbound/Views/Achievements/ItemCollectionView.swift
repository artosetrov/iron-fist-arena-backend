import SwiftUI

// MARK: - The collection
//
// 2026-12-26, Art: the grid of things on its own screen repeated volume VIII of the Library
// in another style. The Collection is that volume now: found things by where they come
// from, a count of the rest, and each thing's page with its tale.

struct ItemCollectionView: View {
    var body: some View {
        LoreLibraryView(opensThings: true)
    }
}
