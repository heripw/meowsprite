import Foundation
import Combine

public struct AppSettings: Codable, Equatable, Sendable {
    // Character & Appearance
    public var catColor: CatColorTheme = .white
    public var accessories: CatAccessoryConfig = CatAccessoryConfig()
    public var catName: String = "Mochi"
    public var catScale: Double = 1.0
    public var catOpacity: Double = 1.0
    public var activeCustomSpritePackID: UUID? = nil

    // Behavior & Overlay
    public var movementMode: MovementMode = .dockWanderer
    public var fixedCorner: ScreenCorner = .bottomRight
    public var activeSmartTheme: SmartThemePreset = .work
    public var ghostMode: Bool = false
    public var politeStepAside: Bool = true
    public var laserToyMode: Bool = false
    public var zoomiesEnabled: Bool = true
    public var pauseInFullscreen: Bool = false
    public var suppressNonUrgentBubbles: Bool = false
    public var showDockIcon: Bool = false
    public var muteSounds: Bool = false
    public var sendSystemNotificationFallback: Bool = false
    public var selectedDisplayID: UInt32 = 0 // 0 = Main screen
    public var language: AppLanguage = .indonesian

    // Pomodoro
    public var pomodoroWorkMinutes: Int = 25
    public var pomodoroShortBreakMinutes: Int = 5
    public var pomodoroLongBreakMinutes: Int = 15
    public var pomodoroAutoCycle: Bool = false

    // Health & Break Reminders
    public var hydrationEnabled: Bool = true
    public var hydrationIntervalMinutes: Int = 45
    public var stretchEnabled: Bool = true
    public var stretchIntervalMinutes: Int = 60
    public var eyeRestEnabled: Bool = true
    public var eyeRestIntervalMinutes: Int = 20

    // Sleep Wind-Down
    public var sleepReminderEnabled: Bool = true
    public var sleepHour: Int = 22
    public var sleepMinute: Int = 30

    // Weather (Open-Meteo)
    public var weatherEnabled: Bool = true
    public var weatherCityName: String = "Jakarta"
    public var weatherLatitude: Double = -6.2088
    public var weatherLongitude: Double = 106.8456
    public var weatherUseCoreLocation: Bool = false
    public var weatherRefreshMinutes: Int = 30

    // System Monitor (CPU & Battery)
    public var systemMonitorEnabled: Bool = true
    public var cpuAlertThreshold: Double = 80.0
    public var lowBatteryThreshold: Int = 20

    // Calendar & Local Events
    public var calendarAlertsEnabled: Bool = true
    public var calendarUseEventKit: Bool = false
    public var calendarMinutesBefore: Int = 10
    public var localEvents: [LocalEventItem] = []

    // Alarms & Daily Quotes
    public var alarms: [AlarmItem] = [
        AlarmItem(hour: 9, minute: 0, label: "Standup Pagi", isEnabled: false, repeatWeekdays: [2, 3, 4, 5, 6])
    ]
    public var dailyQuoteEnabled: Bool = true
    public var dailyQuoteHour: Int = 10
    public var dailyQuoteMinute: Int = 0

    // Poke Friends
    public var ownerDisplayName: String = "Heri"
    public var localWiFiPokeEnabled: Bool = false

    public init() {}
}

@MainActor
public final class AppSettingsStore: ObservableObject {
    @Published public var settings: AppSettings {
        didSet {
            guard !suppressAutosave else { return }
            save()
        }
    }

    private let userDefaults: UserDefaults
    private let storageKey: String
    private var suppressAutosave = false

    public init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = "com.heripurwanto.meowsprite.settings.v1"
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        if let data = userDefaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }
    }

    public func save() {
        if let data = try? JSONEncoder().encode(settings) {
            userDefaults.set(data, forKey: storageKey)
        }
    }

    public func applySmartTheme(_ preset: SmartThemePreset) {
        suppressAutosave = true
        var updated = settings
        preset.apply(to: &updated)
        settings = updated
        suppressAutosave = false
        save()
    }

    public func resetToDefaults() {
        settings = AppSettings()
    }
}
