import SwiftUI

// MARK: - Playing bars (animated when audio is playing)

struct PlayingBars: View {
    let isPlaying: Bool
    /// Max bar height. Tune to fit the parent strip.
    var maxBarHeight: CGFloat = 8
    /// Bar thickness. Slightly thicker bars at larger heights read better.
    var barWidth: CGFloat = 2
    /// Horizontal gap between bars.
    var barSpacing: CGFloat = 2
    /// Bar tint. Alcove tints this with the album's dominant color.
    var color: Color = .white

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.08, paused: !isPlaying)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: barSpacing) {
                ForEach(0..<3, id: \.self) { i in
                    let phase = t * 4.5 + Double(i) * 1.1
                    let amp = isPlaying ? (0.3 + 0.7 * abs(sin(phase))) : 0.3
                    RoundedRectangle(cornerRadius: barWidth / 2)
                        .fill(color)
                        .frame(width: barWidth, height: maxBarHeight * CGFloat(amp))
                }
            }
        }
    }
}

// MARK: - Mini battery (for compact state — sized to match ~10pt strip)

struct MiniBattery: View {
    let percentage: Int
    let isCharging: Bool

    private var color: Color {
        if isCharging { return .green }
        if percentage <= 10 { return .red }
        if percentage <= 20 { return Color(red: 1.0, green: 0.75, blue: 0.2) }
        return .white
    }

    var body: some View {
        HStack(spacing: 1) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color.white.opacity(0.5), lineWidth: 0.75)
                    .frame(width: 18, height: 8)
                RoundedRectangle(cornerRadius: 1)
                    .fill(color)
                    .frame(width: max(1.5, CGFloat(percentage) / 100 * 14), height: 5)
                    .padding(.leading, 1.5)
                if isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 6, weight: .black))
                        .foregroundColor(.black)
                        .frame(width: 18, height: 8, alignment: .center)
                }
            }
            .frame(width: 18, height: 8)
            // Battery "nub" on the right
            RoundedRectangle(cornerRadius: 0.5)
                .fill(Color.white.opacity(0.5))
                .frame(width: 1.5, height: 4)
        }
    }
}

// MARK: - Battery pill

struct BatteryPill: View {
    let percentage: Int
    let isCharging: Bool
    let showPercentage: Bool

    private var barColor: Color {
        if isCharging { return .green }
        if percentage <= 10 { return .red }
        if percentage <= 20 { return Color(red: 1.0, green: 0.75, blue: 0.2) }
        return .white
    }

    var body: some View {
        HStack(spacing: 6) {
            if showPercentage {
                Text("\(percentage)%")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white.opacity(0.85))
            }

            ZStack(alignment: .leading) {
                // Body outline
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.white.opacity(0.45), lineWidth: 1)
                    .frame(width: 24, height: 11)
                // Fill
                RoundedRectangle(cornerRadius: 2)
                    .fill(barColor)
                    .frame(width: max(2, CGFloat(percentage) / 100 * 20), height: 7)
                    .padding(.leading, 2)
                // Charging bolt overlay (sits on top of the fill)
                if isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 7, weight: .black))
                        .foregroundColor(.black)
                        .frame(width: 24, height: 11, alignment: .center)
                }
            }
            .frame(width: 24, height: 11)
            // The tiny "nub" on the right side
            .overlay(alignment: .trailing) {
                RoundedRectangle(cornerRadius: 0.5)
                    .fill(Color.white.opacity(0.45))
                    .frame(width: 2, height: 5)
                    .offset(x: 2)
            }
        }
    }
}

// MARK: - Progress bar (with live interpolation between polls)

/// Thin progress track for track playback. Reads `currentProgress(at:)` on the
/// media controller so the line advances smoothly between the 3-second polls.
/// Tinted with the album's accent color (Alcove signature).
struct ProgressBar: View {
    @ObservedObject var media: MediaController

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !media.isPlaying)) { timeline in
            let progress = media.currentProgress(at: timeline.date)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                        .frame(height: 3)
                    Capsule()
                        .fill(media.accentColor)
                        .frame(width: max(0, geo.size.width * progress), height: 3)
                }
                .frame(height: 3, alignment: .center)
            }
        }
        .frame(height: 3)
    }
}

/// Tiny monospaced time labels. Elapsed on the left, remaining on the right
/// (e.g. "1:37  -2:08") — Alcove-style.
struct ProgressTimeLabels: View {
    @ObservedObject var media: MediaController

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            let pos = media.currentPosition(at: timeline.date)
            let remaining = max(0, media.duration - pos)
            HStack {
                Text(Self.formatTime(pos))
                Spacer()
                Text("-" + Self.formatTime(remaining))
            }
            .font(.system(size: 9, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundColor(.white.opacity(0.45))
        }
    }

    static func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Control button (hover-highlighted circular button)

struct ControlButton: View {
    let symbol: String
    var size: CGFloat = 16
    var prominent: Bool = false
    let action: () -> Void

    @State private var hovering = false
    @State private var pressing = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: size + 16, height: size + 16)
                .background(
                    Circle()
                        .fill(Color.white.opacity(
                            pressing ? 0.22 : (hovering ? 0.14 : (prominent ? 0.08 : 0.0))
                        ))
                )
                .scaleEffect(pressing ? 0.92 : 1.0)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        // Press effect via simultaneous gesture so it doesn't eat the button tap.
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !pressing { withAnimation(.easeOut(duration: 0.08)) { pressing = true } }
                }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.15)) { pressing = false }
                }
        )
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}
