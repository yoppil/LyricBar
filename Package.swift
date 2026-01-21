// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/.

import PackageDescription

let package = Package(
    name: "LyricBar",
    platforms: [
        .macOS(.v26)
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
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
