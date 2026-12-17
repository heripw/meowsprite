// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MeowSprite",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "MeowSpriteCore",
            targets: ["MeowSpriteCore"]
        ),
        .executable(
            name: "MeowSpriteApp",
            targets: ["MeowSpriteApp"]
        )
    ],
    targets: [
        .target(
            name: "MeowSpriteCore",
            path: "Sources/MeowSpriteCore",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .executableTarget(
            name: "MeowSpriteApp",
            dependencies: ["MeowSpriteCore"],
            path: "Sources/MeowSpriteApp",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .executableTarget(
            name: "MeowSpriteTests",
            dependencies: ["MeowSpriteCore"],
            path: "Tests/MeowSpriteTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
