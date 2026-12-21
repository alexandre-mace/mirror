// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "mirror",
    platforms: [.macOS("14.4")],
    products: [
        .library(name: "MirrorKit", targets: ["MirrorKit"]),
        .executable(name: "Mirror", targets: ["Mirror"]),
    ],
    targets: [
        .target(name: "MirrorKit"),
        .executableTarget(name: "Mirror", dependencies: ["MirrorKit"]),
    ]
)
