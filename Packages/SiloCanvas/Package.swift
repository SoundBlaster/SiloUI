// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SiloCanvas",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SiloCanvas", targets: ["SiloCanvas"])
    ],
    dependencies: [
        .package(path: "../SiloCore")
    ],
    targets: [
        .target(name: "SiloCanvas", dependencies: ["SiloCore"]),
        .testTarget(name: "SiloCanvasTests", dependencies: ["SiloCanvas", "SiloCore"])
    ]
)
