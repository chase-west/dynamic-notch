import Cocoa
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var notchController: NotchController!
    private var statusItem: NSStatusItem!
    private var observers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        notchController = NotchController()
        notchController.activate()
        setupStatusBar()
        observeEnvironment()

        // Auto-enable launch-at-login on first run (user requested "auto starts when my mac runs")
        let key = "DN.hasRegisteredLaunch"
        if !UserDefaults.standard.bool(forKey: key) {
            LaunchAtLogin.enable()
            UserDefaults.standard.set(true, forKey: key)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    // MARK: - Menu bar

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            // A clear, findable waveform icon so the user can always locate
            // the app in the menu bar.
            let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            button.image = NSImage(systemSymbolName: "waveform",
                                   accessibilityDescription: "Dynamic Notch")?
                .withSymbolConfiguration(config)
            button.image?.isTemplate = true
            button.toolTip = "Dynamic Notch — right-click the notch itself to quit"
        }

        let menu = NSMenu()

        let header = NSMenuItem(title: "Dynamic Notch", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        let toggleLaunch = NSMenuItem(title: "Launch at Login",
                                      action: #selector(toggleLaunchAtLogin(_:)),
                                      keyEquivalent: "")
        toggleLaunch.target = self
        toggleLaunch.state = LaunchAtLogin.isEnabled ? .on : .off
        menu.addItem(toggleLaunch)

        let showHide = NSMenuItem(title: "Hide Notch",
                                  action: #selector(toggleNotchVisibility(_:)),
                                  keyEquivalent: "")
        showHide.target = self
        menu.addItem(showHide)

        let refresh = NSMenuItem(title: "Refresh Now Playing",
                                 action: #selector(refreshNowPlaying),
                                 keyEquivalent: "")
        refresh.target = self
        menu.addItem(refresh)

        menu.addItem(.separator())

        let hint = NSMenuItem(title: "Tip: right-click the notch to quit", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)

        let quit = NSMenuItem(title: "Quit Dynamic Notch",
                              action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        menu.addItem(quit)

        statusItem.menu = menu
    }

    // MARK: - Environment observers

    private func observeEnvironment() {
        let nc = NotificationCenter.default

        // Display reconfiguration (plug/unplug, resolution change, arrangement change)
        observers.append(nc.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.notchController.reposition(reason: "screen-change")
        })

        // Wake from sleep — NSWorkspace posts these
        let wsnc = NSWorkspace.shared.notificationCenter
        observers.append(wsnc.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.notchController.reposition(reason: "wake")
        })
        observers.append(wsnc.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.notchController.reposition(reason: "screens-wake")
            // Brief "lock-screen" style greeter when the display comes back.
            self?.notchController.showWakeHUD()
        })
        // Active Space change
        observers.append(wsnc.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.notchController.reposition(reason: "space-change")
        })
    }

    // MARK: - Menu actions

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        LaunchAtLogin.toggle()
        sender.state = LaunchAtLogin.isEnabled ? .on : .off
    }

    @objc private func toggleNotchVisibility(_ sender: NSMenuItem) {
        if notchController.isVisible {
            notchController.hide()
            sender.title = "Show Notch"
        } else {
            notchController.show()
            sender.title = "Hide Notch"
        }
    }

    @objc private func refreshNowPlaying() {
        notchController.refreshMedia()
    }
}
