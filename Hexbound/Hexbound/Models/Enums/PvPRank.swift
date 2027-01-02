import SwiftUI

/// A tier the server placed a rating in.
///
/// This used to be a `String`-backed enum with its own `fromRating` table —
/// six tiers, no divisions, Silver at 1200 — which disagreed with the server's
/// eight-tier ladder on almost every rating in the game. It is now a value
/// produced by `PvPLadder`, and carries no thresholds: construct it with
/// `PvPLadder.current.rank(for: rating)`, never by hand.
///
/// What lives here is presentation only — the symbol and color for a tier key,
/// in one place, so `TierBadge`, the arena pills and the rank-up ceremony
/// cannot drift into three different-looking answers for "gold".
struct PvPRank: Equatable, Hashable {

    /// Canonical lowercase tier key, e.g. `"silver"`. Unknown keys are
    /// rendered with neutral styling rather than dropped, so a tier added on
    /// the server does not require a client release to be legible.
    let key: String

    /// Player-facing tier name authored on the server, e.g. `"Silver"`.
    let displayName: String

    /// Roman-numeral division, or `nil` for tiers that have none.
    let division: String?

    /// Global ladder position, ascending. Bronze III is 0. Used for ordering
    /// and for deciding whether a rating moved up or down.
    let index: Int

    /// `"Silver II"`, `"Master"`, `"Challenger"`.
    var label: String {
        // The ladder comes from the server with English names.
        guard let division, !division.isEmpty else { return displayName.tr }
        return "\(displayName.tr) \(division)"
    }

    var icon: String { Self.icon(forTierKey: key) }

    var color: Color { DarkFantasyTheme.rankColor(forTierKey: key) }

    /// Placeholder for the impossible case of an empty ladder. Renders as a
    /// neutral badge instead of crashing or showing a wrong tier.
    static let unknown = PvPRank(key: "", displayName: tr("Unranked", "Без ранга"), division: nil, index: 0)
}

// MARK: - Styling

extension PvPRank {

    /// The tier's painted crest, each in its own metal, for `GameGlyph`. The one
    /// source for the whole app: `TierBadge` and the inline rank pills read this.
    static func icon(forTierKey key: String) -> String {
        switch key {
        case "bronze", "silver", "gold", "platinum", "diamond", "master", "grandmaster", "challenger":
            "arena-crest-\(key)"
        default:
            "icon-shield"
        }
    }

    /// Recover a tier key from a label like `"Silver II"`.
    ///
    /// Only for the few places that receive a rendered label rather than a
    /// rating — the rank-up ceremony takes its old/new rank as strings. Prefer
    /// passing a `PvPRank` wherever that is possible.
    static func tierKey(fromLabel label: String) -> String {
        label
            .split(separator: " ")
            .first
            .map { $0.lowercased() }
            ?? ""
    }
}
