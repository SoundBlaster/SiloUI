// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "JudicialFeature",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "JudicialFeature", targets: ["JudicialFeature"])],
    dependencies: [.package(path: "../CitizenRecordFeature")],
    targets: [
        .target(name: "JudicialFeature", dependencies: ["CitizenRecordFeature"]),
        .testTarget(name: "JudicialFeatureTests", dependencies: ["JudicialFeature"])
    ]
)
