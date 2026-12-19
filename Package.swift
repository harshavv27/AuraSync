// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AuraSync",
    platforms: [.macOS(.v13)],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .executableTarget(
            name: "AuraSync",
            path: ".",
            exclude: ["dist", "scripts", "ML", "Tests", "DesktopTest.swift", "GenreTest.swift", "README.md", "Wallpapers/README.txt", "Wallpapers/Wallpapers"],
            sources: ["Sources/AuraSync"],
            resources: [
                .copy("Wallpapers/classical"), .copy("Wallpapers/hip-hop"),
                .copy("Wallpapers/indie-chill"), .copy("Wallpapers/pop"), .copy("Wallpapers/rock")
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
        .testTarget(
            name: "AuraSyncTests",
            dependencies: ["AuraSync"],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
    ]
)
