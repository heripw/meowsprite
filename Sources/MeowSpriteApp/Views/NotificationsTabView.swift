import SwiftUI
import MeowSpriteCore

struct NotificationsTabView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settingsStore: AppSettingsStore
    @ObservedObject var pomodoro: PomodoroEngine
    @ObservedObject var weatherService: WeatherService
    @ObservedObject var systemMonitor: SystemMonitorService
    @ObservedObject var calendarService: CalendarService

    // Weather search state
    @State private var cityQuery: String = ""
    @State private var cityResults: [WeatherCityResult] = []
    @State private var isSearchingCity: Bool = false

    // New Alarm form
    @State private var newAlarmHour: Int = 9
    @State private var newAlarmMinute: Int = 30
    @State private var newAlarmLabel: String = ""

    // New Quick Timer
    @State private var quickTimerMinutes: Int = 10
    @State private var quickTimerLabel: String = ""

    // New Local Event form
    @State private var newEventTitle: String = ""
    @State private var newEventDate: Date = Date().addingTimeInterval(1800)

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.settingsStore = coordinator.settingsStore
        self.pomodoro = coordinator.pomodoro
        self.weatherService = coordinator.weatherService
        self.systemMonitor = coordinator.systemMonitor
        self.calendarService = coordinator.calendarService
    }

    private var lang: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 1. Focus / Pomodoro Timer
            sectionCard(title: "1. ⏱️ Focus / Pomodoro Timer") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pomodoro.phase.formattedBadge ?? "00:00")
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                        Text((lang == .indonesian ? "Sesi selesai: " : "Sessions completed: ") + "\(pomodoro.completedFocusSessions)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(pomodoro.phase.isRunningPhase
                           ? (pomodoro.isPaused ? (lang == .indonesian ? "Lanjut" : "Resume") : "Pause")
                           : LocalizationProvider.text("action.focus.start", language: lang)) {
                        if !pomodoro.phase.isRunningPhase {
                            coordinator.togglePomodoro()
                        } else if pomodoro.isPaused {
                            pomodoro.resume()
                        } else {
                            pomodoro.pause()
                        }
                    }
                    .buttonStyle(.borderedProminent)

                    if pomodoro.phase.isRunningPhase {
                        Button(lang == .indonesian ? "Lewati" : "Skip") {
                            _ = pomodoro.skipPhase()
                        }
                        .buttonStyle(.bordered)
                        Button("Reset") {
                            pomodoro.reset()
                            coordinator.overlay.updatePomodoroBadge(nil, isFocusing: false)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                HStack(spacing: 14) {
                    Stepper((lang == .indonesian ? "Fokus: " : "Work: ") + "\(settingsStore.settings.pomodoroWorkMinutes)m", value: $settingsStore.settings.pomodoroWorkMinutes, in: 1...90)
                    Stepper((lang == .indonesian ? "Istirahat: " : "Short: ") + "\(settingsStore.settings.pomodoroShortBreakMinutes)m", value: $settingsStore.settings.pomodoroShortBreakMinutes, in: 1...30)
                    Stepper((lang == .indonesian ? "Panjang: " : "Long: ") + "\(settingsStore.settings.pomodoroLongBreakMinutes)m", value: $settingsStore.settings.pomodoroLongBreakMinutes, in: 5...45)
                }
                Toggle(lang == .indonesian ? "Lanjut siklus otomatis (Auto-Cycle)" : "Auto-cycle work & breaks", isOn: $settingsStore.settings.pomodoroAutoCycle)
            }

            // 2. Break, Hydration, Eye-Rest & 3. Sleep Wind-Down
            sectionCard(title: "2 & 3. 💧 Break, Hydration, 20-20-20 Eye-Rest & 🌙 Sleep") {
                HStack {
                    Toggle(lang == .indonesian ? "Minum Air" : "Hydration", isOn: $settingsStore.settings.hydrationEnabled)
                    Spacer()
                    Stepper("\(settingsStore.settings.hydrationIntervalMinutes) min", value: $settingsStore.settings.hydrationIntervalMinutes, in: 5...180, step: 5)
                    Button("Test") { coordinator.triggerSampleNotification(category: .hydration) }.controlSize(.small)
                }
                HStack {
                    Toggle(lang == .indonesian ? "Peregangan (Stretch)" : "Stretch Break", isOn: $settingsStore.settings.stretchEnabled)
                    Spacer()
                    Stepper("\(settingsStore.settings.stretchIntervalMinutes) min", value: $settingsStore.settings.stretchIntervalMinutes, in: 10...180, step: 5)
                    Button("Test") { coordinator.triggerSampleNotification(category: .stretch) }.controlSize(.small)
                }
                HStack {
                    Toggle("20-20-20 Eye Rest", isOn: $settingsStore.settings.eyeRestEnabled)
                    Spacer()
                    Stepper("\(settingsStore.settings.eyeRestIntervalMinutes) min", value: $settingsStore.settings.eyeRestIntervalMinutes, in: 5...90, step: 5)
                    Button("Test") { coordinator.triggerSampleNotification(category: .eyeRest) }.controlSize(.small)
                }
                Divider()
                HStack {
                    Toggle(lang == .indonesian ? "Pengingat Tidur Malam" : "Sleep Wind-Down", isOn: $settingsStore.settings.sleepReminderEnabled)
                    Spacer()
                    Stepper(String(format: "%02d", settingsStore.settings.sleepHour) + "h", value: $settingsStore.settings.sleepHour, in: 0...23)
                    Stepper(String(format: "%02d", settingsStore.settings.sleepMinute) + "m", value: $settingsStore.settings.sleepMinute, in: 0...59, step: 5)
                    Button("Test") { coordinator.triggerSampleNotification(category: .sleep) }.controlSize(.small)
                }
            }

            // 4. Real-Time Weather (Open-Meteo)
            sectionCard(title: "4. 🌤️ " + (lang == .indonesian ? "Cuaca Real-Time (Open-Meteo)" : "Real-Time Weather (Open-Meteo)")) {
                HStack {
                    Toggle(lang == .indonesian ? "Aktifkan Animasi Cuaca" : "Enable Weather Animations", isOn: $settingsStore.settings.weatherEnabled)
                    Spacer()
                    if let w = weatherService.latestWeather {
                        Text("\(w.condition.emoji) \(w.cityName): \(Int(round(w.temperatureCelsius)))°C (\(w.condition.label(language: lang)))")
                            .font(.subheadline.bold())
                    }
                    Button(lang == .indonesian ? "Refresh & Tampilkan" : "Refresh & Show") {
                        Task { await coordinator.refreshWeather(showBubble: true) }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                HStack(spacing: 8) {
                    TextField(lang == .indonesian ? "Cari kota (misal: Jakarta, Bandung, Tokyo)..." : "Search city...", text: $cityQuery)
                        .textFieldStyle(.roundedBorder)
                    Button(lang == .indonesian ? "Cari Kota" : "Search") {
                        isSearchingCity = true
                        Task {
                            cityResults = (try? await weatherService.searchCities(query: cityQuery, language: lang)) ?? []
                            isSearchingCity = false
                        }
                    }
                    .disabled(cityQuery.trimmingCharacters(in: .whitespaces).isEmpty || isSearchingCity)

                    Button(lang == .indonesian ? "Pakai Lokasi Mac" : "Use Mac Location") {
                        weatherService.requestCurrentLocation { lat, lon in
                            settingsStore.settings.weatherLatitude = lat
                            settingsStore.settings.weatherLongitude = lon
                            settingsStore.settings.weatherCityName = lang == .indonesian ? "Lokasi Saya" : "My Location"
                            Task { await coordinator.refreshWeather(showBubble: true) }
                        }
                    }
                    .controlSize(.small)
                }

                if !cityResults.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(cityResults.prefix(4)) { city in
                            Button(city.displayTitle) {
                                settingsStore.settings.weatherCityName = city.name
                                settingsStore.settings.weatherLatitude = city.latitude
                                settingsStore.settings.weatherLongitude = city.longitude
                                cityResults = []
                                Task { await coordinator.refreshWeather(showBubble: true) }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }

            // 5. System Monitoring (CPU & Battery)
            sectionCard(title: "5. 💻 " + (lang == .indonesian ? "Monitor Sistem (CPU & Baterai)" : "System Monitor (CPU & Battery)")) {
                HStack(spacing: 18) {
                    Toggle(lang == .indonesian ? "Aktif" : "Enabled", isOn: $settingsStore.settings.systemMonitorEnabled)
                    Label(String(format: "CPU: %.0f%%", systemMonitor.latestStatus.cpuPercent), systemImage: "cpu")
                        .font(.system(.subheadline, design: .monospaced).bold())
                    Label(
                        systemMonitor.latestStatus.battery.hasBattery
                            ? "\(lang == .indonesian ? "Baterai" : "Battery"): \(systemMonitor.latestStatus.battery.percentage)% \(systemMonitor.latestStatus.battery.isCharging ? "⚡" : "")"
                            : "AC Power",
                        systemImage: "battery.100"
                    )
                    .font(.system(.subheadline, design: .monospaced).bold())
                    Spacer()
                    Button("Test CPU") { coordinator.triggerSampleNotification(category: .systemCPU) }.controlSize(.small)
                    Button("Test Battery") { coordinator.triggerSampleNotification(category: .systemBattery) }.controlSize(.small)
                }

                HStack(spacing: 20) {
                    Stepper((lang == .indonesian ? "Batas CPU Panas: " : "CPU Alert: ") + "\(Int(settingsStore.settings.cpuAlertThreshold))%", value: $settingsStore.settings.cpuAlertThreshold, in: 50...98, step: 5)
                    Stepper((lang == .indonesian ? "Batas Baterai Lemah: " : "Low Battery: ") + "\(settingsStore.settings.lowBatteryThreshold)%", value: $settingsStore.settings.lowBatteryThreshold, in: 5...45, step: 5)
                }
            }

            // 6. Calendar Events (EventKit + Paged Local Events Grid)
            sectionCard(title: "6. 📅 " + (lang == .indonesian ? "Kalender & Pengingat Jadwal" : "Calendar & Upcoming Events")) {
                HStack {
                    Toggle(lang == .indonesian ? "Aktifkan Pengingat Jadwal" : "Enable Event Alerts", isOn: $settingsStore.settings.calendarAlertsEnabled)
                    Toggle(lang == .indonesian ? "Sinkron Apple Calendar" : "Sync Apple Calendar", isOn: $settingsStore.settings.calendarUseEventKit)
                    Spacer()
                    if !calendarService.isAuthorizedForEventKit {
                        Button(lang == .indonesian ? "Izinkan Apple Calendar" : "Grant Calendar Access") {
                            Task { _ = await calendarService.requestCalendarPermission() }
                        }
                        .controlSize(.small)
                    } else {
                        Text("✅ Connected").font(.caption).foregroundColor(.green)
                    }
                    Button("Test") { coordinator.triggerSampleNotification(category: .calendar) }.controlSize(.small)
                }

                HStack {
                    TextField(lang == .indonesian ? "Tambah jadwal lokal (misal: Meeting Sprint)..." : "Add local event...", text: $newEventTitle)
                        .textFieldStyle(.roundedBorder)
                    DatePicker("", selection: $newEventDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                    Button(lang == .indonesian ? "Tambah" : "Add") {
                        let title = newEventTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !title.isEmpty else { return }
                        settingsStore.settings.localEvents.insert(
                            LocalEventItem(title: title, startDate: newEventDate, alertMinutesBefore: settingsStore.settings.calendarMinutesBefore),
                            at: 0
                        )
                        newEventTitle = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                PagedGridView(
                    title: lang == .indonesian ? "Daftar Jadwal Lokal" : "Local Events",
                    items: settingsStore.settings.localEvents,
                    pageSize: 4,
                    emptyText: lang == .indonesian ? "Belum ada jadwal lokal." : "No local events yet.",
                    language: lang
                ) { evt in
                    HStack {
                        Text("📅 \(evt.title)").font(.subheadline.bold())
                        Spacer()
                        Text(evt.startDate.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Button(role: .destructive) {
                            settingsStore.settings.localEvents.removeAll { $0.id == evt.id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 7. Alarms & Quick Countdown Timer (Paged Grid)
            sectionCard(title: "7. ⏰ " + (lang == .indonesian ? "Alarm & Quick Timer" : "Alarms & Quick Timer")) {
                HStack {
                    TextField(lang == .indonesian ? "Label quick timer..." : "Quick timer label...", text: $quickTimerLabel)
                        .textFieldStyle(.roundedBorder)
                    Stepper("\(quickTimerMinutes) min", value: $quickTimerMinutes, in: 1...180)
                    Button(lang == .indonesian ? "Mulai Timer" : "Start Timer") {
                        coordinator.reminderScheduler.startQuickTimer(minutes: quickTimerMinutes, label: quickTimerLabel)
                        quickTimerLabel = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    if coordinator.reminderScheduler.quickTimer.isActive {
                        Text("⏳ \(coordinator.reminderScheduler.quickTimer.formattedRemaining)")
                            .font(.system(.caption, design: .monospaced).bold())
                    }
                }

                Divider()

                HStack {
                    Stepper(String(format: "%02d", newAlarmHour) + "h", value: $newAlarmHour, in: 0...23)
                    Stepper(String(format: "%02d", newAlarmMinute) + "m", value: $newAlarmMinute, in: 0...59)
                    TextField(lang == .indonesian ? "Nama alarm..." : "Alarm label...", text: $newAlarmLabel)
                        .textFieldStyle(.roundedBorder)
                    Button(lang == .indonesian ? "Tambah Alarm" : "Add Alarm") {
                        let label = newAlarmLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                        settingsStore.settings.alarms.insert(
                            AlarmItem(hour: newAlarmHour, minute: newAlarmMinute, label: label.isEmpty ? "Alarm" : label, isEnabled: true),
                            at: 0
                        )
                        newAlarmLabel = ""
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                PagedGridView(
                    title: lang == .indonesian ? "Daftar Alarm" : "Saved Alarms",
                    items: settingsStore.settings.alarms,
                    pageSize: 4,
                    emptyText: lang == .indonesian ? "Belum ada alarm." : "No alarms configured.",
                    language: lang
                ) { alarm in
                    HStack {
                        Text("⏰ \(alarm.formattedTime)")
                            .font(.system(.subheadline, design: .monospaced).bold())
                        Text(alarm.label)
                            .font(.subheadline)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { alarm.isEnabled },
                            set: { newVal in
                                if let idx = settingsStore.settings.alarms.firstIndex(where: { $0.id == alarm.id }) {
                                    settingsStore.settings.alarms[idx].isEnabled = newVal
                                }
                            }
                        ))
                        .labelsHidden()
                        Button(role: .destructive) {
                            settingsStore.settings.alarms.removeAll { $0.id == alarm.id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 8. Daily Quotes (Paged Library Grid)
            sectionCard(title: "8. ✨ " + (lang == .indonesian ? "Daily Quotes Penyemangat" : "Daily Motivational Quotes")) {
                HStack {
                    Toggle(lang == .indonesian ? "Tampilkan Quote Harian" : "Enable Daily Quote", isOn: $settingsStore.settings.dailyQuoteEnabled)
                    Spacer()
                    Stepper(String(format: "%02d", settingsStore.settings.dailyQuoteHour) + "h", value: $settingsStore.settings.dailyQuoteHour, in: 0...23)
                    Stepper(String(format: "%02d", settingsStore.settings.dailyQuoteMinute) + "m", value: $settingsStore.settings.dailyQuoteMinute, in: 0...59, step: 5)
                    Button(lang == .indonesian ? "Tampilkan Sekarang" : "Show Quote Now") {
                        coordinator.triggerQuoteNow()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                PagedGridView(
                    title: lang == .indonesian ? "Koleksi Quote Kucing" : "Cat Quote Library",
                    items: LocalizationProvider.dailyQuotes,
                    pageSize: 5,
                    emptyText: "",
                    language: lang
                ) { entry in
                    HStack {
                        Text(entry.text(for: lang))
                            .font(.caption)
                        Spacer()
                    }
                }
            }
        }
    }

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            content()
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(14)
    }
}
