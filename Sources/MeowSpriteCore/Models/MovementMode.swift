import Foundation

public enum CatFacingDirection: String, Codable, Equatable, Sendable {
    case left
    case right

    public var sign: Double {
        self == .right ? 1.0 : -1.0
    }
}

public enum MovementMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case followCursor
    case dockWanderer
    case freeRoam
    case fixedCorner

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.followCursor, .indonesian): return "Ikuti Kursor (Follow Cursor)"
        case (.followCursor, .english): return "Follow Cursor"
        case (.dockWanderer, .indonesian): return "Jalan di Atas Dock"
        case (.dockWanderer, .english): return "Bottom / Dock Wanderer"
        case (.freeRoam, .indonesian): return "Keliling Bebas (Free Roam)"
        case (.freeRoam, .english): return "Free Roam"
        case (.fixedCorner, .indonesian): return "Duduk di Pojok (Fixed Corner)"
        case (.fixedCorner, .english): return "Fixed Corner / Perch"
        }
    }

    public func subtitle(language: AppLanguage) -> String {
        switch (self, language) {
        case (.followCursor, .indonesian): return "Kucing mengikuti kursor & berhenti manis di sampingnya"
        case (.followCursor, .english): return "Cat follows your pointer and rests gently beside it"
        case (.dockWanderer, .indonesian): return "Patroli, duduk, dan tidur di sepanjang tepi bawah layar"
        case (.dockWanderer, .english): return "Walks, naps, and plays along the bottom above your Dock"
        case (.freeRoam, .indonesian): return "Berkeliling bebas di seluruh area desktop"
        case (.freeRoam, .english): return "Wanders freely across the entire screen"
        case (.fixedCorner, .indonesian): return "Tenang di pojok layar, ideal saat fokus kerja"
        case (.fixedCorner, .english): return "Stays cozy in a chosen corner for distraction-free focus"
        }
    }
}

public enum ScreenCorner: String, CaseIterable, Codable, Identifiable, Sendable {
    case bottomRight
    case bottomLeft
    case topRight
    case topLeft

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.bottomRight, .indonesian): return "Kanan Bawah"
        case (.bottomRight, .english): return "Bottom Right"
        case (.bottomLeft, .indonesian): return "Kiri Bawah"
        case (.bottomLeft, .english): return "Bottom Left"
        case (.topRight, .indonesian): return "Kanan Atas"
        case (.topRight, .english): return "Top Right"
        case (.topLeft, .indonesian): return "Kiri Atas"
        case (.topLeft, .english): return "Top Left"
        }
    }
}
