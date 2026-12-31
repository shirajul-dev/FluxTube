# FluxTube: YouTube Client App

![FluxTube](doc/banner.jpg)

<p align="center">
<a href="https://github.com/shirajul-dev/FluxTube/releases" alt="GitHub release"><img src="https://img.shields.io/github/release/shirajul-dev/FluxTube.svg" ></a>
<a href="https://www.gnu.org/licenses/gpl-3.0.en.html" alt="License GPL v3"><img src="https://shields.io/badge/License-GPL%20v3-blue.svg" ></a>
  <a href="https://github.com/shirajul-dev/FluxTube/releases" alt="Flutter Version"><img src="https://shields.io/badge/Flutter-v3.47.1-blue.svg" ></a>
  <a href="https://github.com/shirajul-dev/FluxTube/releases" alt="GitHub downloads"><img src="https://img.shields.io/github/downloads/shirajul-dev/FluxTube/total.svg?label=FluxTube+Downloads" ></a>
</p>

An ad-free YouTube client built with Flutter. Watch YouTube videos without ads, subscribe to channels, retrieve video dislikes, read comments, save videos, manage a drag-and-drop playback queue, control autoplay, configure multi-flow auto sleep/stop timers, and more.

> **Maintainer / Developer:** [Md Shirajul Islam](https://facebook.com/no.name.virus) — built on top of the open-source FluxTube project (GPL v3.0).

## What's New (Enhanced Build — v0.10.3)

- **Dual UI Design System — Official YouTube Android Clone + Original FluxTube UI**:
  - Pixel-accurate **Official YouTube Android UI** across the entire app: flat `#0F0F0F` / `#FFFFFF` chrome, YouTube top bar & flat bottom navigation bar (`Home`, `Shorts`, `Subscriptions`, `You`), full-bleed edge-to-edge video cards, official YouTube **You / Library** tab (`Accounts v` floating profile switcher dropdown, Watch Stats recap card, `History >` carousel with red progress bars, `Library` filter chips & stacked-thumbnail collection rows), flat iconless YouTube **Settings / General** pages with YouTube blue switches, official Watch page layout (channel row above capsule action pills, combined Like/Dislike pill, Comments preview card, `#FF0000` red seekbar), and YouTube Subscriptions avatar strip.
  - **100% Preserved Original FluxTube UI**: Every original FluxTube screen and feature remains intact.
  - **Config File + Live In-App Switcher**:
    - Change the default UI style in **`lib/core/config/ui_design_config.dart`** via `UiDesignConfig.defaultDesign` (`UiDesignStyle.youtube` or `UiDesignStyle.original`).
    - Or switch live anytime in-app via **Settings → General → UI design style** (YouTube UI) or **Settings → Common → UI design style** (Original UI).
- **Video Player Autoplay Toggle**:
  - Enable or disable Autoplay directly from the video player top bar (inline and fullscreen), the watch-screen Queue bar, the player settings sheet, or **Settings → Video**.
  - Persists across sessions and controls whether playback auto-advances to the next queued or related video when the current video finishes.
- **Video Card Action Menu (3-Dot Menu)**:
  - Every video card across Home, Search, Trending, Subscriptions, Channels, Related Videos, Continue Watching, Saved, and Playlists includes a 3-dot quick-action sheet (and long-press support).
  - Actions include **Play next**, **Add / Remove from queue**, **Save / Remove from saved**, **Save to playlist** (with instant new-playlist creation), **Share**, **Copy link**, **Go to channel**, and **Open on YouTube**.
- **Interactive Playback Queue with Drag-and-Drop Reordering**:
  - Build a custom playback queue from any list, see live queue counts in the app header and video player bar, and drag-and-drop items by their handles to reorder upcoming playback positions.
  - Displays **Now playing** and **Up next** indicators, shuffle, clear, item removal, and direct playback launch from the queue sheet.
- **Professional Video Player Loading Flow**:
  - Shows a smooth video thumbnail preview backdrop, an animated loading spinner in place of a premature pause icon, known video duration/loading status instead of `0:00 / 0:00`, and an animated indeterminate loading progress bar until playback starts.
- **Fullscreen Screen Lock**:
  - Dedicated **Lock screen** button inside the fullscreen player to block accidental taps, brightness/volume swipes, and back-button exits, with a clean **"Screen locked • Tap to unlock"** overlay pill.
- **Multi-Flow Auto Sleep / Stop Mode**:
  - **Duration-Based Flow**: Presets (`5m` to `2h`) + custom hours & minutes, optional **Count watch time only** (pauses countdown whenever video pauses), and **Finish current video** before stopping.
  - **Clock Time-Based Flow**: Schedule playback to stop at an exact time of day (quick chips like `+30m`, `Next hour`, `11:00 PM`, `12:00 AM`, or full time picker with automatic next-day rollover).
  - **Video & Queue-Based Flow**: Stop at **End of current video**, **After N videos** (presets + custom stepper), **End of playback queue**, or at an **exact video timestamp**.
  - **Smart Stop Behavior**: Choose **Pause**, **Stop & exit player**, or **Close app**; enable smooth 10-second **Audio fade-out**; optionally **Turn off Autoplay on stop**; monitor live countdown badges in the player, watch bar, app bar, and settings; and extend on the fly (`+5m`, `+15m`, `+1 video`) from the active card or ending-soon banner.
- **Updated Developer Info & Direct Releases**:
  - In-app **Settings → About → Developer** credits **Md Shirajul Islam** with direct link to [facebook.com/no.name.virus](https://facebook.com/no.name.virus), and automated GitHub Releases publish signed universal and per-ABI Android APKs.

## Core Features

- **No Login Needed**: Use the app without any login requirements.
- **Ad-Free Experience**: Enjoy YouTube videos without interruptions.
- **Multiple YouTube Services**: Switch between NewPipe Extractor and Invidious backends (Piped and Explode were retired — see [Retired providers](#retired-providers)).
- **Download Videos**: Download videos and audio in multiple qualities with FFmpeg merging support.
- **Background Playback**: Continue listening with notification controls (play/pause/seek).
- **Picture-in-Picture**: System PiP mode - auto-enters when pressing home while playing.
- **SponsorBlock**: Auto-skip sponsored segments, intros, outros, and more.
- **Multiple Profiles**: Separate subscriptions, history, and saved videos per profile.
- **Channel Subscriptions**: Subscribe to your favorite channels.
- **Dislike Retrieval**: See the number of dislikes on videos.
- **Comment Section**: Read video comments and replies.
- **Save Videos & Local Playlists**: Save videos to watch later or custom local playlists with search and sorting.
- **Deep Linking**: Open YouTube links directly in FluxTube.
- **NewPipe-Compatible Backup**: Import/export data as NewPipe-compatible ZIP files.
- **Select Your Region**: Customize the content based on your region.
- **Multi-Language Support**: 12+ languages supported.
- **Watch Live Streams**: Enjoy live content (with Auto Sleep support for live streams too).
- **Video Fit Modes**: Contain, cover, fill, fit-width, fit-height.
- **Customizable Skip Interval**: Double-tap to skip 5–60 seconds.
- **Watch Videos up to 4K Quality**: Enjoy videos in high quality up to 4K resolution.
- **Distraction-Free Mode**: Hide comments and related videos.

###### Note:

Some features are only available when using the NewPipe Extractor service.

## Screenshots

<div align="center">
  <img src="doc/screenshots/home.jpg" alt="Home: hero card, Continue Watching and category chips" width="30%">
  <img src="doc/screenshots/watch.jpg" alt="Watch: player controls, actions and related videos" width="30%">
  <img src="doc/screenshots/shorts.jpg" alt="Shorts feed from your subscriptions" width="30%">
</div>
<div align="center">
  <img src="doc/screenshots/subscriptions.jpg" alt="Subscriptions videos feed with filters" width="30%">
  <img src="doc/screenshots/library.jpg" alt="Library: watch stats, saved, history, downloads and playlists" width="30%">
  <img src="doc/screenshots/settings.jpg" alt="Settings with profiles" width="30%">
</div>

## Download

<p>
  <a href="https://github.com/shirajul-dev/FluxTube/releases">
    <img alt="Get it on GitHub" src="doc/get-it-on-gb.png" width="200">
  </a>
</p>

You can download the latest universal or ABI-specific Android APK from the [GitHub Releases page](https://github.com/shirajul-dev/FluxTube/releases).

## FluxTube vs NewPipe App

If you select "NewPipe Extractor" as your YouTube service in FluxTube, it uses the same [NewPipe Extractor](https://github.com/TeamNewPipe/NewPipeExtractor) library under the hood. So what's the difference?

|                                | FluxTube                                | NewPipe App                   |
| ------------------------------ | --------------------------------------- | ----------------------------- |
| **Framework**                  | Flutter (cross-platform)                | Native Android (Kotlin/Java)  |
| **Multiple Backends**          | Yes (NewPipe Extractor, Invidious)      | No (NewPipe Extractor only)   |
| **Fallback Options**           | Switch service if one breaks            | Wait for app update           |
| **SponsorBlock**               | Built-in                                | Requires fork (e.g., Tubular) |
| **Multiple Profiles**          | Yes                                     | No                            |
| **Download**                   | Yes (all services, with FFmpeg merging) | Yes                           |
| **Background Play**            | Yes (with notification controls)        | Yes                           |
| **System PiP**                 | Yes (auto-enter on home press)          | Yes                           |
| **Drag-and-Drop Queue**        | Yes (with 3-dot card action menus)      | Yes                           |
| **Multi-Flow Auto Sleep Mode** | Yes (Duration, Clock, Videos, Queue)    | Basic timer only              |
| **Fullscreen Screen Lock**     | Yes                                     | Yes                           |

## Recommended Settings

For the best experience:

| Use Case                          | YouTube Service     | Notes                                                 |
| --------------------------------- | ------------------- | ----------------------------------------------------- |
| **Recommended**                   | NewPipe Extractor   | Direct extraction, most reliable, no instances needed |
| **When NewPipe Extractor breaks** | Invidious (Limited) | Instance-based; few public instances still allow apps |

> **Tip:** Click on "Auto-Check Instances" in settings for automatic failover when an instance becomes unavailable.

### Retired providers

Checked live on 2026-10-02. Both are hidden from the service picker; anyone still set to one is moved to NewPipe Extractor automatically.

| Provider            | Status                          | Why                                                                                                                                                                                                                                   |
| ------------------- | ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Piped**           | Unusable (project still active) | YouTube blocks the datacenter IPs public instances run on. 14 of 15 public API instances were dead, and the last one served only 401 mirror media. The Piped team is rebuilding on [rustypipe](https://github.com/TeamPiped/rustypipe). |
| **YouTube Explode** | Unmaintained                    | `youtube_explode_dart` has had no release or merged fix since May 2026; adaptive streams return 403 and only 360p still plays.                                                                                                       |

NewPipe Extractor already covers Explode's role (on-device extraction from your own IP, up to 4K) and is actively maintained. For a server-side, privacy-proxy option, Invidious (with [invidious-companion](https://github.com/iv-org/invidious-companion)) is the maintained alternative.

## Todo

- [X] Playlist Support
- [X] Picture in Picture Mode
- [X] Channel Profile Support
- [X] Subtitle Support
- [X] Unlimited Scroll Support
- [X] User Profiles
- [X] SponsorBlock
- [X] NewPipe-Compatible Backup/Restore
- [X] Deep Linking / Share Intent
- [X] Search History
- [X] Download Videos (all services)
- [X] Background Playback with Notification Controls
- [X] Android System Picture-in-Picture
- [X] Save Downloads to Public Storage
- [X] Database Migration (Isar → Drift)
- [X] Video Player Autoplay Toggle
- [X] Video Card 3-Dot Action Menu & Drag-and-Drop Playback Queue
- [X] Smooth Video Player Loading Flow
- [X] Fullscreen Screen Lock
- [X] Multi-Flow Auto Sleep / Stop Mode

## Contribution & Build Notes

Contributions are welcome!

1. Fork the repository.
2. Create a new branch: `git checkout -b my-feature-branch`
3. Commit your changes: `git commit -m 'Add some feature'`
4. Push to the branch: `git push origin my-feature-branch`
5. Submit a pull request.

#### Build Environment Notes

- Flutter version: `3.47.1`
- Code generation (Drift, Freezed, Injectable, JSON serialization): `dart run build_runner build --delete-conflicting-outputs`
- Translation generation: `dart run intl_utils:generate`
- Release APKs: `flutter build apk --release` and `flutter build apk --release --split-per-abi`

## Developer

- **Developer:** [Md Shirajul Islam](https://facebook.com/no.name.virus)
- **GitHub:** [shirajul-dev/FluxTube](https://github.com/shirajul-dev/FluxTube)
- **Original Upstream Project:** [mu-fazil-vk/FluxTube](https://github.com/mu-fazil-vk/FluxTube)

## License

FluxTube is free software licensed under GPL v3.0.

## Privacy Policy

The FluxTube project is designed to offer a private, anonymous YouTube experience. The app ensures no data is collected without your explicit consent. Your privacy is a top priority. Enjoy watching YouTube securely with FluxTube.

## Warning

```
This project was created for learning purposes and is not affiliated with any content provider. 
All videos, content, and trademarks are the property of their respective owners. 
FluxTube is not responsible for any copyright infringements. This software is provided "as-is" without 
any warranty, and the author is not liable for any damages arising from its use.

This project is not officially associated with YouTube. 
```
