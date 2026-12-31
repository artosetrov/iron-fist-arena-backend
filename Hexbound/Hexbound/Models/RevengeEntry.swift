import Foundation

struct RevengeEntry: Codable, Identifiable {
    let id: String
    let attackerId: String
    let attackerName: String
    let attackerClass: CharacterClass
    let attackerLevel: Int
    let attackerRating: Int
    let ratingLost: Int
    let createdAt: String

    var timeAgo: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: createdAt) else {
            // Try without fractional seconds
            formatter.formatOptions = [.withInternetDateTime]
            guard let date2 = formatter.date(from: createdAt) else { return "" }
            return Self.relativeTime(from: date2)
        }
        return Self.relativeTime(from: date)
    }

    private static func relativeTime(from date: Date) -> String {
        let seconds = Int(-date.timeIntervalSinceNow)
        if seconds < 60 { return tr("just now", "только что") }
        if seconds < 3600 { return tr("\(seconds / 60)m ago", "\(seconds / 60) мин назад") }
        if seconds < 86400 { return tr("\(seconds / 3600)h ago", "\(seconds / 3600) ч назад") }
        return tr("\(seconds / 86400)d ago", "\(seconds / 86400) дн назад")
    }
}
