import SwiftUI

/// Where things live on screen, for effects that fly between them — coins from
/// a sold item's cell into the wallet, coins from the wallet to a bought item.
///
/// A view reports its frame in global coordinates with `.flightAnchor(_:)`.
/// Nothing here is observed, so reporting never redraws anything; the notification
/// system reads a frame at the moment something happens.
@MainActor
final class FlightAnchors {
    static let shared = FlightAnchors()

    private struct Entry {
        let token: UUID
        var rect: CGRect
    }

    private var entries: [String: [Entry]] = [:]

    /// A cell of the bag.
    nonisolated static func inventoryCell(_ itemId: String) -> String { "inventory-\(itemId)" }
    /// A tile of the shop.
    nonisolated static func shopTile(_ itemId: String) -> String { "shop-\(itemId)" }
    /// The "+10 slots" button under the bag.
    nonisolated static var inventoryExpand: String { "inventory-expand" }
    /// The hero's medallion, where it catches what he carries off (`CurrencyFlightCenter.carry`).
    nonisolated static var hero: String { "hero-medallion" }

    /// The frame of the newest view that reported this id: the wallet of a pushed
    /// screen wins over the one on the screen under it.
    func frame(_ id: String) -> CGRect? {
        entries[id]?.last?.rect
    }

    func report(_ id: String, token: UUID, rect: CGRect) {
        var list = entries[id] ?? []
        if let index = list.firstIndex(where: { $0.token == token }) {
            list[index].rect = rect
        } else {
            list.append(Entry(token: token, rect: rect))
        }
        entries[id] = list
    }

    func forget(_ id: String, token: UUID) {
        guard var list = entries[id] else { return }
        list.removeAll { $0.token == token }
        entries[id] = list.isEmpty ? nil : list
    }
}

private struct FlightAnchorModifier: ViewModifier {
    let id: String
    @State private var token = UUID()

    func body(content: Content) -> some View {
        content.background {
            GeometryReader { geo in
                let rect = geo.frame(in: .global)
                Color.clear
                    .onAppear { FlightAnchors.shared.report(id, token: token, rect: rect) }
                    .onChange(of: rect) { _, newRect in
                        FlightAnchors.shared.report(id, token: token, rect: newRect)
                    }
                    .onChange(of: id) { oldId, newId in
                        FlightAnchors.shared.forget(oldId, token: token)
                        FlightAnchors.shared.report(newId, token: token, rect: rect)
                    }
                    .onDisappear { FlightAnchors.shared.forget(id, token: token) }
            }
        }
    }
}

extension View {
    /// Reports this view's place on screen under `id`, for effects that fly to or
    /// from it. See `FlightAnchors`.
    func flightAnchor(_ id: String) -> some View {
        modifier(FlightAnchorModifier(id: id))
    }
}
