# Dynamic Notch

A minimal, beautiful dynamic-notch app for macOS. Hover the top-center of your screen and the notch smoothly expands to reveal now-playing controls, battery, clock, and more. Works on notched MacBooks (M1 Pro / Max / M2+, M3, M4) and as a virtual notch on non-notched Macs.

## What it gives you

- **Now Playing** — album art, title, artist, album, play/pause/next/previous. Supports Spotify and Apple Music.
- **Battery indicator** — compact pill when collapsed, percentage + charging bolt when expanded.
- **Clock + date** — right-aligned, rounded digits.
- **Animated "playing bars"** — three animated bars indicate playback.
- **Menu bar icon** — toggle launch-at-login, hide/show the notch, refresh, quit.
- **All-Spaces + fullscreen aware** — the notch stays visible as you swipe between desktops and over fullscreen apps.
- **Multi-display aware** — automatically hops to the notched display; falls back to the main screen if there isn't one; rebuilds itself when monitors plug/unplug or the Mac wakes.
- **Click-through** — the clear area around the notch doesn't swallow clicks.

## Build locally

Run `./build.sh` to create `DynamicNotch.app` in the project folder. This step leaves your Applications folder untouched.

## Install (one command)

```bash
./install.sh
```

That script:
1. Builds the Swift package.
2. Packages the binary into `DynamicNotch.app`.
3. Ad-hoc signs it.
4. Copies it to `/Applications`.
5. Launches it.
6. Registers it with `SMAppService` so it auto-starts on login.

**Requirements:** macOS 13+ and the Xcode Command Line Tools. If you don't have them:
```bash
xcode-select --install
```

## First-launch notes

- The first time you use a playback control, macOS will ask for Automation permission to control Spotify/Music. Click **OK**. (No permissions are needed to *read* now-playing info.)
- Because the app is ad-hoc signed (not notarized), the first launch may show a Gatekeeper prompt. If you hit "cannot be opened," right-click the app in `/Applications` → **Open**.
- Auto-launch registers on first run. Toggle it off anytime from the menu bar icon.

## Uninstall

```bash
./install.sh uninstall
```

## How the edge cases are handled

| Situation | Behavior |
|---|---|
| External display plugged/unplugged | `didChangeScreenParameters` → controller re-picks the best screen and rebuilds the window on it. |
| Swiping between Spaces | `canJoinAllSpaces` — the notch is visible on every Space. |
| Fullscreen apps (YouTube, Xcode fullscreen, etc.) | `fullScreenAuxiliary` — the notch floats above. |
| Mission Control / App Exposé | The notch temporarily hides with system windows, then returns. |
| Wake from sleep | `NSWorkspace.didWakeNotification` + `screensDidWakeNotification` re-position the window. |
| Non-notched Mac (Intel, Air, mini, Studio, Display) | Renders as a small virtual notch on the main display. |
| Cursor leaves during expansion | A 0.55s grace period keeps the hit region expanded so re-entry still triggers; fully collapses after. |
| Clicks in the clear area around the notch | Custom `hitTest` returns nil — clicks pass through to the window underneath. |

## Project layout

```
DynamicNotch/
├── Package.swift                 # SwiftPM manifest, macOS 13+
├── build.sh                      # swift build → .app bundle + ad-hoc sign
├── install.sh                    # build + install + launch (+ uninstall)
├── Resources/
│   └── Info.plist                # LSUIElement=true, permission strings
└── Sources/DynamicNotch/
    ├── main.swift                # single-instance guard, bootstrap
    ├── AppDelegate.swift         # menu bar, notification observers
    ├── LaunchAtLogin.swift       # SMAppService wrapper
    ├── NotchController.swift     # window/screen lifecycle
    ├── NotchScreen.swift         # screen selection + notch geometry
    ├── NotchWindow.swift         # borderless NSPanel
    ├── NotchHostingView.swift    # custom hitTest for click-through
    ├── NotchViewModel.swift      # hover state + hysteresis
    ├── MediaController.swift     # Spotify/Music via AppleScript
    ├── BatteryMonitor.swift      # IOKit power source polling
    ├── ClockModel.swift          # time + date
    ├── NotchView.swift           # compact/expanded container
    ├── NotchShape.swift          # animatable rounded-bottom shape
    ├── CompactView.swift         # collapsed content
    ├── ExpandedView.swift        # music + system widgets
    └── Components.swift          # PlayingBars, BatteryPill, ControlButton
```

## Known limits / possible next steps

- **Apple Music artwork** isn't fetched (the artwork lives in the local library, not a URL). The expanded view falls back to a gradient when no URL is available.
- No AirDrop-style file shelf yet. NSDragDestination on the notch would add this cleanly.
- No calendar / weather / timer widgets yet. Add another widget to `ExpandedView` by following the pattern of `SystemWidget`.
- Unsigned app — for distribution you'd want a Developer ID certificate and notarization.

## Why AppleScript for media?

The private MediaRemote framework used to be the cleanest path, but Apple restricted third-party now-playing data on macOS 15.4+. AppleScript (via Spotify's and Music's scripting dictionaries) is slower but still works reliably and only asks for a single clear permission.
