import Foundation
import AppKit
import SwiftUI

/// Polls Spotify and Apple Music for now-playing info via AppleScript.
/// AppleScript was chosen over the private MediaRemote framework because MediaRemote
/// stopped returning now-playing info for third-party apps on macOS 15.4+.
///
/// First launch will prompt for "Automation" permission to control Spotify/Music.
final class MediaController: ObservableObject {

    enum Source: String {
        case spotify = "Spotify"
        case music = "Music"
        case none = ""
    }

    struct Track: Equatable {
        var title: String
        var artist: String
        var album: String
        var artworkURL: String?
        var isPlaying: Bool
        var position: Double   // seconds elapsed
        var duration: Double   // seconds total
    }

    @Published var title: String = ""
    @Published var artist: String = ""
    @Published var album: String = ""
    @Published var artwork: NSImage?
    @Published var isPlaying: Bool = false
    @Published var source: Source = .none
    @Published var hasActiveMedia: Bool = false
    @Published var position: Double = 0
    @Published var duration: Double = 0

    /// Wall-clock time at which `position` was last sampled. Views use this to
    /// interpolate progress smoothly between the 3-second polls.
    @Published var positionUpdatedAt: Date = Date()

    /// Alcove-style accent color extracted from the album art. Views tint the
    /// waveform, progress bar, and other live-activity accents with this.
    @Published var accentColor: Color = .white

    /// Interpolated position: last-sampled position plus elapsed wall-clock time
    /// since the sample, clamped to duration. Extrapolates only while playing.
    func currentPosition(at date: Date) -> Double {
        if isPlaying {
            return min(duration, position + max(0, date.timeIntervalSince(positionUpdatedAt)))
        }
        return position
    }

    /// 0…1 progress ratio computed from currentPosition. Safe against zero-length tracks.
    func currentProgress(at date: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, currentPosition(at: date) / duration))
    }

    private var timer: Timer?
    private var lastArtworkURL: String?

    /// AppleScript is not thread-safe: serialize all calls onto one queue so two
    /// concurrent refreshes (e.g. timer + manual) never enter NSAppleScript at once.
    private let scriptQueue = DispatchQueue(label: "com.chase.dynamicnotch.script",
                                            qos: .userInitiated)

    init() {
        start()
    }

    deinit {
        timer?.invalidate()
    }

    func start() {
        timer?.invalidate()
        // 3s is frequent enough to feel live without hammering AppleScript.
        let t = Timer(timeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        refresh()
    }

    /// Manually kick a refresh (used after user taps play/pause/next/prev and on menu action).
    func refresh() {
        scriptQueue.async { [weak self] in
            guard let self else { return }
            // Prefer whichever app is actively playing. If both report "playing", Spotify wins.
            let spotify = Self.fetchSpotify()
            let music = Self.fetchMusic()

            let chosen: (Track, Source)?
            if let s = spotify, s.isPlaying {
                chosen = (s, .spotify)
            } else if let m = music, m.isPlaying {
                chosen = (m, .music)
            } else if let s = spotify {
                chosen = (s, .spotify)
            } else if let m = music {
                chosen = (m, .music)
            } else {
                chosen = nil
            }

            DispatchQueue.main.async {
                if let (track, source) = chosen {
                    self.apply(track: track, source: source)
                } else {
                    self.clear()
                }
            }
        }
    }

    private func apply(track: Track, source: Source) {
        self.title = track.title
        self.artist = track.artist
        self.album = track.album
        self.isPlaying = track.isPlaying
        self.position = track.position
        self.duration = track.duration
        self.positionUpdatedAt = Date()
        self.source = source
        self.hasActiveMedia = true

        if track.artworkURL != lastArtworkURL {
            lastArtworkURL = track.artworkURL
            if let urlString = track.artworkURL, let url = URL(string: urlString) {
                loadArtwork(from: url)
            } else {
                self.artwork = nil
            }
        }
    }

    private func clear() {
        self.title = ""
        self.artist = ""
        self.album = ""
        self.isPlaying = false
        self.source = .none
        self.hasActiveMedia = false
        self.artwork = nil
        self.lastArtworkURL = nil
        self.position = 0
        self.duration = 0
        self.accentColor = .white
    }

    private func loadArtwork(from url: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self, let data, let image = NSImage(data: data) else { return }
            let color = Self.dominantAccent(from: image)
            DispatchQueue.main.async {
                self.artwork = image
                self.accentColor = color
            }
        }.resume()
    }

    /// Picks a visually distinctive accent color from the album art.
    /// Strategy: downscale to 6×6, then pick the most saturated pixel. Falls
    /// back to a neutral warm white if extraction fails or the art is grayscale.
    private static func dominantAccent(from image: NSImage) -> Color {
        let side = 6
        let bytesPerRow = side * 4
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB) else { return .white }
        guard let ctx = CGContext(
            data: nil, width: side, height: side,
            bitsPerComponent: 8, bytesPerRow: bytesPerRow,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return .white }

        var rect = CGRect(x: 0, y: 0, width: CGFloat(side), height: CGFloat(side))
        guard let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
            return .white
        }
        ctx.draw(cg, in: rect)
        guard let raw = ctx.data else { return .white }
        let buf = raw.assumingMemoryBound(to: UInt8.self)

        var bestColor: (r: CGFloat, g: CGFloat, b: CGFloat) = (1, 1, 1)
        var bestScore: CGFloat = -1

        for y in 0..<side {
            for x in 0..<side {
                let i = (y * side + x) * 4
                let r = CGFloat(buf[i]) / 255.0
                let g = CGFloat(buf[i + 1]) / 255.0
                let b = CGFloat(buf[i + 2]) / 255.0

                let maxC = max(r, g, b)
                let minC = min(r, g, b)
                let saturation = maxC > 0 ? (maxC - minC) / maxC : 0
                let brightness = maxC
                // Favor saturated-but-not-too-dark pixels.
                let score = saturation * 1.4 + brightness * 0.4
                if score > bestScore {
                    bestScore = score
                    bestColor = (r, g, b)
                }
            }
        }

        // Ensure the color reads well on black: lift brightness a bit if dim.
        let maxC = max(bestColor.r, bestColor.g, bestColor.b)
        let scale: CGFloat = maxC < 0.6 ? (0.6 / max(0.001, maxC)) : 1.0
        let r = min(1, bestColor.r * scale)
        let g = min(1, bestColor.g * scale)
        let b = min(1, bestColor.b * scale)
        return Color(red: r, green: g, blue: b)
    }

    // MARK: - Playback controls

    func playPause() {
        let app = activeAppName()
        guard !app.isEmpty else { return }
        scriptQueue.async { _ = Self.runAppleScript("tell application \"\(app)\" to playpause") }
        // Tiny delay so the app reports the new state, then refresh.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.refresh()
        }
    }

    func nextTrack() {
        let app = activeAppName()
        guard !app.isEmpty else { return }
        scriptQueue.async { _ = Self.runAppleScript("tell application \"\(app)\" to next track") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.refresh()
        }
    }

    func previousTrack() {
        let app = activeAppName()
        guard !app.isEmpty else { return }
        let src = source
        scriptQueue.async {
            if src == .spotify {
                _ = Self.runAppleScript("tell application \"Spotify\" to previous track")
            } else if src == .music {
                // Apple Music: `back track` is the dictionary verb that jumps to previous.
                _ = Self.runAppleScript("tell application \"Music\" to back track")
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.refresh()
        }
    }

    private func activeAppName() -> String {
        switch source {
        case .spotify: return "Spotify"
        case .music:   return "Music"
        case .none:    return ""
        }
    }

    /// Toggle shuffle for the currently-active source.
    func toggleShuffle() {
        switch source {
        case .spotify:
            scriptQueue.async {
                _ = Self.runAppleScript(
                    "tell application \"Spotify\" to set shuffling to not shuffling"
                )
            }
        case .music:
            scriptQueue.async {
                _ = Self.runAppleScript(
                    "tell application \"Music\" to set shuffle enabled to not shuffle enabled"
                )
            }
        case .none: break
        }
    }

    /// "AirPlay-like" action — for now, bring the music app to the front so the
    /// user can pick output / see playlists / etc. We can replace this later with
    /// actual AirPlay output routing once we wire up the audio device APIs.
    func openSource() {
        let app = activeAppName()
        guard !app.isEmpty else { return }
        scriptQueue.async {
            _ = Self.runAppleScript("tell application \"\(app)\" to activate")
        }
    }

    // MARK: - AppleScript fetchers

    private static let sep = "|@@|"

    static func fetchSpotify() -> Track? {
        // Spotify AppleScript units: `duration` returns milliseconds,
        // `player position` returns seconds (real).
        let script = """
        if application "Spotify" is running then
            tell application "Spotify"
                try
                    if player state is stopped then return ""
                    set _title to name of current track
                    set _artist to artist of current track
                    set _album to album of current track
                    set _artUrl to (artwork url of current track) as string
                    set _state to player state as string
                    set _dur to duration of current track
                    set _pos to player position
                    return _title & "\(sep)" & _artist & "\(sep)" & _album & "\(sep)" & _artUrl & "\(sep)" & _state & "\(sep)" & _dur & "\(sep)" & _pos
                on error
                    return ""
                end try
            end tell
        else
            return ""
        end if
        """
        guard let out = runAppleScript(script), !out.isEmpty else { return nil }
        let parts = out.components(separatedBy: sep)
        guard parts.count >= 7 else { return nil }
        // Spotify's duration is in ms. Convert to seconds.
        let durMs = Double(parts[5]) ?? 0
        let pos = Double(parts[6]) ?? 0
        return Track(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            artworkURL: parts[3].isEmpty ? nil : parts[3],
            isPlaying: parts[4].lowercased().contains("playing"),
            position: pos,
            duration: durMs / 1000.0
        )
    }

    static func fetchMusic() -> Track? {
        // Music AppleScript units: both `duration` and `player position` are seconds.
        let script = """
        if application "Music" is running then
            tell application "Music"
                try
                    if player state is stopped then return ""
                    set _title to name of current track
                    set _artist to artist of current track
                    set _album to album of current track
                    set _state to player state as string
                    set _dur to duration of current track
                    set _pos to player position
                    return _title & "\(sep)" & _artist & "\(sep)" & _album & "\(sep)" & _state & "\(sep)" & _dur & "\(sep)" & _pos
                on error
                    return ""
                end try
            end tell
        else
            return ""
        end if
        """
        guard let out = runAppleScript(script), !out.isEmpty else { return nil }
        let parts = out.components(separatedBy: sep)
        guard parts.count >= 6 else { return nil }
        let dur = Double(parts[4]) ?? 0
        let pos = Double(parts[5]) ?? 0
        return Track(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            artworkURL: nil, // Apple Music artwork is in the database; fetching requires more work.
            isPlaying: parts[3].lowercased().contains("playing"),
            position: pos,
            duration: dur
        )
    }

    @discardableResult
    static func runAppleScript(_ source: String) -> String? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let result = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return result.stringValue
    }
}
