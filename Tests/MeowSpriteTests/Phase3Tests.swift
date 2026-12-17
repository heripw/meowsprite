import Foundation
import MeowSpriteCore

@MainActor
func runPhase3Tests(_ t: TestRunner) {
    t.suite("Phase 3 — PomodoroEngine") {
        t.test("Transitions focus -> short break -> long break on 4th session when autoCycle is ON") {
            let engine = PomodoroEngine(workMinutes: 1, shortBreakMinutes: 1, longBreakMinutes: 2, autoCycle: true)
            let startEvent = engine.startFocus()
            t.assertEqual(startEvent, .startedFocus)
            t.assertEqual(engine.phase.formattedBadge, "01:00")

            // Pause freezes countdown
            engine.pause()
            t.assertTrue(engine.tick(seconds: 30) == nil)
            t.assertEqual(engine.phase.remainingSeconds, 60)

            // Resume & finish 1st focus session
            engine.resume()
            let done1 = engine.tick(seconds: 60)
            t.assertEqual(done1, .completedFocus(isLongBreakNext: false))
            t.assertEqual(engine.completedFocusSessions, 1)
            t.assertEqual(engine.phase, .shortBreak(remainingSeconds: 60))

            // Complete break -> back to focus
            let breakDone = engine.tick(seconds: 60)
            t.assertEqual(breakDone, .completedBreak)
            t.assertTrue(engine.phase.isFocusing)

            // Sessions 2, 3, 4 -> 4th triggers long break
            _ = engine.skipPhase() // focus 2 done -> short break
            _ = engine.skipPhase() // break 2 done -> focus 3
            _ = engine.skipPhase() // focus 3 done -> short break
            _ = engine.skipPhase() // break 3 done -> focus 4
            let done4 = engine.skipPhase()
            t.assertEqual(done4, .completedFocus(isLongBreakNext: true))
            t.assertEqual(engine.completedFocusSessions, 4)
            t.assertEqual(engine.phase, .longBreak(remainingSeconds: 120))
        }
    }

    t.suite("Phase 3 — ReminderScheduler (Hydration, Sleep, Alarms & Snooze)") {
        t.test("Triggers hydration after configured interval and sleep wind-down once per evening") {
            let scheduler = ReminderScheduler()
            var settings = AppSettings()
            settings.hydrationEnabled = true
            settings.hydrationIntervalMinutes = 1
            settings.stretchEnabled = false
            settings.eyeRestEnabled = false
            settings.sleepReminderEnabled = true
            settings.sleepHour = 22
            settings.sleepMinute = 30
            settings.dailyQuoteEnabled = false
            settings.alarms = []

            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(secondsFromGMT: 0)!
            let evening = cal.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 22, minute: 30, second: 0))!

            let batch1 = scheduler.evaluate(deltaSeconds: 60, now: evening, settings: settings, calendar: cal)
            t.assertTrue(batch1.contains(where: { $0.category == .hydration && $0.animationState == .hydrateDrink }))
            t.assertTrue(batch1.contains(where: { $0.category == .sleep && $0.animationState == .yawnAndCurl }))

            // Evaluating again in the same minute must NOT double-trigger sleep reminder
            let batch2 = scheduler.evaluate(deltaSeconds: 10, now: evening.addingTimeInterval(10), settings: settings, calendar: cal)
            t.assertFalse(batch2.contains(where: { $0.category == .sleep }))
        }

        t.test("Matches enabled AlarmItem and re-delivers snoozed bubbles when due") {
            let scheduler = ReminderScheduler()
            var settings = AppSettings()
            settings.hydrationEnabled = false
            settings.stretchEnabled = false
            settings.eyeRestEnabled = false
            settings.sleepReminderEnabled = false
            settings.dailyQuoteEnabled = false
            settings.alarms = [AlarmItem(hour: 9, minute: 15, label: "Daily Sync", isEnabled: true, repeatWeekdays: [])]

            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(secondsFromGMT: 0)!
            let t0 = cal.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 9, minute: 15, second: 0))!

            let fired = scheduler.evaluate(deltaSeconds: 1, now: t0, settings: settings, calendar: cal)
            t.assertEqual(fired.count, 1)
            t.assertEqual(fired.first?.category, .alarm)

            // Snooze for 5 minutes
            if let alarmBubble = fired.first {
                scheduler.snooze(alarmBubble, minutes: 5, now: t0)
            }
            t.assertEqual(scheduler.pendingSnoozeCount, 1)

            let beforeDue = scheduler.evaluate(deltaSeconds: 1, now: t0.addingTimeInterval(240), settings: settings, calendar: cal)
            t.assertTrue(beforeDue.isEmpty)

            let atDue = scheduler.evaluate(deltaSeconds: 1, now: t0.addingTimeInterval(301), settings: settings, calendar: cal)
            t.assertEqual(atDue.count, 1)
            t.assertEqual(scheduler.pendingSnoozeCount, 0)
        }
    }

    t.suite("Phase 3 — WeatherService Open-Meteo Parsing & WMO Mapping") {
        t.test("Decodes Open-Meteo geocoding & forecast JSON and maps WMO weather codes") {
            let geoJSON = """
            {"results":[{"id":1642911,"name":"Jakarta","country":"Indonesia","admin1":"Jakarta","latitude":-6.21,"longitude":106.85}]}
            """.data(using: .utf8)!
            let cities = try WeatherService.decodeGeocodingResponse(geoJSON)
            t.assertEqual(cities.count, 1)
            t.assertEqual(cities[0].name, "Jakarta")

            let forecastJSON = """
            {"current":{"temperature_2m":29.4,"weather_code":63,"is_day":1}}
            """.data(using: .utf8)!
            let snapshot = try WeatherService.decodeForecastResponse(forecastJSON, cityName: "Jakarta")
            t.assertNear(snapshot.temperatureCelsius, 29.4)
            t.assertEqual(snapshot.condition, .rainy)
            t.assertEqual(snapshot.condition.catAnimationState, .weatherRainy)

            t.assertEqual(WeatherService.mapWMOCode(0), .sunny)
            t.assertEqual(WeatherService.mapWMOCode(73), .snowy)
            t.assertEqual(WeatherService.mapWMOCode(95), .stormy)
        }
    }

    t.suite("Phase 3 — SystemMonitorService & CalendarService") {
        t.test("Calculates accurate CPU delta percentage and requires 3 sustained high samples for alert") {
            let prev = CPUTicksSample(user: 100, system: 50, idle: 850, nice: 0)
            let curr = CPUTicksSample(user: 170, system: 70, idle: 860, nice: 0)
            // delta active = 70 + 20 = 90, idle = 10 -> total = 100 -> 90%
            let pct = SystemMonitorService.calculateCPUUsage(previous: prev, current: curr)
            t.assertNear(pct, 90.0, accuracy: 0.1)

            let monitor = SystemMonitorService()
            var settings = AppSettings()
            settings.cpuAlertThreshold = 80.0
            settings.lowBatteryThreshold = 20

            let highStatus = SystemStatusSnapshot(
                cpuPercent: 92.0,
                battery: BatterySnapshot(hasBattery: true, percentage: 18, isCharging: false, isPluggedIn: false)
            )
            let now = Date()
            let a1 = monitor.evaluateAlerts(status: highStatus, settings: settings, now: now)
            // Sample 1 triggers low battery immediately, NOT CPU overheat yet
            t.assertTrue(a1.contains(.batteryLow(percent: 18)))
            t.assertFalse(a1.contains(.cpuOverheat(percent: 92)))

            let a2 = monitor.evaluateAlerts(status: highStatus, settings: settings, now: now.addingTimeInterval(5))
            t.assertFalse(a2.contains(.cpuOverheat(percent: 92)))

            let a3 = monitor.evaluateAlerts(status: highStatus, settings: settings, now: now.addingTimeInterval(10))
            t.assertTrue(a3.contains(.cpuOverheat(percent: 92)), "3rd sustained high CPU sample should fire cpuOverheat")
        }

        t.test("CalendarService filters due local events once without duplicate alerts") {
            let now = Date()
            let upcoming = LocalEventItem(title: "Design Review", startDate: now.addingTimeInterval(300), alertMinutesBefore: 10)
            let farAway = LocalEventItem(title: "Next Week", startDate: now.addingTimeInterval(7200), alertMinutesBefore: 10)
            var notified = Set<String>()

            let due1 = CalendarService.filterDueLocalEvents(events: [upcoming, farAway], now: now, alreadyNotified: &notified)
            t.assertEqual(due1.count, 1)
            t.assertEqual(due1[0].title, "Design Review")

            let due2 = CalendarService.filterDueLocalEvents(events: [upcoming, farAway], now: now.addingTimeInterval(10), alreadyNotified: &notified)
            t.assertTrue(due2.isEmpty, "Already-notified event should not duplicate")
        }
    }
}
