import SwiftUI
import Combine

/// Top-level view model. Owns the domain models and the animation/hit-test state.
final class NotchViewModel: ObservableObject {

    // Animation state (drives SwiftUI).
    @Published var isExpanded: Bool = false

    // Mirror of isExpanded with asymmetric timing, used by the hosting view for
    // hit-testing. Rises instantly with isExpanded, falls with a delay so the
    // user can re-enter during collapse and re-trigger expansion.
    @Published private(set) var hitTestExpanded: Bool = false

    // Domain models (referenced separately by views that only need them).
    let media: MediaController
    let battery: BatteryMonitor
    let clock: ClockModel
    let calendar: CalendarManager
    let device: DeviceMonitor

    /// HUD live-activity state. Different event types get different visuals.
    /// Takes precedence over hover-driven expansion.
    @Published var hudMode: HudMode = .none

    /// Snapshot of data for the currently-showing HUD, so a HUD keeps rendering
    /// its intended content even as underlying models change.
    @Published var deviceHUDPayload: DeviceMonitor.Device?

    enum HudMode: Equatable {
        case none
        case device   // AirPods / headphones / speaker connected
        case wake     // lock-screen-style greeter on screen wake
    }

    private var hitTestCollapseWorkItem: DispatchWorkItem?
    private var hudDismissWorkItem: DispatchWorkItem?

    init() {
        self.media = MediaController()
        self.battery = BatteryMonitor()
        self.clock = ClockModel()
        self.calendar = CalendarManager()
        self.device = DeviceMonitor()

        self.device.onDeviceChanged = { [weak self] dev in
            self?.showDeviceHUD(dev)
        }
    }

    // MARK: - HUD

    func showDeviceHUD(_ device: DeviceMonitor.Device) {
        deviceHUDPayload = device
        showHUD(.device, duration: 2.2)
    }

    func showWakeHUD() {
        showHUD(.wake, duration: 3.0)
    }

    private func showHUD(_ mode: HudMode, duration: TimeInterval) {
        // Cancel any pending dismiss.
        hudDismissWorkItem?.cancel()

        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            hudMode = mode
            isExpanded = true
            hitTestExpanded = true
        }

        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                self.hudMode = .none
                self.isExpanded = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
                guard let self, !self.isExpanded else { return }
                self.hitTestExpanded = false
            }
        }
        hudDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    /// Call from SwiftUI .onHover. Handles expand/collapse with hit-test hysteresis.
    func setHovered(_ hovered: Bool) {
        // Cancel any pending hit-test collapse.
        hitTestCollapseWorkItem?.cancel()
        hitTestCollapseWorkItem = nil

        if hovered {
            // Enter: enlarge hit area first, then animate expansion.
            self.hitTestExpanded = true
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78, blendDuration: 0.2)) {
                self.isExpanded = true
            }
        } else {
            // Exit: animate collapse immediately, but keep hit area expanded for a
            // short grace period so re-entering during the animation still works.
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78, blendDuration: 0.2)) {
                self.isExpanded = false
            }
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                // Only shrink hit area if we're still collapsed.
                if !self.isExpanded {
                    self.hitTestExpanded = false
                }
            }
            hitTestCollapseWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: work)
        }
    }
}
