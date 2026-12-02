// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Mumble",
    platforms: [.macOS("26.0")],
    targets: [
        .target(name: "MumbleCore"),
        .executableTarget(name: "Mumble", dependencies: ["MumbleCore"]),
        .testTarget(name: "MumbleCoreTests", dependencies: ["MumbleCore"]),
    ],
    swiftLanguageModes: [.v5]
)
