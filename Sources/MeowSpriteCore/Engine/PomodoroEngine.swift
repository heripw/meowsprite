import Foundation
import Combine

public enum PomodoroPhase: Equatable, Sendable {
    case idle
    case focus(remainingSeconds: Int)
    case shortBreak(remainingSeconds: Int)
    case longBreak(remainingSeconds: Int)

    public var isRunningPhase: Bool {
        if case .idle = self { return false }
        return true
    }

    public var isFocusing: Bool {
        if case .focus = self { return true }
        return false
    }

    public var remainingSeconds: Int {
        switch self {
        case .idle: return 0
        case .focus(let s), .shortBreak(let s), .longBreak(let s): return s
        }
    }

    public var formattedBadge: String? {
        guard isRunningPhase else { return nil }
        let s = max(0, remainingSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

public enum PomodoroTransitionEvent: Equatable, Sendable {
    case startedFocus
    case completedFocus(isLongBreakNext: Bool)
    case completedBreak
}

@MainActor
public final class PomodoroEngine: ObservableObject {
    @Published public private(set) var phase: PomodoroPhase = .idle
    @Published public private(set) var isPaused: Bool = false
    @Published public private(set) var completedFocusSessions: Int = 0

    public var workMinutes: Int = 25
    public var shortBreakMinutes: Int = 5
    public var longBreakMinutes: Int = 15
    public var autoCycle: Bool = false

    public init(
        workMinutes: Int = 25,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        autoCycle: Bool = false
    ) {
        self.workMinutes = max(1, workMinutes)
        self.shortBreakMinutes = max(1, shortBreakMinutes)
        self.longBreakMinutes = max(1, longBreakMinutes)
        self.autoCycle = autoCycle
    }

    public func configure(from settings: AppSettings) {
        workMinutes = max(1, settings.pomodoroWorkMinutes)
        shortBreakMinutes = max(1, settings.pomodoroShortBreakMinutes)
        longBreakMinutes = max(1, settings.pomodoroLongBreakMinutes)
        autoCycle = settings.pomodoroAutoCycle
    }

    @discardableResult
    public func startFocus() -> PomodoroTransitionEvent {
        isPaused = false
        phase = .focus(remainingSeconds: workMinutes * 60)
        return .startedFocus
    }

    public func startShortBreak() {
        isPaused = false
        phase = .shortBreak(remainingSeconds: shortBreakMinutes * 60)
    }

    public func startLongBreak() {
        isPaused = false
        phase = .longBreak(remainingSeconds: longBreakMinutes * 60)
    }

    public func pause() {
        guard phase.isRunningPhase else { return }
        isPaused = true
    }

    public func resume() {
        guard phase.isRunningPhase else { return }
        isPaused = false
    }

    public func reset() {
        phase = .idle
        isPaused = false
    }

    @discardableResult
    public func skipPhase() -> PomodoroTransitionEvent? {
        switch phase {
        case .idle:
            return startFocus()
        case .focus:
            return finishFocusPhase()
        case .shortBreak, .longBreak:
            return finishBreakPhase()
        }
    }

    @discardableResult
    public func tick(seconds: Int = 1) -> PomodoroTransitionEvent? {
        guard !isPaused, seconds > 0 else { return nil }
        switch phase {
        case .idle:
            return nil
        case .focus(let remaining):
            let next = remaining - seconds
            if next <= 0 {
                return finishFocusPhase()
            }
            phase = .focus(remainingSeconds: next)
            return nil
        case .shortBreak(let remaining):
            let next = remaining - seconds
            if next <= 0 {
                return finishBreakPhase()
            }
            phase = .shortBreak(remainingSeconds: next)
            return nil
        case .longBreak(let remaining):
            let next = remaining - seconds
            if next <= 0 {
                return finishBreakPhase()
            }
            phase = .longBreak(remainingSeconds: next)
            return nil
        }
    }

    private func finishFocusPhase() -> PomodoroTransitionEvent {
        completedFocusSessions += 1
        let isLong = (completedFocusSessions % 4 == 0)
        if autoCycle {
            if isLong {
                phase = .longBreak(remainingSeconds: longBreakMinutes * 60)
            } else {
                phase = .shortBreak(remainingSeconds: shortBreakMinutes * 60)
            }
        } else {
            phase = .idle
        }
        return .completedFocus(isLongBreakNext: isLong)
    }

    private func finishBreakPhase() -> PomodoroTransitionEvent {
        if autoCycle {
            phase = .focus(remainingSeconds: workMinutes * 60)
        } else {
            phase = .idle
        }
        return .completedBreak
    }
}
