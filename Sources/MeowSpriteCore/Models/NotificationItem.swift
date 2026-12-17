import Foundation

public enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case indonesian = "id"
    case english = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .indonesian: return "Bahasa Indonesia"
        case .english: return "English"
        }
    }
}

public enum NotificationCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case pomodoro
    case hydration
    case stretch
    case eyeRest
    case sleep
    case weather
    case systemCPU
    case systemBattery
    case calendar
    case alarm
    case dailyQuote
    case pokeVisit
    case catReaction

    public var id: String { rawValue }

    public var isUrgent: Bool {
        switch self {
        case .pomodoro, .systemCPU, .systemBattery, .calendar, .alarm, .pokeVisit:
            return true
        default:
            return false
        }
    }

    public var iconEmoji: String {
        switch self {
        case .pomodoro: return "⏱️"
        case .hydration: return "💧"
        case .stretch: return "🧘"
        case .eyeRest: return "👀"
        case .sleep: return "🌙"
        case .weather: return "🌤️"
        case .systemCPU: return "🔥"
        case .systemBattery: return "🔋"
        case .calendar: return "📅"
        case .alarm: return "⏰"
        case .dailyQuote: return "✨"
        case .pokeVisit: return "🐾"
        case .catReaction: return "🐱"
        }
    }
}

public struct SpeechBubblePayload: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let category: NotificationCategory
    public let title: String
    public let message: String
    public let animationState: CatAnimationState
    public let createdAt: Date
    public let durationSeconds: TimeInterval
    public let canSnooze: Bool
    public let snoozeMinutes: Int

    public init(
        id: UUID = UUID(),
        category: NotificationCategory,
        title: String,
        message: String,
        animationState: CatAnimationState,
        createdAt: Date = Date(),
        durationSeconds: TimeInterval = 12.0,
        canSnooze: Bool = true,
        snoozeMinutes: Int = 5
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.message = message
        self.animationState = animationState
        self.createdAt = createdAt
        self.durationSeconds = durationSeconds
        self.canSnooze = canSnooze
        self.snoozeMinutes = snoozeMinutes
    }
}

public struct AlarmItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var hour: Int
    public var minute: Int
    public var label: String
    public var isEnabled: Bool
    /// 1 = Sunday ... 7 = Saturday (Calendar.current weekday). Empty = one-shot alarm.
    public var repeatWeekdays: Set<Int>

    public init(
        id: UUID = UUID(),
        hour: Int,
        minute: Int,
        label: String,
        isEnabled: Bool = true,
        repeatWeekdays: Set<Int> = []
    ) {
        self.id = id
        self.hour = max(0, min(23, hour))
        self.minute = max(0, min(59, minute))
        self.label = label
        self.isEnabled = isEnabled
        self.repeatWeekdays = repeatWeekdays
    }

    public var formattedTime: String {
        String(format: "%02d:%02d", hour, minute)
    }
}

public struct LocalEventItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var startDate: Date
    public var alertMinutesBefore: Int

    public init(
        id: UUID = UUID(),
        title: String,
        startDate: Date,
        alertMinutesBefore: Int = 10
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.alertMinutesBefore = max(0, alertMinutesBefore)
    }
}
