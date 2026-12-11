import AppKit

enum NotchScreen {
    /// The best screen to host the notch on:
    /// 1. A screen that has a physical hardware notch (safeAreaInsets.top > 0).
    /// 2. Otherwise, the screen the menubar is on (NSScreen.main).
    /// 3. Otherwise, the first connected screen.
    static func preferredScreen() -> NSScreen? {
        if let notched = NSScreen.screens.first(where: { hasPhysicalNotch($0) }) {
            return notched
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    static func hasPhysicalNotch(_ screen: NSScreen) -> Bool {
        screen.safeAreaInsets.top > 0
    }

    /// Returns the approximate width of the hardware notch on a notched display.
    /// Sensible default of 200pt when no notch / unknown.
    static func notchWidth(_ screen: NSScreen) -> CGFloat {
        // On notched Macs: screen width minus auxiliary top areas on either side.
        // The auxiliaryTopLeftArea / auxiliaryTopRightArea report menubar regions
        // flanking the notch. If those are unavailable, fall back to a fixed value.
        let left = screen.auxiliaryTopLeftArea?.width ?? 0
        let right = screen.auxiliaryTopRightArea?.width ?? 0
        if left > 0 && right > 0 {
            let w = screen.frame.width - left - right
            // Sanity clamp — notch is ~200pt; don't believe anything wildly outside that.
            if w > 120 && w < 400 { return w }
        }
        return 200
    }
}
