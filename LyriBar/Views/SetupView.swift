import SwiftUI
import UIKit

struct SetupView: View {
    @EnvironmentObject private var authManager: SpotifyAuthManager
    @EnvironmentObject private var coordinator: LyricsCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var copiedRedirectURI = false

    private let spotifyGreen = Color(red: 0.114, green: 0.725, blue: 0.329)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Spotify Client ID")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        HStack {
                            TextField("Paste 32-character Client ID", text: $authManager.clientID)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.callout.monospaced())

                            if !authManager.clientID.isEmpty {
                                Button {
                                    authManager.clientID = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Redirect URI (add this in Spotify Developer Dashboard)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        HStack {
                            Text(SpotifyAuthManager.redirectURI)
                                .font(.callout.monospaced())
                                .foregroundStyle(.white)
                            Spacer()
                            Button {
                                UIPasteboard.general.string = SpotifyAuthManager.redirectURI
                                copiedRedirectURI = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                    copiedRedirectURI = false
                                }
                            } label: {
                                Label(copiedRedirectURI ? "Copied" : "Copy", systemImage: copiedRedirectURI ? "checkmark" : "doc.on.doc")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(spotifyGreen.opacity(0.2), in: Capsule())
                                    .foregroundStyle(spotifyGreen)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } header: {
                    Text("Spotify Developer App (Free Personal Tier)")
                } footer: {
                    Text("Uses OAuth 2.0 PKCE — no Client Secret is required.")
                }

                Section("Account") {
                    HStack {
                        Label(
                            authManager.isAuthenticated ? "Connected to Spotify" : "Not Connected",
                            systemImage: authManager.isAuthenticated ? "checkmark.circle.fill" : "person.crop.circle.badge.xmark"
                        )
                        .foregroundStyle(authManager.isAuthenticated ? spotifyGreen : .secondary)
                        Spacer()
                    }

                    if let authError = authManager.authError {
                        Text(authError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    if authManager.isAuthenticated {
                        Button(role: .destructive) {
                            coordinator.stopSync()
                            authManager.signOut()
                        } label: {
                            HStack {
                                Spacer()
                                Text("Sign Out of Spotify")
                                    .fontWeight(.semibold)
                                Spacer()
                            }
                        }
                    } else {
                        Button {
                            Task {
                                await authManager.signIn()
                            }
                        } label: {
                            HStack {
                                Spacer()
                                if authManager.isAuthenticating {
                                    ProgressView()
                                        .tint(.black)
                                } else {
                                    Text("Sign In with Spotify")
                                        .fontWeight(.semibold)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowBackground(spotifyGreen)
                        .foregroundStyle(.black)
                        .disabled(authManager.trimmedClientID.isEmpty || authManager.isAuthenticating)
                    }
                }

                Section("iOS 26 CarPlay Setup Checklist") {
                    checklistRow(
                        number: "1",
                        title: "Enable Live Activities",
                        detail: "Settings → Apps → LyriBar → Live Activities ON (and Allow Frequent Updates)."
                    )
                    checklistRow(
                        number: "2",
                        title: "Allow Live Activities When Locked",
                        detail: "Settings → Face ID & Passcode → Allow Access When Locked → Live Activities ON."
                    )
                    checklistRow(
                        number: "3",
                        title: "Add the CarPlay Lyrics Widget",
                        detail: "iPhone Settings → General → CarPlay → [Your Car] → Widgets → Add LyriBar Lyrics."
                    )
                    checklistRow(
                        number: "4",
                        title: "Keep Background Keep-Alive ON",
                        detail: "Uses silent mixed audio so locked-screen CarPlay updates keep running without pausing Spotify."
                    )
                }

                Section("Diagnostics") {
                    HStack {
                        Text("Shared App Group")
                        Spacer()
                        Text(SharedLyricsStore.shared.isUsingAppGroup ? SharedLyricsStore.shared.activeAppGroupID : "Standard Fallback")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SharedLyricsStore.shared.isUsingAppGroup ? spotifyGreen : .orange)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    HStack {
                        Text("Lyrics Source")
                        Spacer()
                        Text("LRCLIB (Free, No Key)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("LyriBar Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func checklistRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.weight(.bold))
                .frame(width: 22, height: 22)
                .background(spotifyGreen.opacity(0.2), in: Circle())
                .foregroundStyle(spotifyGreen)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
