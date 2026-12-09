// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KeyEditor",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure logic: tap detection, settings, the system shortcut. No UI, no live events.
        .target(name: "KeyEditorCore"),
        // Menu-bar app shell: event tap, input-source switching, windows.
        .executableTarget(name: "KeyEditor", dependencies: ["KeyEditorCore"]),
        .testTarget(name: "KeyEditorCoreTests", dependencies: ["KeyEditorCore"]),
    ]
)
