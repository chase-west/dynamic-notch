import Foundation
import EventKit
import SwiftUI

/// Fetches the user's next upcoming calendar event. Handles permission across
/// the macOS 13 (`requestAccess(to:)`) and macOS 14+ (`requestFullAccessToEvents`)
/// APIs transparently.
///
/// The controller polls every 60s (cheap against EventKit) and refreshes on
/// EKEventStore's `.EKEventStoreChanged` notification so new events show
/// up without waiting for the poll.
final class CalendarManager: ObservableObject {

    enum Access {
        case unknown
        case granted
        case denied
    }

    @Published var nextEvent: Event?
    /// A small window of upcoming events for the Duo Mode calendar widget.
    @Published var upcomingEvents: [Event] = []
    @Published var access: Access = .unknown

    /// Plain value type so we don't leak EventKit into the view layer and we
    /// can diff cleanly in SwiftUI.
    struct Event: Equatable {
        var id: String
        var title: String
        var start: Date
        var end: Date
        var calendarColor: Color
        var isAllDay: Bool
    }

    private let store = EKEventStore()
    private var timer: Timer?
    private var changeObserver: NSObjectProtocol?

    init() {
        evaluateAccessStatus()
        requestAccessIfNeeded()
        startPolling()

        changeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refresh()
        }
    }

    deinit {
        timer?.invalidate()
        if let token = changeObserver { NotificationCenter.default.removeObserver(token) }
    }

    // MARK: - Access

    private func evaluateAccessStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) {
            switch status {
            case .fullAccess, .authorized:
                access = .granted
            case .denied, .restricted:
                access = .denied
            case .notDetermined, .writeOnly:
                access = .unknown
            @unknown default:
                access = .unknown
            }
        } else {
            switch status {
            case .authorized:
                access = .granted
            case .denied, .restricted:
                access = .denied
            case .notDetermined:
                access = .unknown
            @unknown default:
                access = .unknown
            }
        }
    }

    private func requestAccessIfNeeded() {
        guard access == .unknown else { refresh(); return }

        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents { [weak self] granted, _ in
                DispatchQueue.main.async {
                    self?.access = granted ? .granted : .denied
                    self?.refresh()
                }
            }
        } else {
            store.requestAccess(to: .event) { [weak self] granted, _ in
                DispatchQueue.main.async {
                    self?.access = granted ? .granted : .denied
                    self?.refresh()
                }
            }
        }
    }

    // MARK: - Polling

    private func startPolling() {
        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        refresh()
    }

    func refresh() {
        guard access == .granted else {
            DispatchQueue.main.async {
                self.nextEvent = nil
                self.upcomingEvents = []
            }
            return
        }

        let now = Date()
        let end = Calendar.current.date(byAdding: .day, value: 2, to: now) ?? now
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let ekEvents = self.store.events(matching: predicate)
                // Keep all-day events too — they make up the "birthdays" row look
                .filter { $0.endDate > now }
                .sorted { $0.startDate < $1.startDate }

            let events = ekEvents.prefix(3).map { ek in
                Event(
                    id: ek.eventIdentifier ?? UUID().uuidString,
                    title: ek.title ?? "",
                    start: ek.startDate,
                    end: ek.endDate,
                    calendarColor: Self.swiftUIColor(ek.calendar?.cgColor),
                    isAllDay: ek.isAllDay
                )
            }

            DispatchQueue.main.async {
                if self.upcomingEvents != Array(events) {
                    self.upcomingEvents = Array(events)
                }
                let first = events.first
                if self.nextEvent != first {
                    self.nextEvent = first
                }
            }
        }
    }

    // MARK: - Helpers

    private static func swiftUIColor(_ cg: CGColor?) -> Color {
        guard let cg, let ns = NSColor(cgColor: cg) else {
            return Color(red: 0.45, green: 0.78, blue: 1.0) // iOS-ish blue
        }
        return Color(nsColor: ns)
    }
}

// MARK: - Human-readable "starts in …" formatting

extension CalendarManager.Event {
    /// "Now", "in 12m", "in 2h 3m", or "Tomorrow 9:30".
    func relativeStart(from date: Date = Date()) -> String {
        let diff = start.timeIntervalSince(date)
        if diff <= 0 && date <= end {
            return "Now"
        }
        let mins = Int(diff / 60)
        if mins < 60 {
            return "in \(mins)m"
        }
        if mins < 60 * 8 {
            let h = mins / 60
            let m = mins % 60
            return m == 0 ? "in \(h)h" : "in \(h)h \(m)m"
        }
        // Tomorrow / later today
        let f = DateFormatter()
        let isTomorrow = Calendar.current.isDateInTomorrow(start)
        if isTomorrow {
            f.dateFormat = "h:mm"
            return "Tomorrow \(f.string(from: start))"
        }
        f.dateFormat = "EEE h:mm"
        return f.string(from: start)
    }
}
