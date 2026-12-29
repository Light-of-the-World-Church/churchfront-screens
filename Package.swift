// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CueScreens",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "CueScreens", targets: ["CueScreens"]),
        .executable(name: "cuescreens-mcp", targets: ["CueScreensMCP"]),
    ],
    targets: [
        .target(name: "ScreensIdentity"),
        // The Claude connector: a stdio MCP server that forwards to the app.
        .executableTarget(
            name: "CueScreensMCP",
            dependencies: ["ScreensIdentity"],
            path: "Sources/CueScreensMCP",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // Blackmagic DeckLink output. Compiles a real driver when the Desktop
        // Video SDK headers are in Vendor/DeckLinkSDK/include, a stub otherwise.
        .target(
            name: "DeckLinkBridge",
            path: "Sources/DeckLinkBridge",
            cxxSettings: [.headerSearchPath("../../Vendor/DeckLinkSDK/include")],
            linkerSettings: [.linkedFramework("CoreFoundation")]
        ),
        // NDI in and out, by loading the NDI runtime at run time (no SDK to build).
        .target(name: "NDIBridge", path: "Sources/NDIBridge"),
        // Ours: Syphon out, from parts of the Syphon framework (BSD, Sources/SyphonBridge/Syphon/License.txt).
        .target(
            name: "SyphonBridge", path: "Sources/SyphonBridge",
            exclude: ["Syphon/License.txt", "Syphon/README.md"],
            cSettings: [.headerSearchPath("."), .unsafeFlags(["-include", "Syphon/Syphon_Prefix.pch"])],     // its own prefix: Cocoa for the Objective-C files only
            linkerSettings: [.linkedFramework("Cocoa"), .linkedFramework("IOSurface")]
        ),
        .executableTarget(
            name: "CueScreens",
            dependencies: ["DeckLinkBridge", "NDIBridge", "SyphonBridge", "ScreensIdentity"],
            path: "Sources/CueScreens",
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [
                .linkedFramework("CoreMIDI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Network"),
            ]
        ),
    ]
)
