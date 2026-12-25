// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "nuimo-mac",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "NuimoCore"),
        .executableTarget(name: "NuimoMac", dependencies: ["NuimoCore"]),
        .testTarget(name: "NuimoCoreTests", dependencies: ["NuimoCore"]),
    ]
)
