import Foundation
import IOKit.ps

final class BatteryMonitor: ObservableObject {

    @Published var percentage: Int = 100
    @Published var isCharging: Bool = false
    @Published var isPluggedIn: Bool = false
    @Published var isAvailable: Bool = false   // false on Mac mini / Mac Studio / iMac

    private var timer: Timer?

    init() {
        update()
        let t = Timer(timeInterval: 15, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    deinit { timer?.invalidate() }

    func update() {
        // Both IOPS functions return implicitly-unwrapped Unmanaged<…>!.
        // Wrap with optional chaining in case the SDK ever returns nil.
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return }
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue()
                as? [AnyObject] else { return }

        var foundBattery = false

        for src in sources {
            // CFTypeRef is typealiased to AnyObject, so `src` is accepted directly.
            guard let desc = IOPSGetPowerSourceDescription(snapshot, src)?.takeUnretainedValue()
                    as? [String: Any] else { continue }

            if let type = desc[kIOPSTypeKey] as? String, type == kIOPSInternalBatteryType {
                foundBattery = true
                if let capacity = desc[kIOPSCurrentCapacityKey] as? Int,
                   let maxCap = desc[kIOPSMaxCapacityKey] as? Int, maxCap > 0 {
                    self.percentage = Int(round(Double(capacity) / Double(maxCap) * 100.0))
                }
                if let state = desc[kIOPSPowerSourceStateKey] as? String {
                    self.isPluggedIn = (state == kIOPSACPowerValue)
                }
                if let charging = desc[kIOPSIsChargingKey] as? Bool {
                    self.isCharging = charging
                }
            }
        }

        self.isAvailable = foundBattery
    }
}
