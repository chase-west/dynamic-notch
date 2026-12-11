import SwiftUI

/// Top-level view hosted inside the NSPanel. Renders the notch shape + its
/// contents, top-center aligned.
struct NotchView: View {
    @ObservedObject var viewModel: NotchViewModel

    // Compact is a horizontal "island" — just wide enough to fit the icons in
    // the strips beside the hardware notch, and sized so that those icons never
    // spill past the hardware-notch edge (where menu bar content can live).
    //
    // Width math: hardware notch is ~200pt centered. For an 18pt icon with
    // 12pt leading padding, the icon spans 12–30pt from the shape edge, so the
    // shape needs to be ≥ 200 + 2×30 = 260pt.
    //
    // Height: 32pt exactly matches the macOS menu bar height on notched Macs,
    // so the shape's bottom edge is flush with the menu bar bottom — no droop
    // into maximized windows.
    // Compact extends ~30pt on each side of the hardware notch so icons sit in
    // the side strips, where the full height is visible.
    private let compactSize = CGSize(width: 260, height: 32)
    private let expandedSize = CGSize(width: 460, height: 168)
    private let hudSize = CGSize(width: 340, height: 64)

    /// Shape size for the current state — compact, HUD, or duo expanded.
    private var currentSize: CGSize {
        if viewModel.hudMode != .none { return hudSize }
        return viewModel.isExpanded ? expandedSize : compactSize
    }

    private var currentBottomRadius: CGFloat {
        if viewModel.hudMode != .none { return 14 }
        return viewModel.isExpanded ? 26 : 12
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)

                ZStack(alignment: .top) {
                    // Pure sRGB #000 — force explicit color space so the renderer
                    // never applies wide-gamut brightening. This matches the physical
                    // hardware notch as closely as a rendered pixel can.
                    NotchShape(topRadius: 0, bottomRadius: currentBottomRadius)
                        .fill(Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 1))

                    Group {
                        if viewModel.isExpanded {
                            ExpandedView(viewModel: viewModel)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .transition(.asymmetric(
                                    insertion: .opacity.animation(.easeIn(duration: 0.18).delay(0.12)),
                                    removal: .opacity.animation(.easeOut(duration: 0.08))
                                ))
                        } else {
                            CompactView(viewModel: viewModel)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .transition(.asymmetric(
                                    insertion: .opacity.animation(.easeIn(duration: 0.15).delay(0.05)),
                                    removal: .opacity.animation(.easeOut(duration: 0.08))
                                ))
                        }
                    }
                    .allowsHitTesting(viewModel.isExpanded) // only expanded content is interactive
                    .clipShape(NotchShape(topRadius: 0, bottomRadius: currentBottomRadius))
                }
                // Shape animates between compact, HUD, and expanded sizes in one frame.
                .frame(width: currentSize.width, height: currentSize.height)
                .shadow(
                    color: .black.opacity(viewModel.isExpanded ? 0.45 : 0),
                    radius: 16, x: 0, y: 8
                )
                .onHover { hovering in
                    viewModel.setHovered(hovering)
                }

                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
    }
}
