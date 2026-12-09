// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ManyClaudes",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "ManyClaudes",
            path: "Sources/ManyClaudes",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
