import SwiftUI

/// Compact state — horizontal island. Content sits in the strips on either
/// side of the hardware notch (where the full shape height is visible).
/// The invisible center overlaps the camera cutout.
struct CompactView: View {
    @ObservedObject var viewModel: NotchViewModel
    @ObservedObject var media: MediaController

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
        self.media = viewModel.media
    }

    /// Icon size — tuned so `padding + icon` = `(shape.width − hardwareNotch) / 2`,
    /// guaranteeing icons stay inside the hardware-notch-safe zone.
    /// Shape 260 wide, hardware notch ~200pt → each side strip is 30pt.
    /// Padding 12 + icon 18 = 30. Icon lands exactly at notch edge.
    private let iconSize: CGFloat = 18

    var body: some View {
        HStack(spacing: 0) {
            LeftIndicator(media: media, size: iconSize)
                .padding(.leading, 12)

            Spacer(minLength: 0)

            RightIndicator(media: media, size: iconSize)
                .padding(.trailing, 12)
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

// MARK: - Left indicator (album art)

private struct LeftIndicator: View {
    @ObservedObject var media: MediaController
    let size: CGFloat

    var body: some View {
        Group {
            if media.hasActiveMedia {
                if let art = media.artwork {
                    Image(nsImage: art)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(LinearGradient(
                            colors: [Color(white: 0.22), Color(white: 0.12)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .frame(width: size, height: size)
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.system(size: size * 0.5, weight: .bold))
                                .foregroundColor(.white.opacity(0.85))
                        )
                }
            } else {
                Color.clear.frame(width: size, height: size)
            }
        }
    }
}

// MARK: - Right indicator (accent-tinted playing bars)

private struct RightIndicator: View {
    @ObservedObject var media: MediaController
    let size: CGFloat

    var body: some View {
        Group {
            if media.hasActiveMedia {
                PlayingBars(
                    isPlaying: media.isPlaying,
                    maxBarHeight: size * 0.75,
                    barWidth: 2,
                    barSpacing: 2,
                    color: media.accentColor
                )
                .frame(width: 12, height: size)
            } else {
                Color.clear.frame(width: 12, height: size)
            }
        }
    }
}
