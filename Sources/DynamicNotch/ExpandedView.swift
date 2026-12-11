import SwiftUI

/// Expanded state — Alcove-style "Duo Mode": music on the left, calendar on the right.
/// ┌──────────────────────────────────────────────────────────────┐
/// │ top strip: empty (hardware notch area on notched Macs)       │
/// │  ┌──┐  Title                  │   SUN                          │
/// │  │Art│  Artist                │    5                           │
/// │  └──┘                         │                                │
/// │    1:37 ═══════════  -2:08    │  ● Jace's Birthday            │
/// │        ⏮   ❚❚   ⏭             │  ● Trays'N'Stuff               │
/// │                               │  ● Run with Steve  12:00–13:00 │
/// └──────────────────────────────────────────────────────────────┘
struct ExpandedView: View {
    @ObservedObject var viewModel: NotchViewModel
    @ObservedObject var media: MediaController
    @ObservedObject var calendar: CalendarManager

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
        self.media = viewModel.media
        self.calendar = viewModel.calendar
    }

    var body: some View {
        VStack(spacing: 0) {
            // Strip matching the hardware notch height, kept empty on notched Macs.
            Color.clear.frame(height: 34)

            if viewModel.hudMode == .device, let dev = viewModel.deviceHUDPayload {
                DeviceHUD(device: dev)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            } else if viewModel.hudMode == .wake {
                WakeHUD(clock: viewModel.clock, calendar: calendar)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            } else {
                HStack(alignment: .top, spacing: 14) {
                    MusicColumn(media: media)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 1)
                        .padding(.vertical, 2)

                    CalendarColumn(calendar: calendar)
                        .frame(width: 220, alignment: .leading)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
                .frame(maxHeight: .infinity, alignment: .top)
                .transition(.opacity)
            }
        }
        .foregroundColor(.white)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: viewModel.hudMode)
    }
}

// MARK: - Wake HUD (lock-screen-style greeter)
//
// Slim, single-row layout so the whole widget fits inside the 30pt visible
// strip below the hardware notch (HUD shape is 340×64; the top 34pt is the
// hardware-notch area).

struct WakeHUD: View {
    @ObservedObject var clock: ClockModel
    @ObservedObject var calendar: CalendarManager

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(clock.time)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)

            Text(clock.date)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.5))

            Spacer(minLength: 4)

            if let event = calendar.nextEvent {
                Circle()
                    .fill(event.calendarColor)
                    .frame(width: 5, height: 5)
                Text(event.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(event.relativeStart())
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white.opacity(0.55))
            } else {
                Text("Welcome back")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 30)
    }
}

// MARK: - Device HUD (audio output change: AirPods, headphones, speaker…)
//
// Single-row layout so everything fits inside the 30pt visible strip below the
// hardware notch (HUD shape is 340×64; the top 34pt sits over the notch).

struct DeviceHUD: View {
    let device: DeviceMonitor.Device

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: device.transport.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 22)

            Text(device.name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            Text(device.transport.humanLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
        }
        .padding(.horizontal, 16)
        .frame(height: 30)
    }
}

// MARK: - Music column

struct MusicColumn: View {
    @ObservedObject var media: MediaController

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Row 1: art + text + waveform
            HStack(alignment: .top, spacing: 10) {
                AlbumArtwork(media: media, size: 54)

                VStack(alignment: .leading, spacing: 2) {
                    Text(media.hasActiveMedia ? media.title : "Nothing Playing")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Text(media.hasActiveMedia ? media.artist : "Start Spotify or Music")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.55))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Top-right waveform (Alcove signature)
                if media.hasActiveMedia {
                    PlayingBars(
                        isPlaying: media.isPlaying,
                        maxBarHeight: 14,
                        barWidth: 2,
                        barSpacing: 2,
                        color: media.accentColor
                    )
                    .frame(width: 18, height: 18)
                    .padding(.top, 2)
                }
            }

            // Row 2: progress + time labels
            TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
                let pos = media.currentPosition(at: timeline.date)
                let remaining = max(0, media.duration - pos)
                HStack(spacing: 8) {
                    Text(timeLabel(pos))
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.55))
                        .frame(width: 28, alignment: .leading)

                    ProgressBar(media: media)
                        .frame(maxWidth: .infinity)

                    Text("-" + timeLabel(remaining))
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.55))
                        .frame(width: 32, alignment: .trailing)
                }
            }
            .opacity(media.hasActiveMedia && media.duration > 0 ? 1 : 0.25)

            Spacer(minLength: 0)

            // Row 3: transport controls
            HStack(spacing: 22) {
                Spacer(minLength: 0)
                ControlButton(symbol: "backward.fill", size: 16) { media.previousTrack() }
                PlayPauseButton(media: media)
                ControlButton(symbol: "forward.fill", size: 16) { media.nextTrack() }
                Spacer(minLength: 0)
            }
            .opacity(media.hasActiveMedia ? 1.0 : 0.3)
            .allowsHitTesting(media.hasActiveMedia)
        }
    }

    private func timeLabel(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - Album artwork block

struct AlbumArtwork: View {
    @ObservedObject var media: MediaController
    let size: CGFloat

    var body: some View {
        Group {
            if let art = media.artwork {
                Image(nsImage: art)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.22, green: 0.18, blue: 0.34),
                        Color(red: 0.12, green: 0.12, blue: 0.22)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.35, weight: .semibold))
                        .foregroundColor(.white.opacity(0.8))
                )
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.4), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Calendar column (Duo Mode right side)

struct CalendarColumn: View {
    @ObservedObject var calendar: CalendarManager

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Large date header: "SUN" + "5"
            DateHeader()

            // Event pills stack
            if calendar.access == .granted {
                if calendar.upcomingEvents.isEmpty {
                    EmptyCalendar(text: "No upcoming events")
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(calendar.upcomingEvents.prefix(3), id: \.id) { event in
                            EventPill(event: event)
                        }
                    }
                }
            } else {
                EmptyCalendar(text: "Grant Calendar Access in\nSystem Settings")
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

struct DateHeader: View {
    @State private var now = Date()
    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()
    private let numberFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let date = timeline.date
            HStack(alignment: .top, spacing: 8) {
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: -6) {
                    Text(dayFormatter.string(from: date).uppercased())
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                    Text(numberFormatter.string(from: date))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
            }
            .padding(.bottom, 2)
        }
    }
}

struct EventPill: View {
    let event: CalendarManager.Event

    var body: some View {
        HStack(spacing: 7) {
            // Vertical tab + calendar color fill — styled like iOS live-activity lists
            RoundedRectangle(cornerRadius: 1.5)
                .fill(event.calendarColor)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 1) {
                Text(event.title.isEmpty ? "Event" : event.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if !event.isAllDay {
                    Text(timeRange(event))
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(event.calendarColor.opacity(0.18))
        )
    }

    private func timeRange(_ event: CalendarManager.Event) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "\(f.string(from: event.start))–\(f.string(from: event.end))"
    }
}

struct EmptyCalendar: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10))
            .foregroundColor(.white.opacity(0.45))
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .padding(.vertical, 4)
    }
}

// MARK: - Prominent play/pause button

struct PlayPauseButton: View {
    @ObservedObject var media: MediaController
    @State private var hovering = false
    @State private var pressing = false

    var body: some View {
        Button(action: { media.playPause() }) {
            Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(Color.white.opacity(pressing ? 0.22 : (hovering ? 0.14 : 0.08)))
                )
                .scaleEffect(pressing ? 0.92 : 1.0)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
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
