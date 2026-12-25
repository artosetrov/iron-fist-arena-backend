import Foundation

actor SupabaseAuthClient {
    static let shared = SupabaseAuthClient()

    private let authURL: String
    private let anonKey: String
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private init() {
        self.authURL = AppConstants.supabaseAuthURL
        self.anonKey = AppConstants.supabaseAnonKey

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: config)
        self.decoder = JSONDecoder()
        self.decoder.keyDecodingStrategy = .convertFromSnakeCase
        self.encoder = JSONEncoder()
        self.encoder.keyEncodingStrategy = .convertToSnakeCase
    }

    // MARK: - Token Refresh

    func refreshToken(_ refreshToken: String) async throws -> (accessToken: String, refreshToken: String, expiresIn: Int, email: String?) {
        guard let url = URL(string: "\(authURL)/token?grant_type=refresh_token") else {
            throw APIError.clientError(statusCode: 0, message: "Invalid auth URL", body: nil)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // The project key goes on `apikey` only: a publishable key isn't a JWT,
        // so it doesn't belong in `Authorization`.
        request.setValue(anonKey, forHTTPHeaderField: "apikey")

        request.httpBody = try encoder.encode(SupabaseRefreshTokenRequest(refreshToken: refreshToken))

        let (data, response) = try await session.data(for: request)
        try Self.checkSessionResponse(response)

        let payload = try decodeResponse(SupabaseSessionResponse.self, from: data)
        guard let accessToken = payload.accessToken,
              let newRefreshToken = payload.refreshToken else {
            throw APIError.noData
        }

        let expiresIn = payload.expiresIn ?? 3600
        return (accessToken, newRefreshToken, expiresIn, payload.user?.email)
    }

    // MARK: - Token Validation

    func getUser(accessToken: String) async throws -> SupabaseUserResponse {
        guard let url = URL(string: "\(authURL)/user") else {
            throw APIError.clientError(statusCode: 0, message: "Invalid auth URL", body: nil)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")

        let (data, response) = try await session.data(for: request)
        try Self.checkSessionResponse(response)

        return try decodeResponse(SupabaseUserResponse.self, from: data)
    }

    // MARK: - Resend Confirmation Email

    func resendConfirmation(email: String) async throws {
        guard let url = URL(string: "\(authURL)/resend") else {
            throw APIError.clientError(statusCode: 0, message: "Invalid auth URL", body: nil)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // The project key goes on `apikey` only: a publishable key isn't a JWT,
        // so it doesn't belong in `Authorization`.
        request.setValue(anonKey, forHTTPHeaderField: "apikey")

        request.httpBody = try encoder.encode(SupabaseResendConfirmationRequest(type: "signup", email: email))

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIError.clientError(statusCode: 400, message: "Failed to resend confirmation", body: nil)
        }
    }

    /// Only 400/401/403 mean Supabase rejected the session. 429 and 5xx are
    /// temporary and must not be reported as `.unauthorized`, which callers
    /// treat as "log out and wipe the keychain".
    private static func checkSessionResponse(_ response: URLResponse) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.unknown("Invalid auth response")
        }
        switch httpResponse.statusCode {
        case 200..<300:
            return
        // The gateway refused this build's project key and never looked at the
        // session. Our mistake, not the player's: keep their tokens.
        case 401 where httpResponse.value(forHTTPHeaderField: "sb-error-code")?.contains("API_KEY") == true:
            throw APIError.serverError(statusCode: 401, message: "Auth service refused the app's key")
        case 400, 401, 403:
            throw APIError.unauthorized
        default:
            throw APIError.serverError(
                statusCode: httpResponse.statusCode,
                message: "Auth service unavailable"
            )
        }
    }

    private func decodeResponse<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw APIError.decodingError(error)
        }
    }
}

private struct SupabaseRefreshTokenRequest: Encodable {
    let refreshToken: String
}

private struct SupabaseResendConfirmationRequest: Encodable {
    let type: String
    let email: String
}

struct SupabaseUserResponse: Decodable {
    let id: String
    let email: String?
}

private struct SupabaseSessionResponse: Decodable {
    let accessToken: String?
    let refreshToken: String?
    let expiresIn: Int?
    let user: SupabaseUserResponse?
}
