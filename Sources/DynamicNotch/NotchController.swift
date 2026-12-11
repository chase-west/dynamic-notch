import AppKit
import SwiftUI

/// Owns the NotchWindow and view model. Responsibilities:
///   - Pick the right screen at launch (notched screen preferred).
///   - Reposition on screen / wake / Space changes.
///   - Rebuild the window if the current screen disappears.
///   - Toggle the window's `ignoresMouseEvents` based on cursor position so
///     clicks outside the notch pass through to the apps below.
final class NotchController {
    private(set) var isVisible: Bool = true
    private(set) var window: NotchWindow?
    private let viewModel = NotchViewModel()

    private weak var currentScreen: NSScreen?

    /// Global mouse monitor that watches the cursor in screen coordinates and
    /// toggles `ignoresMouseEvents` so clicks outside the notch pass through.
    private var globalMouseMonitor: Any?
    /// Local monitor (fires only while our app is key — rare for an accessory
    /// app, but keeps the state correct if it happens).
    private var localMouseMonitor: Any?

    // MARK: - Lifecycle

    func activate() {
        buildWindowIfNeeded()
        startMouseTracking()
    }

    deinit {
        stopMouseTracking()
    }

    func show() {
        isVisible = true
        buildWindowIfNeeded()
        startMouseTracking()
    }

    func hide() {
        isVisible = false
        stopMouseTracking()
        window?.orderOut(nil)
        window = nil
        currentScreen = nil
    }

    func reposition(reason: String) {
        guard isVisible else { return }

        guard let screen = NotchScreen.preferredScreen() else {
            window?.orderOut(nil)
            window = nil
            currentScreen = nil
            return
        }

        if window == nil {
            buildWindowIfNeeded()
            return
        }

        let screenList = NSScreen.screens
        let stillPresent = currentScreen.map { screenList.contains($0) } ?? false
        if !stillPresent || currentScreen !== screen {
            rebuildWindow(on: screen)
        } else {
            window?.reposition(on: screen)
        }

        // Re-evaluate mouse state after any geometry change.
        updateMouseHandling()

        NSLog("[DynamicNotch] reposition (\(reason)) -> screen \(screen.localizedName)")
    }

    func refreshMedia() {
        viewModel.media.refresh()
    }

    /// Called by the app delegate when the screen wakes — fire the wake HUD.
    func showWakeHUD() {
        viewModel.showWakeHUD()
    }

    // MARK: - Window building

    private func buildWindowIfNeeded() {
        guard window == nil else { return }
        guard let screen = NotchScreen.preferredScreen() else { return }

        let hosting = NotchHostingView(viewModel: viewModel)
        let w = NotchWindow(hostingView: hosting)
        // Default: window passes all clicks through. We only capture clicks
        // when the mouse is physically over the notch.
        w.ignoresMouseEvents = true
        w.reposition(on: screen)
        w.orderFrontRegardless()
        self.window = w
        self.currentScreen = screen

        // Evaluate immediately in case the cursor is already over the notch.
        updateMouseHandling()
    }

    private func rebuildWindow(on screen: NSScreen) {
        window?.orderOut(nil)
        window = nil

        let hosting = NotchHostingView(viewModel: viewModel)
        let w = NotchWindow(hostingView: hosting)
        w.ignoresMouseEvents = true
        w.reposition(on: screen)
        w.orderFrontRegardless()
        self.window = w
        self.currentScreen = screen

        updateMouseHandling()
    }

    // MARK: - Click-through tracking

    private func startMouseTracking() {
        stopMouseTracking()

        let handler: (NSEvent) -> Void = { [weak self] _ in
            self?.updateMouseHandling()
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        ) { event in
            handler(event)
        }

        // Local monitor returns the event so it still reaches us.
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        ) { event in
            handler(event)
            return event
        }

        // Initial check.
        updateMouseHandling()
    }

    private func stopMouseTracking() {
        if let m = globalMouseMonitor {
            NSEvent.removeMonitor(m)
            globalMouseMonitor = nil
        }
        if let m = localMouseMonitor {
            NSEvent.removeMonitor(m)
            localMouseMonitor = nil
        }
    }

    /// Evaluate whether the cursor is currently inside the notch area and set
    /// `ignoresMouseEvents` accordingly.
    private func updateMouseHandling() {
        guard let window, isVisible else { return }

        let cursorPoint = NSEvent.mouseLocation  // already in screen coordinates
        let inside = notchContainsPointInScreenCoords(cursorPoint)

        // Toggle only when state changes; reduces redundant AppKit work.
        if window.ignoresMouseEvents != !inside {
            window.ignoresMouseEvents = !inside
        }
    }

    /// Whether the given point (in screen coords) is inside the current notch
    /// footprint. Uses the expanded size during/after hover so re-entering a
    /// collapsing notch still engages.
    private func notchContainsPointInScreenCoords(_ point: NSPoint) -> Bool {
        guard let screen = currentScreen ?? NotchScreen.preferredScreen() else { return false }

        // Only consider the screen the notch actually lives on.
        guard screen.frame.contains(point) else { return false }

        let size: CGSize
        if viewModel.hudMode != .none {
            size = NotchHostingView.hudSize
        } else if viewModel.hitTestExpanded {
            size = NotchHostingView.expandedSize
        } else {
            size = NotchHostingView.compactSize
        }

        let rect = NSRect(
            x: screen.frame.midX - size.width / 2,
            y: screen.frame.maxY - size.height,
            width: size.width,
            height: size.height
        )
        return rect.contains(point)
    }
}
