// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "LyricBar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LyricBar", targets: ["LyricBar"])
    ],
    dependencies: [
        // Music player integration
        .package(url: "https://github.com/ddddxxx/MusicPlayer.git", from: "0.8.0"),
        // Auto Layout helper
        .package(url: "https://github.com/SnapKit/SnapKit.git", from: "5.7.0"),
        // Keyboard shortcuts
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts.git", from: "2.0.0"),
        // UserDefaults wrapper
        .package(url: "https://github.com/sindresorhus/Defaults.git", from: "8.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "LyricBar",
            dependencies: [
                .product(name: "MusicPlayer", package: "MusicPlayer"),
                "SnapKit",
                "KeyboardShortcuts",
                "Defaults",
            ],
            path: "Sources/LyricBar",
            resources: [
                .process("Resources")
            ],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-framework", "-Xlinker", "MediaRemote"],
                             .when(platforms: [.macOS]))
            ]
        )
    ]
)
