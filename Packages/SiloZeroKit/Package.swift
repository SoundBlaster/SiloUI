// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SiloZeroKit",
    platforms: [.iOS(.v17), .macOS(.v15)],
    products: [.library(name: "SiloZeroKit", targets: ["SiloZeroKit"])],
    dependencies: [
        .package(path: "../SiloCore"),
        .package(path: "../SiloPhosphor"),
        .package(url: "https://github.com/OskarGroth/ZeroKit.git",
                 revision: "0e538781e8ed2a2f09bf313a86cdb1373fa6563b")
    ],
    targets: [
        .target(name: "SiloZeroKit", dependencies: [
            "SiloCore", "SiloPhosphor", .product(name: "ZeroKitCore", package: "ZeroKit"),
            .product(name: "ZeroKitIOS", package: "ZeroKit", condition: .when(platforms: [.iOS])),
            .product(name: "ZeroKitMac", package: "ZeroKit", condition: .when(platforms: [.macOS]))
        ]),
        .testTarget(name: "SiloZeroKitTests", dependencies: ["SiloZeroKit", "SiloCore"])
    ]
)
