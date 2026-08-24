// swift-tools-version: 6.0
import PackageDescription

let wasmFeatures: [SwiftSetting] = [
    .enableExperimentalFeature("Extern"),
    .enableExperimentalFeature("Expose"),
]

let package = Package(
    name: "swift-ui-wasm",
    products: [
        // Exposed as a library so a template can be compiled in an isolated
        // throwaway package with its own build directory -- which is also how
        // a real consumer would depend on the shim.
        .library(name: "SwiftUI", targets: ["SwiftUI"]),
        .executable(name: "Playground", targets: ["Playground"]),
        .executable(name: "MyApp", targets: ["MyApp"]),
    ],
    targets: [
        // A target literally named `SwiftUI`, so user source containing a bare
        // `import SwiftUI` resolves here when built for wasm, and to Apple's
        // real SwiftUI when the same files are built for iOS. (A1, validated.)
        .target(name: "SwiftUI", path: "Sources/SwiftUI", swiftSettings: wasmFeatures),

        // The live-edited app driven by the browser playground.
        .executableTarget(name: "Playground", dependencies: ["SwiftUI"],
                          path: "Playground/Sources", swiftSettings: wasmFeatures),

        // M0 round-trip probe. Probes/M0/Shared is also compiled verbatim by
        // Probes/M0/MyApp.xcodeproj against Apple's SwiftUI. Do not diverge.
        .executableTarget(name: "MyApp", dependencies: ["SwiftUI"],
                          path: "Probes/M0/Shared", swiftSettings: wasmFeatures),
    ]
)
