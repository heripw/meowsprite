import Foundation
import EventKit

public struct CalendarUpcomingAlert: Equatable, Sendable {
    public let eventID: String
    public let title: String
    public let startDate: Date
    public let minutesRemaining: Int

    public init(eventID: String, title: String, startDate: Date, minutesRemaining: Int) {
        self.eventID = eventID
        self.title = title
        self.startDate = startDate
        self.minutesRemaining = minutesRemaining
    }
}

/// Reads Apple Calendar events (EventKit, opt-in) AND local built-in event reminders.
@MainActor
public final class CalendarService: ObservableObject {
    @Published public private(set) var authorizationStatus: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .event)
    @Published public private(set) var upcomingCalendarEvents: [CalendarUpcomingAlert] = []

    private let eventStore = EKEventStore()
    private var notifiedKeys: Set<String> = []

    public init() {
        refreshAuthorizationStatus()
    }

    public func refreshAuthorizationStatus() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
    }

    public var isAuthorizedForEventKit: Bool {
        if #available(macOS 14.0, *) {
            return authorizationStatus == .fullAccess
        } else {
            return authorizationStatus == .authorized
        }
    }

    public func requestCalendarPermission() async -> Bool {
        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            refreshAuthorizationStatus()
            return granted
        } catch {
            refreshAuthorizationStatus()
            return false
        }
    }

    /// Evaluates both local reminders and (if authorized & enabled) Apple Calendar events.
    public func checkDueEvents(settings: AppSettings, now: Date = Date()) -> [SpeechBubblePayload] {
        guard settings.calendarAlertsEnabled else { return [] }
        var bubbles: [SpeechBubblePayload] = []
        let lang = settings.language

        // 1. Built-in local events (always available, zero permissions needed)
        let dueLocal = Self.filterDueLocalEvents(
            events: settings.localEvents,
            now: now,
            alreadyNotified: &notifiedKeys
        )
        for alert in dueLocal {
            bubbles.append(Self.makeBubble(for: alert, language: lang, now: now))
        }

        // 2. Apple Calendar via EventKit (only when user explicitly enabled & authorized)
        if settings.calendarUseEventKit && isAuthorizedForEventKit {
            let leadSeconds = TimeInterval(max(1, settings.calendarMinutesBefore) * 60)
            let windowEnd = now.addingTimeInterval(leadSeconds + 60)
            let predicate = eventStore.predicateForEvents(withStart: now, end: windowEnd, calendars: nil)
            let events = eventStore.events(matching: predicate).filter { !$0.isAllDay }

            var summaryList: [CalendarUpcomingAlert] = []
            for event in events {
                let mins = max(0, Int(ceil(event.startDate.timeIntervalSince(now) / 60.0)))
                let key = "ek-\(event.eventIdentifier ?? event.title ?? "evt")-\(Int(event.startDate.timeIntervalSince1970))"
                let alert = CalendarUpcomingAlert(
                    eventID: key,
                    title: event.title ?? "Meeting",
                    startDate: event.startDate,
                    minutesRemaining: mins
                )
                summaryList.append(alert)
                if mins <= settings.calendarMinutesBefore && !notifiedKeys.contains(key) {
                    notifiedKeys.insert(key)
                    bubbles.append(Self.makeBubble(for: alert, language: lang, now: now))
                }
            }
            upcomingCalendarEvents = summaryList
        }

        return bubbles
    }

    public static func filterDueLocalEvents(
        events: [LocalEventItem],
        now: Date,
        alreadyNotified: inout Set<String>
    ) -> [CalendarUpcomingAlert] {
        var result: [CalendarUpcomingAlert] = []
        for event in events {
            let delta = event.startDate.timeIntervalSince(now)
            let lead = TimeInterval(event.alertMinutesBefore * 60)
            guard delta >= -30 && delta <= lead else { continue }
            let key = "local-\(event.id.uuidString)-\(Int(event.startDate.timeIntervalSince1970))"
            guard !alreadyNotified.contains(key) else { continue }
            alreadyNotified.insert(key)
            let mins = max(0, Int(ceil(delta / 60.0)))
            result.append(CalendarUpcomingAlert(
                eventID: key,
                title: event.title,
                startDate: event.startDate,
                minutesRemaining: mins
            ))
        }
        return result
    }

    public static func makeBubble(for alert: CalendarUpcomingAlert, language: AppLanguage, now: Date) -> SpeechBubblePayload {
        let msg: String
        if alert.minutesRemaining <= 0 {
            msg = language == .indonesian
                ? "\(alert.title) dimulai sekarang! Meow~"
                : "\(alert.title) is starting now! Meow~"
        } else {
            msg = language == .indonesian
                ? "\(alert.title) dalam \(alert.minutesRemaining) menit lagi!"
                : "\(alert.title) starts in \(alert.minutesRemaining) min!"
        }
        return SpeechBubblePayload(
            category: .calendar,
            title: LocalizationProvider.text("notif.calendar.title", language: language),
            message: msg,
            animationState: .calendarAlert,
            createdAt: now,
            durationSeconds: 15.0,
            canSnooze: true,
            snoozeMinutes: 5
        )
    }
}
