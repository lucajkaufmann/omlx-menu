// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OMLXMenu",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "OMLXMenu"),
        .testTarget(name: "OMLXMenuTests", dependencies: ["OMLXMenu"]),
    ],
    swiftLanguageModes: [.v5]
)
