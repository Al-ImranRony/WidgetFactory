// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "WidgetFactoryCore",
    platforms: [
        .iOS(.v18),
        // macOS is declared so the unit tests run on the host with `swift test`,
        // without booting a simulator.
        .macOS(.v15),
    ],
    products: [
        .library(name: "WidgetFactoryCore", targets: ["WidgetFactoryCore"]),
    ],
    targets: [
        .target(name: "WidgetFactoryCore"),
        .testTarget(
            name: "WidgetFactoryCoreTests",
            dependencies: ["WidgetFactoryCore"]
        ),
    ]
)
