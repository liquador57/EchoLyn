# EchoLyn

Real-time synced Spotify lyrics for **Apple CarPlay (iOS 26+ Live Activities & CarPlay Widgets)**, **Lock Screen**, **StandBy**, and **Dynamic Island** — designed to be built in the cloud and sideloaded from **Windows + iPhone** using a free Apple ID (no Mac required).

## Features

- **Real-time synced lyrics**: Polls Spotify every 4 seconds with half-RTT latency compensation and interpolates lyric lines every 350ms locally.
- **Free lyrics via LRCLIB**: Fetches synced `.lrc` lyrics from [lrclib.net](https://lrclib.net) with closest-duration fallback and in-memory caching — no API key needed.
- **CarPlay, Lock Screen & Dynamic Island**: Live Activity displays previous, bold current, and upcoming lyric lines with a live progress bar.
- **CarPlay & StandBy Widget**: Pre-schedules upcoming lyric line transitions in WidgetKit (`.systemSmall` & `.systemMedium`) and adapts to CarPlay's rendering modes.
- **Background Keep-Alive**: Loops an in-memory silent PCM track mixed with other audio (`.mixWithOthers`) so Live Activities keep updating while your iPhone is locked in CarPlay without pausing or ducking Spotify.
- **Free Apple ID friendly**: Bundles both the Live Activity and CarPlay Widget into a single extension target (`EchoLynWidgets`), using only **2 App IDs** (fits inside a free Apple ID's 3-App-ID limit).
- **Timing offset control**: Fine-tune lyric sync between `-2.00s` and `+2.00s` in `0.25s` steps.

---

## Step 1: Create a Free Spotify Client ID

EchoLyn uses **OAuth 2.0 PKCE**, so you only need a Spotify Client ID (no Client Secret).

1. Go to the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) and sign in with your Spotify account.
2. Click **Create app**.
3. Fill in:
   - **App name**: `EchoLyn`
   - **App description**: `Personal CarPlay lyrics display`
   - **Redirect URI**: `echolyn://callback` *(must match exactly)*
   - **Which API/SDKs are you planning to use?**: check **Web API**
4. Save the app, open **Settings**, and copy your **Client ID**.

---

## Step 2: Build `EchoLyn.ipa` on GitHub Actions (No Mac Needed)

1. Push this repository to GitHub (public or private).
2. Open the **Actions** tab in your GitHub repo.
3. Wait for the **Build EchoLyn IPA** workflow to finish (or click **Run workflow** manually).
4. Open the completed workflow run and download the **`EchoLyn-IPA`** artifact, then unzip it to get **`EchoLyn.ipa`**.

---

## Step 3: Sideload `EchoLyn.ipa` from Windows

### Option A: SideStore (Recommended)
SideStore automatically preserves App Groups between the main app and widget extension and lets you refresh wirelessly on-device every 7 days.

1. Set up [SideStore](https://sidestore.io) on your Windows PC and iPhone.
2. Transfer `EchoLyn.ipa` to your iPhone (iCloud Drive, Files, or USB).
3. Open **SideStore** on your iPhone → **My Apps** → tap **`+`** → select `EchoLyn.ipa`.
4. When prompted about App Extensions, choose **Keep App Extensions** so the Live Activity and CarPlay Widget are installed (uses 2 of your 3 free App IDs).

### Option B: Sideloadly (Windows USB)
1. Install [Sideloadly](https://sideloadly.io) and iTunes (non-Microsoft Store version) on Windows.
2. Connect your iPhone via USB and trust the computer.
3. Drag `EchoLyn.ipa` into Sideloadly, enter your Apple ID, and click **Start**.
4. On your iPhone, go to **Settings → General → VPN & Device Management** and trust your Apple ID developer certificate.

---

## Step 4: Connect Spotify & Enable iOS 26 CarPlay

1. Open **EchoLyn** on your iPhone — the **Setup** sheet opens automatically on first launch.
2. Paste your **Spotify Client ID** (you can tap **Copy** next to `echolyn://callback` to verify your Redirect URI).
3. Tap **Sign In with Spotify** and approve access.
4. Enable Live Activities on iPhone:
   - **Settings → Apps → EchoLyn → Live Activities** → **ON**
   - Turn **Allow Frequent Updates** **ON**
5. Add the CarPlay Widget (iOS 26+):
   - **Settings → General → CarPlay → [Your Car] → Widgets** → **Add Widget** → select **EchoLyn Lyrics**.
6. Start playing a song in **Spotify**, return to **EchoLyn**, make sure **Keep-Alive** is toggled **ON**, and tap **Start CarPlay Sync**.

---

## Project Structure

```text
project.yml                         # XcodeGen specification (2 targets, iOS 17.0+, Swift 5)
Shared/                             # Compiled into both EchoLyn and EchoLynWidgets
  LyricLine.swift                   # LRC parser & active line lookup
  TrackInfo.swift                   # Track metadata & local clock interpolation
  LyricsActivityAttributes.swift    # ActivityKit attributes & ContentState
  SharedLyricsStore.swift           # App Group JSON snapshot store + fallback
EchoLyn/                            # Main iOS app target (com.echolyn.app)
  EchoLynApp.swift                  # SwiftUI @main entry point
  Info.plist                        # Live Activities, background audio, echolyn:// URL scheme
  EchoLyn.entitlements              # App Group: group.com.echolyn.shared
  Assets.xcassets/                  # Spotify green AccentColor & AppIcon placeholder
  Services/
    SpotifyAuthManager.swift        # OAuth 2.0 PKCE + Keychain + auto-refresh
    SpotifyPlaybackService.swift    # Currently-playing polling + half-RTT + 429 handling
    LrcLibService.swift             # Free synced lyrics API + closest-duration fallback + cache
    BackgroundAudioKeeper.swift     # In-memory silent WAV mixed audio keep-alive
    LyricsCoordinator.swift         # Orchestrates polling, 350ms sync, ActivityKit & WidgetKit
  Views/
    ContentView.swift               # Dark karaoke dashboard & CarPlay sync controls
    SetupView.swift                 # Spotify Client ID, redirect URI, OAuth & CarPlay checklist
EchoLynWidgets/                     # Single extension target (com.echolyn.app.widgets)
  EchoLynWidgetsBundle.swift        # @main WidgetBundle
  LyricsLiveActivity.swift          # CarPlay Dashboard, Lock Screen & Dynamic Island UI
  CarPlayLyricsWidget.swift         # WidgetKit TimelineProvider pre-scheduling lyric lines
  Info.plist                        # WidgetKit extension configuration
  EchoLynWidgets.entitlements       # Matching App Group: group.com.echolyn.shared
.github/workflows/build-ipa.yml     # Cloud macOS build producing unsigned EchoLyn.ipa
```
