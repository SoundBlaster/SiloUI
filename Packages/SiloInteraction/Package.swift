// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SiloInteraction",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SiloInteraction", targets: ["SiloInteraction"]),
        .library(name: "SiloSwiftUI", targets: ["SiloSwiftUI"])
    ],
    dependencies: [.package(path: "../SiloComponents")],
    targets: [
        .target(name: "SiloInteraction", dependencies: ["SiloComponents"]),
        .target(name: "SiloSwiftUI", dependencies: ["SiloInteraction", "SiloComponents"]),
        .testTarget(name: "SiloInteractionTests", dependencies: ["SiloInteraction", "SiloComponents"])
    ]
)
