// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "CitizenRecordFeature",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "CitizenRecordFeature", targets: ["CitizenRecordFeature"])
    ],
    targets: [
        .target(name: "CitizenRecordFeature"),
        .testTarget(name: "CitizenRecordFeatureTests", dependencies: ["CitizenRecordFeature"])
    ]
)
