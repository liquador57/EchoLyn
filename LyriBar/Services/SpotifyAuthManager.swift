import AuthenticationServices
import CryptoKit
import Foundation
import Security
import UIKit

enum SpotifyAuthError: LocalizedError {
    case missingClientID
    case invalidAuthURL
    case missingAuthorizationCode
    case cancelled
    case tokenExchangeFailed(String)
    case refreshTokenRevoked
    case notAuthenticated

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            return "Enter your Spotify Client ID in Setup first."
        case .invalidAuthURL:
            return "Could not construct Spotify authorization URL."
        case .missingAuthorizationCode:
            return "Spotify did not return an authorization code."
        case .cancelled:
            return "Spotify sign-in was cancelled."
        case .tokenExchangeFailed(let message):
            return "Spotify authentication failed: \(message)"
        case .refreshTokenRevoked:
            return "Spotify session expired. Please sign in again."
        case .notAuthenticated:
            return "Not signed in to Spotify."
        }
    }
}

@MainActor
final class SpotifyAuthManager: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    static let redirectURI = "lyribar://callback"
    static let callbackScheme = "lyribar"
    static let scopes = "user-read-currently-playing user-read-playback-state"

    private static let clientIDDefaultsKey = "lyribar.spotify.clientID"
    private static let keychainService = "com.lyribar.app.spotify"
    private static let keychainAccount = "oauth.tokens.v1"

    @Published var clientID: String {
        didSet {
            UserDefaults.standard.set(clientID.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.clientIDDefaultsKey)
        }
    }

    @Published private(set) var isAuthenticated: Bool = false
    @Published private(set) var isAuthenticating: Bool = false
    @Published var authError: String?

    private var tokens: StoredTokens?
    private var authSession: ASWebAuthenticationSession?
    private var refreshTask: Task<String, Error>?

    private struct StoredTokens: Codable {
        let accessToken: String
        let refreshToken: String?
        let expiresAt: Date
    }

    private struct TokenResponse: Decodable {
        let access_token: String
        let token_type: String?
        let expires_in: Int
        let refresh_token: String?
        let scope: String?
    }

    private struct TokenErrorResponse: Decodable {
        let error: String?
        let error_description: String?
    }

    override init() {
        self.clientID = UserDefaults.standard.string(forKey: Self.clientIDDefaultsKey) ?? ""
        super.init()
        if let saved = loadTokensFromKeychain() {
            self.tokens = saved
            self.isAuthenticated = true
        }
    }

    var trimmedClientID: String {
        clientID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Sign In (OAuth 2.0 PKCE)

    func signIn() async {
        let cid = trimmedClientID
        guard !cid.isEmpty else {
            authError = SpotifyAuthError.missingClientID.localizedDescription
            return
        }

        authError = nil
        isAuthenticating = true
        defer { isAuthenticating = false }

        do {
            let verifier = Self.generateCodeVerifier()
            let challenge = Self.codeChallenge(for: verifier)
            let state = UUID().uuidString

            var components = URLComponents(string: "https://accounts.spotify.com/authorize")
            components?.queryItems = [
                URLQueryItem(name: "client_id", value: cid),
                URLQueryItem(name: "response_type", value: "code"),
                URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
                URLQueryItem(name: "code_challenge_method", value: "S256"),
                URLQueryItem(name: "code_challenge", value: challenge),
                URLQueryItem(name: "scope", value: Self.scopes),
                URLQueryItem(name: "state", value: state)
            ]

            guard let authURL = components?.url else {
                throw SpotifyAuthError.invalidAuthURL
            }

            let callbackURL = try await startWebAuthSession(url: authURL)
            let queryItems = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []

            if let errorParam = queryItems.first(where: { $0.name == "error" })?.value {
                throw SpotifyAuthError.tokenExchangeFailed(errorParam)
            }

            guard let returnedState = queryItems.first(where: { $0.name == "state" })?.value,
                  returnedState == state,
                  let code = queryItems.first(where: { $0.name == "code" })?.value else {
                throw SpotifyAuthError.missingAuthorizationCode
            }

            let newTokens = try await exchangeCodeForTokens(code: code, verifier: verifier, clientID: cid)
            saveTokensToKeychain(newTokens)
            self.tokens = newTokens
            self.isAuthenticated = true
        } catch let error as SpotifyAuthError {
            if case .cancelled = error {
                // User dismissed sheet intentionally
            } else {
                authError = error.localizedDescription
            }
        } catch {
            authError = error.localizedDescription
        }
    }

    func signOut() {
        refreshTask?.cancel()
        refreshTask = nil
        tokens = nil
        isAuthenticated = false
        authError = nil
        deleteTokensFromKeychain()
    }

    // MARK: - Token Access & Auto-Refresh

    func validAccessToken(forceRefresh: Bool = false) async throws -> String {
        guard let current = tokens else {
            isAuthenticated = false
            throw SpotifyAuthError.notAuthenticated
        }

        if !forceRefresh, current.expiresAt.timeIntervalSinceNow > 60 {
            return current.accessToken
        }

        if let existingTask = refreshTask {
            return try await existingTask.value
        }

        guard let refreshToken = current.refreshToken, !refreshToken.isEmpty else {
            signOut()
            throw SpotifyAuthError.notAuthenticated
        }

        let cid = trimmedClientID
        guard !cid.isEmpty else {
            throw SpotifyAuthError.missingClientID
        }

        let task = Task<String, Error> {
            let refreshed = try await self.refreshAccessToken(refreshToken: refreshToken, clientID: cid)
            await MainActor.run {
                self.saveTokensToKeychain(refreshed)
                self.tokens = refreshed
                self.isAuthenticated = true
            }
            return refreshed.accessToken
        }

        refreshTask = task
        defer { refreshTask = nil }

        do {
            return try await task.value
        } catch SpotifyAuthError.refreshTokenRevoked {
            signOut()
            throw SpotifyAuthError.refreshTokenRevoked
        } catch {
            // Preserve tokens on transient network errors (e.g., driving through a tunnel)
            throw error
        }
    }

    // MARK: - ASWebAuthenticationSession

    private func startWebAuthSession(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: Self.callbackScheme
            ) { [weak self] callbackURL, error in
                Task { @MainActor in
                    self?.authSession = nil
                }
                if let error = error as? ASWebAuthenticationSessionError,
                   error.code == .canceledLogin {
                    continuation.resume(throwing: SpotifyAuthError.cancelled)
                    return
                }
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let callbackURL = callbackURL else {
                    continuation.resume(throwing: SpotifyAuthError.missingAuthorizationCode)
                    return
                }
                continuation.resume(returning: callbackURL)
            }

            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.authSession = session

            if !session.start() {
                self.authSession = nil
                continuation.resume(throwing: SpotifyAuthError.tokenExchangeFailed("Unable to launch authentication session."))
            }
        }
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            if let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) {
                return keyWindow
            }
            if let firstWindow = scenes.flatMap(\.windows).first {
                return firstWindow
            }
            return ASPresentationAnchor()
        }
    }

    // MARK: - Token Requests

    private func exchangeCodeForTokens(code: String, verifier: String, clientID: String) async throws -> StoredTokens {
        let bodyParams = [
            "client_id": clientID,
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "code_verifier": verifier
        ]
        return try await performTokenRequest(params: bodyParams, fallbackRefreshToken: nil)
    }

    private func refreshAccessToken(refreshToken: String, clientID: String) async throws -> StoredTokens {
        let bodyParams = [
            "client_id": clientID,
            "grant_type": "refresh_token",
            "refresh_token": refreshToken
        ]
        return try await performTokenRequest(params: bodyParams, fallbackRefreshToken: refreshToken)
    }

    private func performTokenRequest(params: [String: String], fallbackRefreshToken: String?) async throws -> StoredTokens {
        guard let url = URL(string: "https://accounts.spotify.com/api/token") else {
            throw SpotifyAuthError.invalidAuthURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formURLEncoded(params)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyAuthError.tokenExchangeFailed("Invalid server response.")
        }

        guard (200...299).contains(http.statusCode) else {
            if let errObj = try? JSONDecoder().decode(TokenErrorResponse.self, from: data) {
                if errObj.error == "invalid_grant" && fallbackRefreshToken != nil {
                    throw SpotifyAuthError.refreshTokenRevoked
                }
                let detail = errObj.error_description ?? errObj.error ?? "HTTP \(http.statusCode)"
                throw SpotifyAuthError.tokenExchangeFailed(detail)
            }
            throw SpotifyAuthError.tokenExchangeFailed("HTTP \(http.statusCode)")
        }

        let decoded = try JSONDecoder().decode(TokenResponse.self, from: data)
        return StoredTokens(
            accessToken: decoded.access_token,
            refreshToken: decoded.refresh_token ?? fallbackRefreshToken,
            expiresAt: Date().addingTimeInterval(TimeInterval(decoded.expires_in))
        )
    }

    // MARK: - PKCE Helpers

    private static func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64URLEncode(Data(bytes))
    }

    private static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URLEncode(Data(digest))
    }

    private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func formURLEncoded(_ params: [String: String]) -> Data? {
        // Strict RFC 3986 unreserved character set for application/x-www-form-urlencoded
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encoded = params.map { key, value in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(k)=\(v)"
        }.joined(separator: "&")
        return encoded.data(using: .utf8)
    }

    // MARK: - Keychain Storage

    private func saveTokensToKeychain(_ tokens: StoredTokens) {
        guard let data = try? JSONEncoder().encode(tokens) else { return }
        deleteTokensFromKeychain()

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.keychainService,
            kSecAttrAccount as String: Self.keychainAccount,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    private func loadTokensFromKeychain() -> StoredTokens? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.keychainService,
            kSecAttrAccount as String: Self.keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(StoredTokens.self, from: data)
    }

    private func deleteTokensFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.keychainService,
            kSecAttrAccount as String: Self.keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
    }
}
