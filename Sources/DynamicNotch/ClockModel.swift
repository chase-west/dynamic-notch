import Foundation
import SwiftUI

final class ClockModel: ObservableObject {
    @Published var time: String = ""
    @Published var date: String = ""

    private var timer: Timer?
    private let timeFormatter: DateFormatter
    private let dateFormatter: DateFormatter

    init() {
        timeFormatter = DateFormatter()
        timeFormatter.locale = Locale.current
        timeFormatter.dateFormat = "h:mm"

        dateFormatter = DateFormatter()
        dateFormatter.locale = Locale.current
        dateFormatter.dateFormat = "EEE, MMM d"

        tick()
        // Tick every 10s — we're only showing minutes, but this keeps it aligned
        // reasonably close to the minute rollover without exact-second precision.
        let t = Timer(timeInterval: 10, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    deinit { timer?.invalidate() }

    private func tick() {
        let now = Date()
        let t = timeFormatter.string(from: now)
        let d = dateFormatter.string(from: now)
        if t != time { self.time = t }
        if d != date { self.date = d }
    }
}
