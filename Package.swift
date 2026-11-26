// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AutocompleteLab",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "AutocompleteLab",
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
