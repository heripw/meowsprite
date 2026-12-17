import Foundation

public struct CatCoatPalette: Equatable, Sendable {
    public let coatPrimary: RGBAColor
    public let coatSecondary: RGBAColor
    public let coatStripe: RGBAColor
    public let bellyAndPaws: RGBAColor
    public let innerEarAndNose: RGBAColor
    public let cheekBlush: RGBAColor
    public let eyeIris: RGBAColor
    public let outline: RGBAColor
    public let hasTabbyStripes: Bool

    public init(
        coatPrimary: RGBAColor,
        coatSecondary: RGBAColor,
        coatStripe: RGBAColor,
        bellyAndPaws: RGBAColor,
        innerEarAndNose: RGBAColor,
        cheekBlush: RGBAColor,
        eyeIris: RGBAColor,
        outline: RGBAColor,
        hasTabbyStripes: Bool
    ) {
        self.coatPrimary = coatPrimary
        self.coatSecondary = coatSecondary
        self.coatStripe = coatStripe
        self.bellyAndPaws = bellyAndPaws
        self.innerEarAndNose = innerEarAndNose
        self.cheekBlush = cheekBlush
        self.eyeIris = eyeIris
        self.outline = outline
        self.hasTabbyStripes = hasTabbyStripes
    }
}

public enum CatColorTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case white
    case orange
    case lightGray

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.white, .indonesian): return "Putih (Snowy White)"
        case (.white, .english): return "White (Snowy White)"
        case (.orange, .indonesian): return "Orange (Ginger Tabby)"
        case (.orange, .english): return "Orange (Ginger Tabby)"
        case (.lightGray, .indonesian): return "Abu-abu Muda (Silver)"
        case (.lightGray, .english): return "Light Gray (Silver)"
        }
    }

    public func shortName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.white, .indonesian): return "Putih"
        case (.white, .english): return "White"
        case (.orange, _): return "Orange"
        case (.lightGray, .indonesian): return "Abu-abu Muda"
        case (.lightGray, .english): return "Light Gray"
        }
    }

    public var palette: CatCoatPalette {
        switch self {
        case .white:
            return CatCoatPalette(
                coatPrimary: RGBAColor(hex: "#FFFFFF"),
                coatSecondary: RGBAColor(hex: "#E9EEF5"),
                coatStripe: RGBAColor(hex: "#DCE3EE"),
                bellyAndPaws: RGBAColor(hex: "#FFFFFF"),
                innerEarAndNose: RGBAColor(hex: "#FFB5C5"),
                cheekBlush: RGBAColor(hex: "#FF9EB5", alpha: 0.45),
                eyeIris: RGBAColor(hex: "#5CC8FF"),
                outline: RGBAColor(hex: "#57606F"),
                hasTabbyStripes: false
            )
        case .orange:
            return CatCoatPalette(
                coatPrimary: RGBAColor(hex: "#FF9F43"),
                coatSecondary: RGBAColor(hex: "#F38220"),
                coatStripe: RGBAColor(hex: "#D35400"),
                bellyAndPaws: RGBAColor(hex: "#FFF4E3"),
                innerEarAndNose: RGBAColor(hex: "#FF949E"),
                cheekBlush: RGBAColor(hex: "#FF6B81", alpha: 0.40),
                eyeIris: RGBAColor(hex: "#44BD32"),
                outline: RGBAColor(hex: "#6E3B16"),
                hasTabbyStripes: true
            )
        case .lightGray:
            return CatCoatPalette(
                coatPrimary: RGBAColor(hex: "#D2DAE2"),
                coatSecondary: RGBAColor(hex: "#B8C3CE"),
                coatStripe: RGBAColor(hex: "#95A5B5"),
                bellyAndPaws: RGBAColor(hex: "#F5F7FA"),
                innerEarAndNose: RGBAColor(hex: "#FFB8C6"),
                cheekBlush: RGBAColor(hex: "#FFA4B6", alpha: 0.40),
                eyeIris: RGBAColor(hex: "#F7B731"),
                outline: RGBAColor(hex: "#485460"),
                hasTabbyStripes: true
            )
        }
    }
}

public enum CollarStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case none
    case redCollarBell
    case blueRibbon
    case pinkBowTie
    case greenBandana

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.none, .indonesian): return "Tanpa Kalung"
        case (.none, .english): return "None"
        case (.redCollarBell, .indonesian): return "Kalung Merah & Lonceng"
        case (.redCollarBell, .english): return "Red Collar & Bell"
        case (.blueRibbon, .indonesian): return "Pita Biru"
        case (.blueRibbon, .english): return "Blue Ribbon"
        case (.pinkBowTie, .indonesian): return "Dasi Kupu-kupu Pink"
        case (.pinkBowTie, .english): return "Pink Bow Tie"
        case (.greenBandana, .indonesian): return "Bandana Hijau"
        case (.greenBandana, .english): return "Green Bandana"
        }
    }
}

public enum HeadwearStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case none
    case roundGlasses
    case partyHat
    case cozyBeanie
    case flowerCrown

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.none, .indonesian): return "Tanpa Topi/Aksesoris"
        case (.none, .english): return "None"
        case (.roundGlasses, .indonesian): return "Kacamata Bulat"
        case (.roundGlasses, .english): return "Round Glasses"
        case (.partyHat, .indonesian): return "Topi Pesta"
        case (.partyHat, .english): return "Party Hat"
        case (.cozyBeanie, .indonesian): return "Kupluk Hangat"
        case (.cozyBeanie, .english): return "Cozy Beanie"
        case (.flowerCrown, .indonesian): return "Mahkota Bunga"
        case (.flowerCrown, .english): return "Flower Crown"
        }
    }
}

public struct CatAccessoryConfig: Codable, Equatable, Sendable {
    public var collarStyle: CollarStyle
    public var headwear: HeadwearStyle
    public var pixelArtMode: Bool

    public init(
        collarStyle: CollarStyle = .redCollarBell,
        headwear: HeadwearStyle = .none,
        pixelArtMode: Bool = false
    ) {
        self.collarStyle = collarStyle
        self.headwear = headwear
        self.pixelArtMode = pixelArtMode
    }
}
