import AppKit
import SwiftUI

/// Hosts the SwiftUI notch view inside the NSPanel. Does not override hitTest —
/// click-through is handled by NotchController toggling `ignoresMouseEvents` on
/// the window based on cursor position. Returning nil from hitTest would just
/// drop clicks (not forward them to underlying windows), which is the wrong
/// tool for transparent pass-through.
final class NotchHostingView: NSView {

    private let viewModel: NotchViewModel
    private let hostingView: NSView

    /// Visual sizes. Must stay in sync with NotchView's compact/expanded sizes;
    /// NotchController reads these to compute the notch hit-region in screen
    /// coordinates.
    static let compactSize = CGSize(width: 260, height: 32)
    static let expandedSize = CGSize(width: 460, height: 168)
    /// Slim live-activity size for HUDs (device connect, wake greeter, etc.).
    /// Matches the hardware-notch height (32pt) + a 32pt visible strip below it.
    static let hudSize = CGSize(width: 340, height: 64)

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
        let root = NotchView(viewModel: viewModel)
        self.hostingView = NSHostingView(rootView: root)
        super.init(frame: .zero)
        self.wantsLayer = true
        self.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.autoresizingMask = [.width, .height]
        addSubview(hostingView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func layout() {
        super.layout()
        hostingView.frame = bounds
    }

    // MARK: - Trackpad swipe gestures
    //
    // When the notch is expanded (user is interacting), two-finger trackpad
    // swipes trigger music actions:
    //   • horizontal fling → previous / next track
    //   • vertical fling   → volume down / up
    //
    // We accumulate scroll deltas and trigger on threshold so it feels like a
    // deliberate gesture, not a jittery swipe.

    // Swipe gesture state. Higher threshold + longer cooldown so a single flick
    // produces a single action. Only horizontal swipes do anything (prev/next).
    private var scrollAccumX: CGFloat = 0
    private var scrollSessionActive = false
    private var lastScrollAction: Date = .distantPast
    private let scrollThreshold: CGFloat = 160
    private let scrollCooldown: TimeInterval = 0.9

    override func scrollWheel(with event: NSEvent) {
        guard viewModel.isExpanded else {
            super.scrollWheel(with: event)
            return
        }

        // Track phase — reset on gesture begin, lock action per gesture.
        switch event.phase {
        case .began:
            scrollAccumX = 0
            scrollSessionActive = true
        case .ended, .cancelled:
            scrollSessionActive = false
        default:
            break
        }

        guard Date().timeIntervalSince(lastScrollAction) >= scrollCooldown else { return }

        scrollAccumX += event.scrollingDeltaX
        // Require dominant horizontal motion and enough accumulated distance.
        if abs(scrollAccumX) > scrollThreshold,
           abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) * 1.3 {
            if scrollAccumX > 0 {
                viewModel.media.previousTrack()
            } else {
                viewModel.media.nextTrack()
            }
            lastScrollAction = Date()
            scrollAccumX = 0
        }
    }

    // MARK: - Right-click context menu (ensures "Quit" is always reachable)

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()

        let toggleExpand = NSMenuItem(
            title: viewModel.isExpanded ? "Collapse" : "Expand",
            action: #selector(toggleExpandAction(_:)),
            keyEquivalent: ""
        )
        toggleExpand.target = self
        menu.addItem(toggleExpand)

        let refresh = NSMenuItem(
            title: "Refresh Now Playing",
            action: #selector(refreshAction(_:)),
            keyEquivalent: ""
        )
        refresh.target = self
        menu.addItem(refresh)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit Dynamic Notch",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quit)

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func toggleExpandAction(_ sender: NSMenuItem) {
        viewModel.setHovered(!viewModel.isExpanded)
    }

    @objc private func refreshAction(_ sender: NSMenuItem) {
        viewModel.media.refresh()
    }
}
