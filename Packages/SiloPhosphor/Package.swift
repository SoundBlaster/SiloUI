// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SiloPhosphor",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SiloPhosphor", targets: ["SiloPhosphor"])],
    dependencies: [.package(path: "../SiloCore")],
    targets: [
        .target(name: "SiloPhosphor", dependencies: ["SiloCore"]),
        .testTarget(name: "SiloPhosphorTests", dependencies: ["SiloPhosphor"])
    ]
)
