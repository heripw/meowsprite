import AppKit
import SwiftUI
import Combine
import MeowSpriteCore

/// Central application coordinator connecting all 8 NotiSprite notification engines, overlay, Studio, and Poke Friends.
@MainActor
public final class AppCoordinator: ObservableObject {
    public let settingsStore: AppSettingsStore
    public let overlay: OverlayCoordinator
    public let pomodoro: PomodoroEngine
    public let reminderScheduler = ReminderScheduler()
    public let weatherService = WeatherService()
    public let systemMonitor = SystemMonitorService()
    public let calendarService = CalendarService()
    public let spritePackManager = SpritePackManager()
    public let localPokeTransport = LocalPokeTransport()
    public let launchAtLogin = LaunchAtLoginManager()

    @Published public var pokeHistory: [PokeHistoryEntry] = []

    public var onStatusBarRefreshNeeded: (() -> Void)?
    public var onOpenDashboardRequested: (() -> Void)?

    private var heartbeatTimer: Timer?
    private var secondsSinceSystemSample: Int = 0
    private var secondsSinceWeatherFetch: Int = 99999
    private var secondsSinceCalendarCheck: Int = 60
    private var cancellables = Set<AnyCancellable>()
    private let pokeHistoryKey = "com.heripurwanto.meowsprite.pokehistory.v1"

    public init(settingsStore: AppSettingsStore? = nil) {
        let resolvedStore = settingsStore ?? AppSettingsStore()
        self.settingsStore = resolvedStore
        self.overlay = OverlayCoordinator(settingsStore: resolvedStore)
        self.pomodoro = PomodoroEngine(
            workMinutes: resolvedStore.settings.pomodoroWorkMinutes,
            shortBreakMinutes: resolvedStore.settings.pomodoroShortBreakMinutes,
            longBreakMinutes: resolvedStore.settings.pomodoroLongBreakMinutes,
            autoCycle: resolvedStore.settings.pomodoroAutoCycle
        )

        loadPokeHistory()
        wireCallbacks()
    }

    deinit {
        heartbeatTimer?.invalidate()
    }

    public func start() {
        overlay.start()
        if settingsStore.settings.sendSystemNotificationFallback {
            SystemNotificationFallback.requestPermissionIfBundled()
        }
        if settingsStore.settings.localWiFiPokeEnabled {
            localPokeTransport.start(serviceName: settingsStore.settings.ownerDisplayName)
        }
        startHeartbeatTimer()
        _ = systemMonitor.sampleLiveSystem(settings: settingsStore.settings)
        if settingsStore.settings.weatherEnabled {
            Task { await refreshWeather(showBubble: false) }
        }
    }

    public func stop() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        cancellables.removeAll()
        weatherService.dispose()
        localPokeTransport.stop()
        overlay.stop()
    }

    // MARK: - Actions

    public func togglePomodoro() {
        pomodoro.configure(from: settingsStore.settings)
        if pomodoro.phase.isRunningPhase {
            pomodoro.reset()
            overlay.updatePomodoroBadge(nil, isFocusing: false)
        } else {
            let ev = pomodoro.startFocus()
            handlePomodoroEvent(ev)
        }
        onStatusBarRefreshNeeded?()
    }

    public func triggerQuoteNow() {
        let lang = settingsStore.settings.language
        let quote = LocalizationProvider.randomQuote(language: lang)
        deliverBubble(SpeechBubblePayload(
            category: .dailyQuote,
            title: LocalizationProvider.text("notif.quote.title", language: lang),
            message: quote,
            animationState: .quoteBubble,
            durationSeconds: 12.0,
            canSnooze: false
        ))
    }

    public func refreshWeather(showBubble: Bool) async {
        let s = settingsStore.settings
        secondsSinceWeatherFetch = 0
        if let snapshot = await weatherService.fetchCurrentWeather(
            latitude: s.weatherLatitude,
            longitude: s.weatherLongitude,
            cityName: s.weatherCityName
        ) {
            if showBubble {
                deliverBubble(snapshot.bubblePayload(language: s.language))
            }
        }
    }

    public func triggerSampleNotification(category: NotificationCategory) {
        let lang = settingsStore.settings.language
        let bubble: SpeechBubblePayload
        switch category {
        case .hydration:
            bubble = SpeechBubblePayload(
                category: .hydration,
                title: LocalizationProvider.text("notif.hydration.title", language: lang),
                message: LocalizationProvider.text("notif.hydration.body", language: lang),
                animationState: .hydrateDrink
            )
        case .stretch:
            bubble = SpeechBubblePayload(
                category: .stretch,
                title: LocalizationProvider.text("notif.stretch.title", language: lang),
                message: LocalizationProvider.text("notif.stretch.body", language: lang),
                animationState: .stretchExercise
            )
        case .eyeRest:
            bubble = SpeechBubblePayload(
                category: .eyeRest,
                title: LocalizationProvider.text("notif.eyerest.title", language: lang),
                message: LocalizationProvider.text("notif.eyerest.body", language: lang),
                animationState: .stretchExercise
            )
        case .sleep:
            bubble = SpeechBubblePayload(
                category: .sleep,
                title: LocalizationProvider.text("notif.sleep.title", language: lang),
                message: LocalizationProvider.text("notif.sleep.body", language: lang),
                animationState: .yawnAndCurl
            )
        case .weather:
            if let w = weatherService.latestWeather {
                bubble = w.bubblePayload(language: lang)
            } else {
                bubble = WeatherSnapshot(
                    cityName: settingsStore.settings.weatherCityName,
                    temperatureCelsius: 28,
                    weatherCode: 61,
                    isDay: true,
                    condition: .rainy,
                    fetchedAt: Date()
                ).bubblePayload(language: lang)
            }
        case .systemCPU:
            bubble = SystemMonitorService.makeBubble(for: .cpuOverheat(percent: 88), language: lang)
        case .systemBattery:
            bubble = SystemMonitorService.makeBubble(for: .batteryLow(percent: 15), language: lang)
        case .calendar:
            bubble = CalendarService.makeBubble(
                for: CalendarUpcomingAlert(eventID: "demo", title: "Team Sync", startDate: Date().addingTimeInterval(300), minutesRemaining: 5),
                language: lang,
                now: Date()
            )
        case .alarm:
            bubble = SpeechBubblePayload(
                category: .alarm,
                title: LocalizationProvider.text("notif.alarm.title", language: lang),
                message: lang == .indonesian ? "⏰ Waktunya cek tugasmu! Meow~" : "⏰ Time to check your task! Meow~",
                animationState: .celebrateConfetti
            )
        default:
            triggerQuoteNow()
            return
        }
        deliverBubble(bubble)
    }

    public func summonVisitingCat(from payload: PokePayload, recordDirection: String = "received") {
        overlay.spawnVisitingCat(
            friendName: payload.senderName,
            catName: payload.catName,
            catColor: payload.catColor,
            accessories: payload.accessories,
            pose: payload.pose,
            message: payload.message
        )
        recordPokeHistory(direction: recordDirection, payload: payload)
    }

    public func recordPokeHistory(direction: String, payload: PokePayload) {
        pokeHistory.insert(PokeHistoryEntry(direction: direction, payload: payload), at: 0)
        if pokeHistory.count > 50 {
            pokeHistory = Array(pokeHistory.prefix(50))
        }
        if let data = try? JSONEncoder().encode(pokeHistory) {
            UserDefaults.standard.set(data, forKey: pokeHistoryKey)
        }
    }

    // MARK: - Internal Wiring & 1-Second Heartbeat

    private func wireCallbacks() {
        overlay.bubbleViewBuilder = { payload, lang, onDismiss, onSnooze in
            AnyView(SpeechBubbleView(payload: payload, language: lang, onDismiss: onDismiss, onSnooze: onSnooze))
        }
        overlay.customSpriteFrameProvider = { [weak self] packID, state, phaseTime in
            self?.spritePackManager.frameImage(packID: packID, state: state, phaseTime: phaseTime)
        }
        overlay.onOpenDashboard = { [weak self] in
            self?.onOpenDashboardRequested?()
        }
        overlay.onTogglePomodoro = { [weak self] in
            self?.togglePomodoro()
        }
        overlay.onTriggerQuote = { [weak self] in
            self?.triggerQuoteNow()
        }
        overlay.onSnoozeBubble = { [weak self] bubble in
            self?.reminderScheduler.snooze(bubble)
        }

        localPokeTransport.onReceivePoke = { [weak self] payload in
            self?.summonVisitingCat(from: payload, recordDirection: "received")
        }

        settingsStore.$settings
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newSettings in
                guard let self else { return }
                self.pomodoro.configure(from: newSettings)
                NSApp.setActivationPolicy(newSettings.showDockIcon ? .regular : .accessory)
                if newSettings.localWiFiPokeEnabled && !self.localPokeTransport.isRunning {
                    self.localPokeTransport.start(serviceName: newSettings.ownerDisplayName)
                } else if !newSettings.localWiFiPokeEnabled && self.localPokeTransport.isRunning {
                    self.localPokeTransport.stop()
                }
                self.onStatusBarRefreshNeeded?()
            }
            .store(in: &cancellables)
    }

    private func startHeartbeatTimer() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.heartbeatTick()
            }
        }
    }

    private func heartbeatTick() {
        let now = Date()
        let settings = settingsStore.settings

        // 1. Pomodoro tick
        if let event = pomodoro.tick(seconds: 1) {
            handlePomodoroEvent(event)
        }
        overlay.updatePomodoroBadge(pomodoro.phase.formattedBadge, isFocusing: pomodoro.phase.isFocusing && !pomodoro.isPaused)

        // 2. Hydration / Stretch / Eye-Rest / Sleep / Alarms / Quick Timer / Daily Quotes / Snoozes
        let reminderBubbles = reminderScheduler.evaluate(deltaSeconds: 1.0, now: now, settings: settings)
        for b in reminderBubbles {
            deliverBubble(b)
        }

        // 3. System Monitor (every 5s)
        secondsSinceSystemSample += 1
        if secondsSinceSystemSample >= 5 {
            secondsSinceSystemSample = 0
            let alerts = systemMonitor.sampleLiveSystem(settings: settings, now: now)
            for alert in alerts {
                deliverBubble(SystemMonitorService.makeBubble(for: alert, language: settings.language, now: now))
            }
            onStatusBarRefreshNeeded?()
        }

        // 4. Calendar Events (every 30s)
        secondsSinceCalendarCheck += 1
        if secondsSinceCalendarCheck >= 30 {
            secondsSinceCalendarCheck = 0
            let calBubbles = calendarService.checkDueEvents(settings: settings, now: now)
            for b in calBubbles {
                deliverBubble(b)
            }
        }

        // 5. Weather refresh (every weatherRefreshMinutes)
        if settings.weatherEnabled {
            secondsSinceWeatherFetch += 1
            if secondsSinceWeatherFetch >= max(5, settings.weatherRefreshMinutes) * 60 {
                secondsSinceWeatherFetch = 0
                Task { await refreshWeather(showBubble: true) }
            }
        }

        if pomodoro.phase.isRunningPhase || reminderScheduler.quickTimer.isActive {
            onStatusBarRefreshNeeded?()
        }
    }

    private func handlePomodoroEvent(_ event: PomodoroTransitionEvent) {
        let lang = settingsStore.settings.language
        switch event {
        case .startedFocus:
            overlay.updatePomodoroBadge(pomodoro.phase.formattedBadge, isFocusing: true)
            deliverBubble(SpeechBubblePayload(
                category: .pomodoro,
                title: LocalizationProvider.text("notif.pomodoro.focusStart.title", language: lang),
                message: LocalizationProvider.text("notif.pomodoro.focusStart.body", language: lang),
                animationState: .focusStudy,
                durationSeconds: 7.0,
                canSnooze: false
            ))
        case .completedFocus:
            overlay.updatePomodoroBadge(pomodoro.phase.formattedBadge, isFocusing: false)
            deliverBubble(SpeechBubblePayload(
                category: .pomodoro,
                title: LocalizationProvider.text("notif.pomodoro.focusDone.title", language: lang),
                message: LocalizationProvider.text("notif.pomodoro.focusDone.body", language: lang),
                animationState: .celebrateConfetti,
                durationSeconds: 14.0,
                canSnooze: false
            ))
        case .completedBreak:
            overlay.updatePomodoroBadge(pomodoro.phase.formattedBadge, isFocusing: pomodoro.phase.isFocusing)
            deliverBubble(SpeechBubblePayload(
                category: .pomodoro,
                title: LocalizationProvider.text("notif.pomodoro.breakDone.title", language: lang),
                message: LocalizationProvider.text("notif.pomodoro.breakDone.body", language: lang),
                animationState: .happyHop,
                durationSeconds: 12.0,
                canSnooze: false
            ))
        }
    }

    private func deliverBubble(_ payload: SpeechBubblePayload) {
        overlay.showSpeechBubble(payload)
        SystemNotificationFallback.deliverIfEnabled(
            payload,
            enabled: settingsStore.settings.sendSystemNotificationFallback
        )
    }

    private func loadPokeHistory() {
        if let data = UserDefaults.standard.data(forKey: pokeHistoryKey),
           let decoded = try? JSONDecoder().decode([PokeHistoryEntry].self, from: data) {
            pokeHistory = decoded
        }
    }
}
