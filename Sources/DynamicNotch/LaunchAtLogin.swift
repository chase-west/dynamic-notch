import Foundation
import ServiceManagement

/// Thin wrapper around SMAppService for launch-at-login.
/// Works for unsigned apps too (user may see a prompt on first register).
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func toggle() {
        if isEnabled { disable() } else { enable() }
    }

    static func enable() {
        do {
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("[DynamicNotch] LaunchAtLogin.enable failed: \(error)")
        }
    }

    static func disable() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("[DynamicNotch] LaunchAtLogin.disable failed: \(error)")
        }
    }
}
