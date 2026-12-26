// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "MessagePreviewFeature",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MessagePreviewFeature", targets: ["MessagePreviewFeature"])
    ],
    targets: [
        .target(name: "MessagePreviewFeature"),
        .testTarget(name: "MessagePreviewFeatureTests", dependencies: ["MessagePreviewFeature"])
    ]
)
