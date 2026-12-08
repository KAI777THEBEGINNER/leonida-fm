// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GTAVIRadioCore",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "GTAVIRadioCore",
            targets: ["GTAVIRadioCore"]
        )
    ],
    targets: [
        .target(
            name: "GTAVIRadioCore",
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .testTarget(
            name: "GTAVIRadioCoreTests",
            dependencies: ["GTAVIRadioCore"]
        )
    ]
)
