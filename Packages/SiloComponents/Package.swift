// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SiloComponents",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SiloComponents", targets: ["SiloComponents"])],
    dependencies: [.package(path: "../SiloCore")],
    targets: [
        .target(name: "SiloComponents", dependencies: ["SiloCore"]),
        .testTarget(name: "SiloComponentsTests", dependencies: ["SiloComponents"])
    ]
)
