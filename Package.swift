// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LinuxCast",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "CastCore"),
        .executableTarget(name: "LinuxCast", dependencies: ["CastCore"]),
        .testTarget(name: "CastCoreTests", dependencies: ["CastCore"]),
        .testTarget(
            name: "LinuxCastTests",
            dependencies: ["LinuxCast", "CastCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
