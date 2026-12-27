// swift-tools-version: 5.10
import Foundation
import PackageDescription

let packageRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let projectMInclude = "\(packageRoot)/vendor/projectm-install/include"
let projectMLib = "\(packageRoot)/vendor/projectm-install/lib"

let package = Package(
    name: "TrippyVisualizer",
    platforms: [
        .macOS("14.2")
    ],
    products: [
        .executable(name: "TrippyVisualizer", targets: ["TrippyVisualizer"]),
        .library(name: "AudioDSP", targets: ["AudioDSP"])
    ],
    targets: [
        .target(
            name: "CProjectM",
            path: "Sources/CProjectM",
            publicHeadersPath: "include",
            cSettings: [
                .unsafeFlags(["-I\(projectMInclude)"])
            ],
            linkerSettings: [
                .unsafeFlags(["-L\(projectMLib)"]),
                .linkedLibrary("projectM-4"),
                .linkedFramework("OpenGL")
            ]
        ),
        .target(
            name: "AudioDSP",
            path: "Sources/AudioDSP",
            linkerSettings: [
                .linkedFramework("Accelerate")
            ]
        ),
        .executableTarget(
            name: "TrippyVisualizer",
            dependencies: ["CProjectM", "AudioDSP"],
            path: "Sources/TrippyVisualizer",
            swiftSettings: [
                .unsafeFlags(["-Xcc", "-I\(projectMInclude)", "-Xcc", "-DGL_SILENCE_DEPRECATION"])
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-L\(projectMLib)",
                    "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks",
                    "-Xlinker", "-rpath", "-Xlinker", projectMLib
                ]),
                .linkedLibrary("projectM-4"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("OpenGL")
            ]
        ),
        .testTarget(
            name: "AudioDSPTests",
            dependencies: ["AudioDSP"],
            path: "Tests/AudioDSPTests",
            swiftSettings: [
                .unsafeFlags(["-Xcc", "-DGL_SILENCE_DEPRECATION"])
            ],
            linkerSettings: [
                .linkedFramework("OpenGL")
            ]
        )
    ]
)
