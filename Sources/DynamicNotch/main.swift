import Cocoa

// Single-instance guard
let bundleID = Bundle.main.bundleIdentifier ?? "com.chase.dynamicnotch"
let running = NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier == bundleID }
if running.count > 1 {
    // Activate the other instance and exit
    running.first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier })?
        .activate(options: [])
    exit(0)
}

let delegate = AppDelegate()
let app = NSApplication.shared
app.delegate = delegate
app.setActivationPolicy(.accessory)   // no Dock icon, no app switcher
app.run()
