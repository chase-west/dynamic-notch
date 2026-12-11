import AppKit
import SwiftUI

/// Borderless, transparent NSPanel that sits over the notch.
/// Stays above menu bar, visible on all Spaces, and floats above fullscreen apps.
final class NotchWindow: NSPanel {

    /// The window is always this large. The notch shape inside grows/shrinks within it.
    /// Keeping the window size constant makes hover + animations smoother than resizing
    /// the NSWindow itself.
    static let windowSize = CGSize(width: 720, height: 260)

    init(hostingView: NSView) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.windowSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.isMovableByWindowBackground = false
        self.isReleasedWhenClosed = false
        self.hidesOnDeactivate = false
        self.acceptsMouseMovedEvents = true
        self.ignoresMouseEvents = false

        // Sit above the menu bar; statusBar + 1 is above menu bar items themselves.
        // Using CGShieldingWindowLevel is too high (above login screen).
        self.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1)

        // Visible on all Spaces, floats above fullscreen apps, doesn't appear in cmd-tab/Expose.
        self.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        hostingView.frame = NSRect(origin: .zero, size: Self.windowSize)
        hostingView.autoresizingMask = [.width, .height]
        self.contentView = hostingView
    }

    // Prevent the panel from ever becoming key/main so it can't steal focus.
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Position the window at the top-center of the given screen, with its top edge
    /// flush against the screen's top edge (covering the physical notch).
    func reposition(on screen: NSScreen) {
        let sf = screen.frame
        let origin = NSPoint(
            x: sf.midX - Self.windowSize.width / 2,
            y: sf.maxY - Self.windowSize.height
        )
        setFrame(NSRect(origin: origin, size: Self.windowSize), display: true)
    }
}
