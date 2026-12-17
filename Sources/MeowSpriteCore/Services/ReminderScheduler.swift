import Foundation

public struct SnoozedBubbleItem: Equatable, Sendable {
    public let payload: SpeechBubblePayload
    public let fireAt: Date
}

public struct QuickTimerState: Equatable, Sendable {
    public var label: String
    public var remainingSeconds: Int
    public var isActive: Bool

    public var formattedRemaining: String {
        let s = max(0, remainingSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

/// Evaluates Hydration, Stretch, 20-20-20 Eye-Rest, Sleep Wind-Down, Alarms, Quick Timer, Daily Quotes, and Snoozes.
public final class ReminderScheduler {
    private var hydrationElapsed: TimeInterval = 0
    private var stretchElapsed: TimeInterval = 0
    private var eyeRestElapsed: TimeInterval = 0

    private var lastSleepAlertDayKey: String = ""
    private var lastQuoteAlertDayKey: String = ""
    private var triggeredAlarmMinuteKeys: Set<String> = []
    private var snoozedQueue: [SnoozedBubbleItem] = []

    public private(set) var quickTimer = QuickTimerState(label: "", remainingSeconds: 0, isActive: false)

    public init() {}

    public func resetIntervals() {
        hydrationElapsed = 0
        stretchElapsed = 0
        eyeRestElapsed = 0
    }

    public func startQuickTimer(minutes: Int, label: String) {
        quickTimer = QuickTimerState(
            label: label.isEmpty ? "Quick Timer" : label,
            remainingSeconds: max(1, minutes) * 60,
            isActive: true
        )
    }

    public func cancelQuickTimer() {
        quickTimer = QuickTimerState(label: "", remainingSeconds: 0, isActive: false)
    }

    public func snooze(_ payload: SpeechBubblePayload, minutes: Int? = nil, now: Date = Date()) {
        let delayMinutes = max(1, minutes ?? payload.snoozeMinutes)
        let fireAt = now.addingTimeInterval(TimeInterval(delayMinutes * 60))
        snoozedQueue.append(SnoozedBubbleItem(payload: payload, fireAt: fireAt))
    }

    public var pendingSnoozeCount: Int { snoozedQueue.count }

    /// Evaluates 1 tick of all scheduled reminders and returns any due speech bubbles.
    public func evaluate(
        deltaSeconds: TimeInterval,
        now: Date,
        settings: AppSettings,
        calendar: Calendar = .current
    ) -> [SpeechBubblePayload] {
        var emitted: [SpeechBubblePayload] = []
        let lang = settings.language

        // 1. Snoozed items ready to re-deliver
        var stillPending: [SnoozedBubbleItem] = []
        for item in snoozedQueue {
            if now >= item.fireAt {
                emitted.append(SpeechBubblePayload(
                    category: item.payload.category,
                    title: item.payload.title,
                    message: item.payload.message,
                    animationState: item.payload.animationState,
                    createdAt: now,
                    durationSeconds: item.payload.durationSeconds,
                    canSnooze: item.payload.canSnooze,
                    snoozeMinutes: item.payload.snoozeMinutes
                ))
            } else {
                stillPending.append(item)
            }
        }
        snoozedQueue = stillPending

        // 2. Quick countdown timer
        if quickTimer.isActive {
            quickTimer.remainingSeconds -= Int(round(deltaSeconds))
            if quickTimer.remainingSeconds <= 0 {
                let doneLabel = quickTimer.label
                cancelQuickTimer()
                emitted.append(SpeechBubblePayload(
                    category: .alarm,
                    title: LocalizationProvider.text("notif.alarm.title", language: lang),
                    message: "⏱️ \(doneLabel) — " + (lang == .indonesian ? "Waktu habis! Meow~" : "Time is up! Meow~"),
                    animationState: .celebrateConfetti,
                    createdAt: now,
                    durationSeconds: 14.0,
                    canSnooze: true,
                    snoozeMinutes: 5
                ))
            }
        }

        // 3. Hydration reminder
        if settings.hydrationEnabled {
            hydrationElapsed += deltaSeconds
            let limit = TimeInterval(max(1, settings.hydrationIntervalMinutes) * 60)
            if hydrationElapsed >= limit {
                hydrationElapsed = 0
                emitted.append(SpeechBubblePayload(
                    category: .hydration,
                    title: LocalizationProvider.text("notif.hydration.title", language: lang),
                    message: LocalizationProvider.text("notif.hydration.body", language: lang),
                    animationState: .hydrateDrink,
                    createdAt: now,
                    durationSeconds: 12.0,
                    canSnooze: true,
                    snoozeMinutes: 10
                ))
            }
        } else {
            hydrationElapsed = 0
        }

        // 4. Stretch reminder
        if settings.stretchEnabled {
            stretchElapsed += deltaSeconds
            let limit = TimeInterval(max(1, settings.stretchIntervalMinutes) * 60)
            if stretchElapsed >= limit {
                stretchElapsed = 0
                emitted.append(SpeechBubblePayload(
                    category: .stretch,
                    title: LocalizationProvider.text("notif.stretch.title", language: lang),
                    message: LocalizationProvider.text("notif.stretch.body", language: lang),
                    animationState: .stretchExercise,
                    createdAt: now,
                    durationSeconds: 12.0,
                    canSnooze: true,
                    snoozeMinutes: 10
                ))
            }
        } else {
            stretchElapsed = 0
        }

        // 5. 20-20-20 Eye-Rest reminder
        if settings.eyeRestEnabled {
            eyeRestElapsed += deltaSeconds
            let limit = TimeInterval(max(1, settings.eyeRestIntervalMinutes) * 60)
            if eyeRestElapsed >= limit {
                eyeRestElapsed = 0
                emitted.append(SpeechBubblePayload(
                    category: .eyeRest,
                    title: LocalizationProvider.text("notif.eyerest.title", language: lang),
                    message: LocalizationProvider.text("notif.eyerest.body", language: lang),
                    animationState: .stretchExercise,
                    createdAt: now,
                    durationSeconds: 12.0,
                    canSnooze: true,
                    snoozeMinutes: 5
                ))
            }
        } else {
            eyeRestElapsed = 0
        }

        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: now)
        let dayKey = "\(comps.year ?? 0)-\(comps.month ?? 0)-\(comps.day ?? 0)"
        let hour = comps.hour ?? 0
        let minute = comps.minute ?? 0
        let weekday = comps.weekday ?? 1

        // 6. Sleep Wind-Down once per evening
        if settings.sleepReminderEnabled,
           hour == settings.sleepHour,
           minute == settings.sleepMinute,
           lastSleepAlertDayKey != dayKey {
            lastSleepAlertDayKey = dayKey
            emitted.append(SpeechBubblePayload(
                category: .sleep,
                title: LocalizationProvider.text("notif.sleep.title", language: lang),
                message: LocalizationProvider.text("notif.sleep.body", language: lang),
                animationState: .yawnAndCurl,
                createdAt: now,
                durationSeconds: 15.0,
                canSnooze: true,
                snoozeMinutes: 15
            ))
        }

        // 7. Daily Quote once per day at configured time
        if settings.dailyQuoteEnabled,
           hour == settings.dailyQuoteHour,
           minute == settings.dailyQuoteMinute,
           lastQuoteAlertDayKey != dayKey {
            lastQuoteAlertDayKey = dayKey
            let quote = LocalizationProvider.randomQuote(language: lang)
            emitted.append(SpeechBubblePayload(
                category: .dailyQuote,
                title: LocalizationProvider.text("notif.quote.title", language: lang),
                message: quote,
                animationState: .quoteBubble,
                createdAt: now,
                durationSeconds: 14.0,
                canSnooze: false
            ))
        }

        // 8. Custom Alarms
        for alarm in settings.alarms where alarm.isEnabled {
            guard alarm.hour == hour && alarm.minute == minute else { continue }
            let dayMatches = alarm.repeatWeekdays.isEmpty || alarm.repeatWeekdays.contains(weekday)
            guard dayMatches else { continue }
            let minuteKey = "\(alarm.id.uuidString)-\(dayKey)-\(hour):\(minute)"
            guard !triggeredAlarmMinuteKeys.contains(minuteKey) else { continue }
            triggeredAlarmMinuteKeys.insert(minuteKey)

            emitted.append(SpeechBubblePayload(
                category: .alarm,
                title: LocalizationProvider.text("notif.alarm.title", language: lang),
                message: "⏰ \(alarm.formattedTime) — \(alarm.label)",
                animationState: .celebrateConfetti,
                createdAt: now,
                durationSeconds: 16.0,
                canSnooze: true,
                snoozeMinutes: 5
            ))
        }

        return emitted
    }
}
