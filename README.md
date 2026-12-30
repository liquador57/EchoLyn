# LyriBar

Real-time synced Spotify lyrics for **Apple CarPlay (iOS 26+ Live Activities & CarPlay Widgets)**, **Lock Screen**, **StandBy**, and **Dynamic Island** — designed to be built in the cloud and sideloaded from **Windows + iPhone** using a free Apple ID (no Mac required).

## Features

- **Real-time synced lyrics**: Polls Spotify every 4 seconds with half-RTT latency compensation and interpolates lyric lines every 350ms locally.
- **Free lyrics via LRCLIB**: Fetches synced `.lrc` lyrics from [lrclib.net](https://lrclib.net) with cleaned-title & closest-duration fallback, instrumental detection, and smart caching (never caches temporary offline failures).
- **CarPlay, Lock Screen & Dynamic Island**: Live Activity displays previous, bold current, and upcoming lyric lines with a live progress bar.
- **CarPlay & StandBy Widget**: Pre-schedules upcoming lyric line transitions in WidgetKit (`.systemSmall` & `.systemMedium`) and adapts to CarPlay's rendering modes.
- **Background Keep-Alive**: Loops an in-memory silent PCM track mixed with other audio (`.mixWithOthers`) with automatic CarPlay route-change and interruption recovery so Live Activities keep updating while your iPhone is locked in CarPlay without pausing or ducking Spotify.
- **Free Apple ID friendly**: Bundles both the Live Activity and CarPlay Widget into a single extension target (`LyriBarWidgets`), using only **2 App IDs** (fits inside a free Apple ID's 3-App-ID limit) with automatic SideStore/AltStore App Group resolution.
- **Timing offset control**: Fine-tune lyric sync between `-2.00s` and `+2.00s` in `0.25s` steps.

---

## Step 1: Create a Free Spotify Client ID

LyriBar uses **OAuth 2.0 PKCE**, so you only need a Spotify Client ID (no Client Secret).

1. Go to the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) and sign in with your Spotify Premium account.
2. Click **Create app**.
3. Fill in:
   - **App name**: `LyriBar`
   - **App description**: `Personal CarPlay lyrics display`
   - **Redirect URI**: `lyribar://callback` *(must match exactly)*
   - **Which API/SDKs are you planning to use?**: check **Web API**
4. Save the app, open **Settings**, and copy your **Client ID**.

---

## Step 2: Build `LyriBar.ipa` on GitHub Actions (No Mac Needed)

1. Push this repository to GitHub (public or private).
2. Open the **Actions** tab in your GitHub repo.
3. Wait for the **Build LyriBar IPA** workflow to finish (or click **Run workflow** manually).
4. Open the completed workflow run and download the **`LyriBar-IPA`** artifact, then unzip it to get **`LyriBar.ipa`**.

---

## Step 3: Sideload `LyriBar.ipa` from Windows

### Option A: SideStore (Recommended)
SideStore automatically preserves App Groups between the main app and widget extension and lets you refresh wirelessly on-device every 7 days.

1. Set up [SideStore](https://sidestore.io) on your Windows PC and iPhone.
2. Transfer `LyriBar.ipa` to your iPhone (iCloud Drive, Files, or USB).
3. Open **SideStore** on your iPhone → **My Apps** → tap **`+`** → select `LyriBar.ipa`.
4. When prompted about App Extensions, choose **Keep App Extensions** so the Live Activity and CarPlay Widget are installed (uses 2 of your 3 free App IDs).

### Option B: Sideloadly (Windows USB)
1. Install [Sideloadly](https://sideloadly.io) and iTunes (non-Microsoft Store version) on Windows.
2. Connect your iPhone via USB and trust the computer.
3. Drag `LyriBar.ipa` into Sideloadly, enter your Apple ID, and click **Start**.
4. On your iPhone, go to **Settings → General → VPN & Device Management** and trust your Apple ID developer certificate.

---

## Step 4: Connect Spotify & Enable iOS 26 CarPlay

1. Open **LyriBar** on your iPhone — the **Setup** sheet opens automatically on first launch.
2. Paste your **Spotify Client ID** (you can tap **Copy** next to `lyribar://callback` to verify your Redirect URI).
3. Tap **Sign In with Spotify** and approve access.
4. Enable Live Activities on iPhone:
   - **Settings → Apps → LyriBar → Live Activities** → **ON** (+ **Allow Frequent Updates** **ON**)
   - **Settings → Face ID & Passcode → Allow Access When Locked → Live Activities** → **ON**
5. Add the CarPlay Widget (iOS 26+):
   - **Settings → General → CarPlay → [Your Car] → Widgets** → **Add Widget** → select **LyriBar Lyrics**.
6. Start playing a song in **Spotify**, return to **LyriBar**, make sure **Keep-Alive** is toggled **ON**, and tap **Start CarPlay Sync**.

---

## Project Structure

```text
project.yml                         # XcodeGen specification (2 targets, iOS 17.0+, Swift 5)
Shared/                             # Compiled into both LyriBar and LyriBarWidgets
  LyricLine.swift                   # LRC parser & active line lookup
  TrackInfo.swift                   # Track metadata & local clock interpolation
  LyricsActivityAttributes.swift    # ActivityKit attributes & ContentState
  SharedLyricsStore.swift           # App Group JSON snapshot store + SideStore auto-resolution
LyriBar/                            # Main iOS app target (com.lyribar.app)
  LyriBarApp.swift                  # SwiftUI @main entry point
  Info.plist                        # Live Activities, background audio, lyribar:// URL scheme
  LyriBar.entitlements              # App Group: group.com.lyribar.shared
  Assets.xcassets/                  # Spotify green AccentColor & AppIcon placeholder
  Services/
    SpotifyAuthManager.swift        # OAuth 2.0 PKCE + Keychain + auto-refresh
    SpotifyPlaybackService.swift    # Currently-playing polling + half-RTT + podcast/ad safety
    LrcLibService.swift             # Free synced lyrics API + cleaned-title fallback + smart cache
    BackgroundAudioKeeper.swift     # In-memory silent WAV keep-alive + route-change recovery
    LyricsCoordinator.swift         # Orchestrates polling, 350ms sync, ActivityKit & WidgetKit
  Views/
    ContentView.swift               # Dark karaoke dashboard & CarPlay sync controls
    SetupView.swift                 # Spotify Client ID, redirect URI, OAuth & CarPlay checklist
LyriBarWidgets/                     # Single extension target (com.lyribar.app.widgets)
  LyriBarWidgetsBundle.swift        # @main WidgetBundle
  LyricsLiveActivity.swift          # CarPlay Dashboard, Lock Screen & Dynamic Island UI
  CarPlayLyricsWidget.swift         # WidgetKit TimelineProvider pre-scheduling lyric lines
  Info.plist                        # WidgetKit extension configuration
  LyriBarWidgets.entitlements       # Matching App Group: group.com.lyribar.shared
.github/workflows/build-ipa.yml     # Cloud macOS build producing unsigned LyriBar.ipa
```
