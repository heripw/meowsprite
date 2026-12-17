import Foundation

public enum SmartThemePreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case work
    case study
    case gaming
    case chill
    case custom

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.work, .indonesian): return "Kerja (Work)"
        case (.work, .english): return "Work"
        case (.study, .indonesian): return "Belajar (Study)"
        case (.study, .english): return "Study"
        case (.gaming, .indonesian): return "Gaming / Fokus DND"
        case (.gaming, .english): return "Gaming / Focus DND"
        case (.chill, .indonesian): return "Santai (Chill / Playground)"
        case (.chill, .english): return "Chill / Playground"
        case (.custom, .indonesian): return "Kustom (Custom)"
        case (.custom, .english): return "Custom"
        }
    }

    public func descriptionText(language: AppLanguage) -> String {
        switch (self, language) {
        case (.work, .indonesian):
            return "Jalan di atas Dock, aktifkan Pomodoro, Kalender, Minum Air, serta monitor CPU & Baterai."
        case (.work, .english):
            return "Dock wanderer with Pomodoro, Calendar, Hydration, and CPU & Battery monitors enabled."
        case (.study, .indonesian):
            return "Duduk di pojok kanan bawah dengan Pomodoro, Istirahat Mata 20-20-20, dan Quote penyemangat."
        case (.study, .english):
            return "Bottom-right perch with Pomodoro, 20-20-20 Eye Rest, and motivational Daily Quotes."
        case (.gaming, .indonesian):
            return "Ukuran mungil di pojok, Ghost Mode tembus klik, senyap notifikasi non-kritis, hanya alert CPU/Baterai."
        case (.gaming, .english):
            return "Compact corner pet in Ghost Mode (click-through), suppressing non-urgent popups except CPU/Battery."
        case (.chill, .indonesian):
            return "Ikuti Kursor atau keliling bebas, zoomies aktif, cuaca real-time, quote harian, interaksi kursor penuh."
        case (.chill, .english):
            return "Playful cursor follow & zoomies, real-time weather animations, quotes, and full cursor play."
        case (.custom, .indonesian):
            return "Pengaturan disesuaikan manual sesuai preferensimu."
        case (.custom, .english):
            return "Manually customized configuration."
        }
    }

    public var symbolName: String {
        switch self {
        case .work: return "briefcase.fill"
        case .study: return "book.fill"
        case .gaming: return "gamecontroller.fill"
        case .chill: return "sparkles"
        case .custom: return "slider.horizontal.3"
        }
    }

    public func apply(to settings: inout AppSettings) {
        settings.activeSmartTheme = self
        switch self {
        case .work:
            settings.movementMode = .dockWanderer
            settings.ghostMode = false
            settings.catScale = 1.0
            settings.catOpacity = 1.0
            settings.zoomiesEnabled = false
            settings.pauseInFullscreen = false
            settings.politeStepAside = true
            settings.hydrationEnabled = true
            settings.stretchEnabled = true
            settings.eyeRestEnabled = true
            settings.calendarAlertsEnabled = true
            settings.systemMonitorEnabled = true
            settings.weatherEnabled = true
            settings.dailyQuoteEnabled = true
            settings.suppressNonUrgentBubbles = false
        case .study:
            settings.movementMode = .fixedCorner
            settings.fixedCorner = .bottomRight
            settings.ghostMode = false
            settings.catScale = 0.95
            settings.catOpacity = 0.95
            settings.zoomiesEnabled = false
            settings.pauseInFullscreen = false
            settings.hydrationEnabled = true
            settings.stretchEnabled = true
            settings.eyeRestEnabled = true
            settings.calendarAlertsEnabled = false
            settings.systemMonitorEnabled = true
            settings.weatherEnabled = false
            settings.dailyQuoteEnabled = true
            settings.suppressNonUrgentBubbles = false
        case .gaming:
            settings.movementMode = .fixedCorner
            settings.fixedCorner = .bottomRight
            settings.ghostMode = true
            settings.catScale = 0.75
            settings.catOpacity = 0.75
            settings.zoomiesEnabled = false
            settings.pauseInFullscreen = true
            settings.hydrationEnabled = false
            settings.stretchEnabled = false
            settings.eyeRestEnabled = false
            settings.calendarAlertsEnabled = false
            settings.systemMonitorEnabled = true
            settings.weatherEnabled = false
            settings.dailyQuoteEnabled = false
            settings.suppressNonUrgentBubbles = true
        case .chill:
            settings.movementMode = .followCursor
            settings.ghostMode = false
            settings.catScale = 1.1
            settings.catOpacity = 1.0
            settings.zoomiesEnabled = true
            settings.pauseInFullscreen = false
            settings.politeStepAside = false
            settings.hydrationEnabled = true
            settings.stretchEnabled = true
            settings.eyeRestEnabled = false
            settings.calendarAlertsEnabled = true
            settings.systemMonitorEnabled = true
            settings.weatherEnabled = true
            settings.dailyQuoteEnabled = true
            settings.suppressNonUrgentBubbles = false
        case .custom:
            break
        }
    }
}
