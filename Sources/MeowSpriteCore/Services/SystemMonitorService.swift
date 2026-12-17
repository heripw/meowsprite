import Foundation
import Darwin
import IOKit.ps

public struct CPUTicksSample: Equatable, Sendable {
    public let user: UInt64
    public let system: UInt64
    public let idle: UInt64
    public let nice: UInt64

    public init(user: UInt64, system: UInt64, idle: UInt64, nice: UInt64) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

public struct BatterySnapshot: Equatable, Sendable {
    public let hasBattery: Bool
    public let percentage: Int
    public let isCharging: Bool
    public let isPluggedIn: Bool

    public init(hasBattery: Bool, percentage: Int, isCharging: Bool, isPluggedIn: Bool) {
        self.hasBattery = hasBattery
        self.percentage = max(0, min(100, percentage))
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
    }
}

public struct SystemStatusSnapshot: Equatable, Sendable {
    public let cpuPercent: Double
    public let battery: BatterySnapshot

    public init(cpuPercent: Double, battery: BatterySnapshot) {
        self.cpuPercent = cpuPercent
        self.battery = battery
    }
}

public enum SystemAlertKind: Equatable, Sendable {
    case cpuOverheat(percent: Int)
    case batteryLow(percent: Int)
    case batteryChargingStarted(percent: Int)
    case batteryFull
}

/// Native macOS Darwin Mach CPU & IOKit Battery monitor with pure unit-testable threshold evaluation.
@MainActor
public final class SystemMonitorService: ObservableObject {
    @Published public private(set) var latestStatus = SystemStatusSnapshot(
        cpuPercent: 0,
        battery: BatterySnapshot(hasBattery: false, percentage: 100, isCharging: false, isPluggedIn: true)
    )

    private var previousCPUTicks: CPUTicksSample?
    private var consecutiveHighCPUSamples: Int = 0
    private var lastCPUAlertDate: Date = .distantPast
    private var lastLowBatteryAlertDate: Date = .distantPast
    private var lastWasCharging: Bool?
    private var lastWasFull: Bool = false

    public var cpuAlertCooldownSeconds: TimeInterval = 600
    public var lowBatteryCooldownSeconds: TimeInterval = 900

    public init() {
        previousCPUTicks = Self.readCurrentCPUTicks()
    }

    public static func calculateCPUUsage(previous: CPUTicksSample, current: CPUTicksSample) -> Double {
        let userDelta = current.user >= previous.user ? Double(current.user - previous.user) : 0
        let sysDelta = current.system >= previous.system ? Double(current.system - previous.system) : 0
        let idleDelta = current.idle >= previous.idle ? Double(current.idle - previous.idle) : 0
        let niceDelta = current.nice >= previous.nice ? Double(current.nice - previous.nice) : 0
        let total = userDelta + sysDelta + idleDelta + niceDelta
        guard total > 0 else { return 0.0 }
        return min(100.0, max(0.0, ((userDelta + sysDelta + niceDelta) / total) * 100.0))
    }

    public static func readCurrentCPUTicks() -> CPUTicksSample? {
        var cpuInfo = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &cpuInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return CPUTicksSample(
            user: UInt64(cpuInfo.cpu_ticks.0),
            system: UInt64(cpuInfo.cpu_ticks.1),
            idle: UInt64(cpuInfo.cpu_ticks.2),
            nice: UInt64(cpuInfo.cpu_ticks.3)
        )
    }

    public static func readCurrentBattery() -> BatterySnapshot {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
              !list.isEmpty else {
            return BatterySnapshot(hasBattery: false, percentage: 100, isCharging: false, isPluggedIn: true)
        }

        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let current = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 100
            let maxCap = max(1, desc[kIOPSMaxCapacityKey as String] as? Int ?? 100)
            let pct = Int(round((Double(current) / Double(maxCap)) * 100.0))
            let isCharging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
            let powerState = desc[kIOPSPowerSourceStateKey as String] as? String ?? ""
            let isPlugged = (powerState == (kIOPSACPowerValue as String)) || isCharging
            return BatterySnapshot(hasBattery: true, percentage: pct, isCharging: isCharging, isPluggedIn: isPlugged)
        }
        return BatterySnapshot(hasBattery: false, percentage: 100, isCharging: false, isPluggedIn: true)
    }

    @discardableResult
    public func sampleLiveSystem(settings: AppSettings, now: Date = Date()) -> [SystemAlertKind] {
        var cpuUsage = latestStatus.cpuPercent
        if let current = Self.readCurrentCPUTicks() {
            if let prev = previousCPUTicks {
                cpuUsage = Self.calculateCPUUsage(previous: prev, current: current)
            }
            previousCPUTicks = current
        }
        let battery = Self.readCurrentBattery()
        let status = SystemStatusSnapshot(cpuPercent: cpuUsage, battery: battery)
        latestStatus = status
        return evaluateAlerts(status: status, settings: settings, now: now)
    }

    /// Pure threshold & edge evaluator (unit-testable with synthetic snapshots).
    public func evaluateAlerts(status: SystemStatusSnapshot, settings: AppSettings, now: Date) -> [SystemAlertKind] {
        guard settings.systemMonitorEnabled else { return [] }
        var alerts: [SystemAlertKind] = []

        // 1. Sustained high CPU check (3 consecutive samples above threshold + cooldown)
        if status.cpuPercent >= settings.cpuAlertThreshold {
            consecutiveHighCPUSamples += 1
            if consecutiveHighCPUSamples >= 3 && now.timeIntervalSince(lastCPUAlertDate) >= cpuAlertCooldownSeconds {
                lastCPUAlertDate = now
                consecutiveHighCPUSamples = 0
                alerts.append(.cpuOverheat(percent: Int(round(status.cpuPercent))))
            }
        } else {
            consecutiveHighCPUSamples = 0
        }

        // 2. Battery edge checks
        if status.battery.hasBattery {
            if !status.battery.isCharging && !status.battery.isPluggedIn &&
                status.battery.percentage <= settings.lowBatteryThreshold &&
                now.timeIntervalSince(lastLowBatteryAlertDate) >= lowBatteryCooldownSeconds {
                lastLowBatteryAlertDate = now
                alerts.append(.batteryLow(percent: status.battery.percentage))
            }

            if let wasCharging = lastWasCharging, !wasCharging && status.battery.isCharging {
                alerts.append(.batteryChargingStarted(percent: status.battery.percentage))
            }
            lastWasCharging = status.battery.isCharging

            let isFull = status.battery.percentage >= 100 && status.battery.isPluggedIn
            if isFull && !lastWasFull {
                alerts.append(.batteryFull)
            }
            lastWasFull = isFull
        }

        return alerts
    }

    public static func makeBubble(for alert: SystemAlertKind, language: AppLanguage, now: Date = Date()) -> SpeechBubblePayload {
        switch alert {
        case .cpuOverheat(let pct):
            let body = String(format: LocalizationProvider.text("notif.cpu.body", language: language), pct)
            return SpeechBubblePayload(
                category: .systemCPU,
                title: LocalizationProvider.text("notif.cpu.title", language: language),
                message: body,
                animationState: .cpuOverheat,
                createdAt: now,
                durationSeconds: 12.0,
                canSnooze: false
            )
        case .batteryLow(let pct):
            let body = String(format: LocalizationProvider.text("notif.battery.low.body", language: language), pct)
            return SpeechBubblePayload(
                category: .systemBattery,
                title: LocalizationProvider.text("notif.battery.low.title", language: language),
                message: body,
                animationState: .batteryLowTired,
                createdAt: now,
                durationSeconds: 15.0,
                canSnooze: true,
                snoozeMinutes: 10
            )
        case .batteryChargingStarted(let pct):
            let body = String(format: LocalizationProvider.text("notif.battery.charging.body", language: language), pct)
            return SpeechBubblePayload(
                category: .systemBattery,
                title: LocalizationProvider.text("notif.battery.charging.title", language: language),
                message: body,
                animationState: .batteryCharging,
                createdAt: now,
                durationSeconds: 8.0,
                canSnooze: false
            )
        case .batteryFull:
            return SpeechBubblePayload(
                category: .systemBattery,
                title: LocalizationProvider.text("notif.battery.full.title", language: language),
                message: LocalizationProvider.text("notif.battery.full.body", language: language),
                animationState: .happyHop,
                createdAt: now,
                durationSeconds: 10.0,
                canSnooze: false
            )
        }
    }
}
