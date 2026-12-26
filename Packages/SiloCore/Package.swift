// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SiloCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SiloCore", targets: ["SiloCore"])
    ],
    targets: [
        .target(name: "SiloCore"),
        .testTarget(name: "SiloCoreTests", dependencies: ["SiloCore"])
    ]
)
