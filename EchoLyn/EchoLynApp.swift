import SwiftUI

@main
struct EchoLynApp: App {
    @StateObject private var authManager: SpotifyAuthManager
    @StateObject private var coordinator: LyricsCoordinator

    init() {
        let auth = SpotifyAuthManager()
        _authManager = StateObject(wrappedValue: auth)
        _coordinator = StateObject(wrappedValue: LyricsCoordinator(authManager: auth))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authManager)
                .environmentObject(coordinator)
                .preferredColorScheme(.dark)
        }
    }
}
