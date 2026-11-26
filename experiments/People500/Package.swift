// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "People500",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "People500", swiftSettings: [.defaultIsolation(MainActor.self)]),
    ]
)
