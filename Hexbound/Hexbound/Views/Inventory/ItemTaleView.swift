import SwiftUI

// MARK: - The tale of an item
//
// Opened from the item card and from the collection. 2026-12-26, Art: the tale stood on a
// plain sheet of its own, not in the style of the Library. It is a page of volume VIII
// (`LoreThingPage`), so the card opens the Library at that page: the same parchment, the
// candle, ribbons to the Book and to the other things that know about this one.

struct ItemTaleView: View {
    let catalogId: String

    init(catalogId: String) {
        self.catalogId = catalogId
    }

    var body: some View {
        LoreLibraryView(openingThing: catalogId)
    }
}
