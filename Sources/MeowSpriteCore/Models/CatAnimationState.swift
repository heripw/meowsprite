import Foundation

public enum CatProp: String, Codable, Equatable, Sendable {
    case waterCup
    case sweatband
    case studyGlasses
    case confetti
    case sunglasses
    case umbrella
    case scarf
    case cardboardBox
    case lowBatteryPlug
    case lightningAura
    case handFan
    case bellCard
    case heartStar
    case nightcap
}

public enum CatAnimationState: String, CaseIterable, Codable, Identifiable, Sendable {
    // Base & autonomous
    case idleSit
    case walk
    case trot
    case grooming
    case stretch
    case yawnAndCurl
    case sleepZzz
    case zoomies
    case peekCorner

    // Cursor interactive
    case cursorBat
    case buttWiggle
    case pounce
    case runChase
    case pettedPurr
    case draggedDangle
    case fallGravity
    case happyHop

    // Contextual notifications & visits
    case hydrateDrink
    case stretchExercise
    case focusStudy
    case celebrateConfetti
    case weatherSunny
    case weatherRainy
    case weatherSnowy
    case weatherStormy
    case batteryLowTired
    case batteryCharging
    case cpuOverheat
    case calendarAlert
    case quoteBubble
    case guestWave

    public var id: String { rawValue }

    public var isMoving: Bool {
        switch self {
        case .walk, .trot, .runChase, .pounce, .zoomies, .fallGravity:
            return true
        default:
            return false
        }
    }

    public var preferredFPS: Int {
        switch self {
        case .sleepZzz:
            return 12
        case .idleSit, .peekCorner, .weatherSunny, .focusStudy, .batteryLowTired:
            return 24
        default:
            return 60
        }
    }

    public var isLooping: Bool {
        switch self {
        case .pounce, .happyHop, .buttWiggle, .stretch, .yawnAndCurl:
            return false
        default:
            return true
        }
    }

    public var defaultDuration: TimeInterval {
        switch self {
        case .buttWiggle: return 0.45
        case .pounce: return 0.55
        case .happyHop: return 0.9
        case .stretch: return 2.4
        case .grooming: return 3.2
        case .yawnAndCurl: return 1.8
        case .zoomies: return 2.8
        case .pettedPurr: return 2.5
        case .celebrateConfetti: return 5.0
        case .guestWave: return 6.0
        default: return 4.0
        }
    }

    public var contextualProp: CatProp? {
        switch self {
        case .hydrateDrink: return .waterCup
        case .stretchExercise: return .sweatband
        case .focusStudy: return .studyGlasses
        case .celebrateConfetti: return .confetti
        case .weatherSunny: return .sunglasses
        case .weatherRainy: return .umbrella
        case .weatherSnowy: return .scarf
        case .weatherStormy: return .cardboardBox
        case .batteryLowTired: return .lowBatteryPlug
        case .batteryCharging: return .lightningAura
        case .cpuOverheat: return .handFan
        case .calendarAlert: return .bellCard
        case .quoteBubble: return .heartStar
        case .yawnAndCurl, .sleepZzz: return .nightcap
        default: return nil
        }
    }

    public var studioSlot: SpriteStudioSlot {
        switch self {
        case .walk, .trot, .runChase, .pounce, .zoomies:
            return .walk
        case .pettedPurr, .happyHop, .cursorBat, .draggedDangle, .guestWave:
            return .click
        case .sleepZzz, .yawnAndCurl:
            return .sleep
        case .hydrateDrink, .stretchExercise, .focusStudy, .celebrateConfetti,
             .weatherSunny, .weatherRainy, .weatherSnowy, .weatherStormy,
             .batteryLowTired, .batteryCharging, .cpuOverheat, .calendarAlert, .quoteBubble:
            return .alert
        default:
            return .idle
        }
    }
}

public enum SpriteStudioSlot: String, CaseIterable, Codable, Identifiable, Sendable {
    case idle
    case walk
    case click
    case alert
    case sleep

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.idle, .indonesian): return "Diam (Idle)"
        case (.idle, .english): return "Idle"
        case (.walk, .indonesian): return "Jalan / Lari (Walk)"
        case (.walk, .english): return "Walk / Run"
        case (.click, .indonesian): return "Interaksi / Klik (Click)"
        case (.click, .english): return "Interact / Click"
        case (.alert, .indonesian): return "Notifikasi (Alert)"
        case (.alert, .english): return "Notification Alert"
        case (.sleep, .indonesian): return "Tidur (Sleep)"
        case (.sleep, .english): return "Sleep"
        }
    }
}
