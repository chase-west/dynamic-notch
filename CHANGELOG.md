# Changelog

All notable changes to Dynamic Notch will be tracked here.

## v0.1.0 — Foundation (Alcove-inspired)

First tracked version. Pill-style dynamic notch for macOS, inspired by Alcove.

### Compact state
- 260 × 32 horizontal pill, flush with the hardware notch top edge
- Content sits in the side strips beside the hardware notch (never overlaps menu bar content — 18pt icons with 12pt padding fit exactly inside the hardware-notch-safe zone)
- Left: album artwork thumbnail with subtle rim + drop shadow
- Right: accent-tinted playing bars (waveform color picked from album art)
- Pure sRGB #000 fill — matches the hardware notch as closely as a rendered pixel can

### Expanded — Duo Mode
- 460 × 168 with music on the left, calendar on the right
- **Music column:** album art (54×54), title, artist, top-right waveform, live progress bar with elapsed + `-remaining` time labels, prev / circular-prominent play / next controls
- **Calendar column:** big `SUN 5` date header, up to 3 upcoming events as tinted color-bar pills
- Accent color extracted from album art (most-saturated pixel in downscaled 6×6), tints waveform + progress bar

### Live activity HUDs (320 × 44)
- **Device HUD**: AirPods / headphones / speaker connect/disconnect via CoreAudio `kAudioHardwarePropertyDefaultOutputDevice` — shows device icon, name, and status. Auto-dismisses after 2.2s.
- **Wake HUD**: lock-screen-style greeter on `NSWorkspace.screensDidWakeNotification` — shows time, date, and next event. Auto-dismisses after 3s.

### Interaction
- Hover to expand → Duo Mode (with spring animation, ~0.4s)
- Horizontal two-finger swipe on expanded pill = prev / next track (threshold 160pt, cooldown 0.9s, gesture-phase-tracked)
- Right-click the notch = context menu with Quit (never need to hunt for the menu bar icon)
- Global `NSEvent` mouse monitor flips `ignoresMouseEvents` per cursor position — clicks outside the pill pass through to apps below (critical fix; earlier iterations dropped clicks)

### System integration
- Launch at Login via `SMAppService.mainApp.register()` (auto-enabled on first run)
- Repositions on screen / wake / Space changes and when the notched display is connected or disconnected
- Menu bar icon with waveform symbol + toggles + Quit
- Calendar access via EventKit (`NSCalendarsUsageDescription` + `NSCalendarsFullAccessUsageDescription`)
- AppleScript automation for Spotify + Music (first playback control asks for permission)
- Single-instance guard at bootstrap

### Known gaps / future work
- Do Not Disturb / Focus-mode HUD (no public macOS API — would need private framework or fragile Distributed-Notification path)
- Volume HUD (removed — duplicating the macOS one was worse than neither)
- AirPlay output picker action (currently just brings source app to front)
- Scrolling marquee for long artist/title strings in the expanded view
- Dolby Atmos / Lossless format badges (Spotify AppleScript dictionary doesn't expose)
- Swipe-down-to-collapse gesture while expanded
