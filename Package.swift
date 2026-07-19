// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Plumb",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Plumb",
            path: "Sources/Plumb"
        ),
    ]
)
