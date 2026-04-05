// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MDKanban",
    platforms: [.macOS(.v15)],
    targets: [
        .target(
            name: "MDKanbanCore",
            path: "Sources/MDKanbanCore"
        ),
        .executableTarget(
            name: "MDKanban",
            dependencies: ["MDKanbanCore"],
            path: "Sources/MDKanban",
            resources: [
                .process("Assets.xcassets"),
                .copy("Resources/AppIcon.icns"),
            ]
        ),
        .testTarget(
            name: "MDKanbanTests",
            dependencies: ["MDKanbanCore"],
            path: "Tests/MDKanbanTests"
        ),
    ]
)
