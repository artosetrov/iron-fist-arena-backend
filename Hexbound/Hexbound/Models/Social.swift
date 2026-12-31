import Foundation

// MARK: - Friendship Status

enum FriendshipButtonState: String {
    case none           // Can send request
    case requestSent    // Waiting for them
    case requestReceived // They sent to me
    case friends        // Already friends
    case blocked        // I blocked them
    case blockedBy      // They blocked me
    case maxReached     // My friend list full
}

// MARK: - Friend Entry

struct FriendEntry: Codable, Identifiable {
    let id: String
    let friendshipId: String
    let characterName: String
    let characterClass: String
    let origin: String
    let level: Int
    let pvpRating: Int
    let avatar: String
    /// ISO-8601 string, as the backend sends it (Prisma DateTime). Kept as a
    /// String on purpose: APIClient has no date strategy, so a `Date` here
    /// failed the whole friends list as soon as one ally had been active —
    /// the "Failed to load allies" panel (2026-11-04).
    let lastActiveAt: String?

    // CodingKeys needed only for "class" → characterClass mapping.
    // All other keys are camelCase from backend — match Swift property names directly.
    // APIClient's .convertFromSnakeCase is overridden when CodingKeys exist,
    // so raw values must match the actual JSON keys (camelCase).
    enum CodingKeys: String, CodingKey {
        case id, friendshipId, characterName
        case characterClass = "class"
        case origin, level, pvpRating, avatar, lastActiveAt
    }

    var lastActiveDate: Date? { SocialDate.parse(lastActiveAt) }

    var onlineStatus: OnlineStatus {
        guard let lastActive = lastActiveDate else { return .offline }
        let elapsed = Date().timeIntervalSince(lastActive)
        if elapsed < 5 * 60 { return .online }
        if elapsed < 30 * 60 { return .away }
        return .offline
    }

    var lastSeenText: String? {
        guard let lastActive = lastActiveDate else { return nil }
        let elapsed = Date().timeIntervalSince(lastActive)
        if elapsed < 60 { return tr("Just now", "Только что") }
        if elapsed < 3600 { return tr("\(Int(elapsed / 60))m ago", "\(Int(elapsed / 60)) мин назад") }
        if elapsed < 86400 { return tr("\(Int(elapsed / 3600))h ago", "\(Int(elapsed / 3600)) ч назад") }
        let days = Int(elapsed / 86400)
        if days >= 7 { return tr("7d+ ago", "больше недели назад") }
        return tr("\(days)d ago", "\(days) дн назад")
    }

    var classEnum: CharacterClass {
        CharacterClass(rawValue: characterClass) ?? .warrior
    }

    var rankName: String {
        PvPLadder.current.rank(for: pvpRating).label
    }
}

enum OnlineStatus {
    case online, away, offline
}

/// Backend timestamps arrive as ISO-8601 strings, with or without
/// fractional seconds (`2026-11-04T16:20:11.512Z`).
enum SocialDate {
    private static let withFraction: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let plain = ISO8601DateFormatter()

    static func parse(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        return withFraction.date(from: raw) ?? plain.date(from: raw)
    }
}

// MARK: - Friend Request

struct FriendRequest: Codable, Identifiable {
    let friendshipId: String
    let id: String
    let characterName: String
    let characterClass: String
    let origin: String
    let level: Int
    let pvpRating: Int
    let avatar: String
    /// ISO-8601 string — see `FriendEntry.lastActiveAt`.
    let requestedAt: String

    var classEnum: CharacterClass {
        CharacterClass(rawValue: characterClass) ?? .warrior
    }

    var rankName: String {
        PvPLadder.current.rank(for: pvpRating).label
    }

    // CodingKeys needed only for "class" → characterClass mapping.
    // Backend sends camelCase — raw values must match JSON keys.
    enum CodingKeys: String, CodingKey {
        case friendshipId, id, characterName
        case characterClass = "class"
        case origin, level, pvpRating, avatar, requestedAt
    }
}

// MARK: - Social Status (badge counts)

struct SocialStatus: Codable {
    let pendingRequests: Int
    let unreadMessages: Int
    let pendingRevenges: Int
    let pendingChallenges: Int
    let totalBadge: Int
    // No CodingKeys — APIClient's .convertFromSnakeCase handles camelCase passthrough.
    // Backend sends camelCase (pendingRequests, etc.) which passes through unchanged.
}

// MARK: - Friendship Status Response

struct FriendshipStatusResponse: Codable {
    let status: String
}

// MARK: - Friends List Response

struct FriendsListResponse: Codable {
    let friends: [FriendEntry]
    let incomingRequests: [FriendRequest]
    let outgoingRequests: [FriendRequest]
    let count: Int
    let maxFriends: Int
    // No CodingKeys — all keys match camelCase from backend.
    // APIClient's .convertFromSnakeCase passes camelCase through unchanged.
}
