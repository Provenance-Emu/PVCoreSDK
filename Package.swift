// swift-tools-version:6.0
import PackageDescription

private var products: [Product] = []
private var targets: [Target] = []

/// Keep includes and resources relative to their original targets.
@MainActor private func add(_ directory: String, _ group: [Target]) {
    for target in group {
        let root = target.type == .test ? "Tests" : "Sources"
        let relative = target.path ?? "\(root)/\(target.name)"
        target.path = "\(directory)/\(relative)"
        if ["PVCoreAudio", "PVCoreAudioTests"].contains(target.name) {
            target.swiftSettings = [.swiftLanguageMode(.v5)]
        }
    }
    targets += group
}

// MARK: - PVObjCUtils

products += [
        // Products define the executables and libraries a package produces, and make them visible to other packages.
        .library(
            name: "PVObjCUtils",
            targets: ["PVObjCUtils"]),
        .library(
            name: "PVObjCUtils-Dynamic",
            type: .dynamic,
            targets: ["PVObjCUtils"]),
        .library(
            name: "PVObjCUtils-Static",
            type: .static,
            targets: ["PVObjCUtils"])
    ]
add("PVObjCUtils", [
        // MARK: - PVObjCUtils
        .target(
            name: "PVObjCUtils"
        )
    ])

// MARK: - PVCheevos

products += [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "PVCheevos",
            type: .dynamic,
            targets: ["PVCheevos"]),
        .executable(
            name: "ra-cli",
            targets: ["RetroAchievementsCLI"]),
    ]
add("PVCheevos", [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "PVCheevos"),
        .executableTarget(
            name: "RetroAchievementsCLI",
            dependencies: ["PVCheevos"]),
        .testTarget(
            name: "PVCheevosTests",
            dependencies: ["PVCheevos"]
        ),
    ])

// MARK: - PVSettings

products += [
        .library(
            name: "PVSettings",
            targets: ["PVSettings"]),
    ]
add("PVSettings", [
        // MARK: - PVSupport
        .target(
            name: "PVSettings",
            dependencies: [
                "PVLogging",
                "Defaults"
            ]
        ),

        .testTarget(
            name: "PVSettingsTests",
            dependencies: ["PVSettings"]
        )
    ])

// MARK: - PVSupport

#if os(Linux)
let platformDeps: [Package.Dependency] = []
let platformTargetDeps: [Target.Dependency] = []
let gamepadKitDeps: [Target.Dependency] = []
#else
let platformDeps: [Package.Dependency] = [
    /// Synthesized extended gamepad for pads the system exposes without one, shared with iFly and iCube.
    .package(url: "https://github.com/Provenance-Emu/GamepadKit.git", .exact("0.4.2"))
]
/// GamepadKit ships iOS, tvOS, Mac Catalyst and macOS slices; its code here is behind `canImport(UIKit)`.
let gamepadKitDeps: [Target.Dependency] = [
    .product(name: "GamepadKit", package: "GamepadKit",
             condition: .when(platforms: [.iOS, .tvOS, .macCatalyst, .macOS]))
]
let platformTargetDeps: [Target.Dependency] = ["PVSettings"] + gamepadKitDeps
#endif

products += [
        .library(
            name: "PVSupport",
            targets: ["PVSupport"]),
        .library(
            name: "PVSupport-Dynamic",
            type: .dynamic,
            targets: ["PVSupport"]),
        .library(
            name: "PVSupport-Static",
            type: .static,
            targets: ["PVSupport"]),
    ]
add("PVSupport", [
        // MARK: - PVSupport
        .target(
            name: "PVSupport",
            dependencies: [
                "PVLogging",
            ] + platformTargetDeps,
            resources: [
                .process("Resources/AHAP/"),
                .copy("PrivacyInfo.xcprivacy")
            ],
            cSettings: [
                .define("GLES_SILENCE_DEPRECATION", to: "1"),
                .define("NONJAILBROKEN", to: "1", .when(configuration: .release)),
            ],
            swiftSettings: [
                .define("GLES_SILENCE_DEPRECATION"),
                .define("NONJAILBROKEN", .when(configuration: .release)),
            ],
            linkerSettings: [
                .linkedFramework("UIKit", .when(platforms: [.iOS, .tvOS, .macCatalyst])),
                .linkedFramework("WatchKit", .when(platforms: [.watchOS]))
            ]
        ),

        .testTarget(
            name: "PVSupportTests",
            dependencies: ["PVSupport"] + gamepadKitDeps
        )
    ])

// MARK: - PVPrimitives

products += [
        // Products define the executables and libraries a package produces, and make them visible to other packages.
        .library(
            name: "PVPrimitives",
            targets: ["PVPrimitives"]
        )
    ]
add("PVPrimitives", [
        .target(
            name: "PVPrimitives",
            dependencies: ["PVSupport", "PVLogging", "PVHashing", "PVPlists"]
        ),
        // MARK: ------------ Tests ------------
        .testTarget(
            name: "PVPrimitivesTests",
            dependencies: [
                "PVPrimitives",
                .product(name: "PVSystems", package: "PVSystems")
            ]
        )
    ])

// MARK: - PVAudio

#if os(Linux)
let privacyResource: [Resource] = []
#else
let privacyResource: [Resource] = [.copy("PrivacyInfo.xcprivacy")]
#endif

products += [
        .library(
            name: "PVAudio",
            targets: ["PVAudio"]),
        .library(
            name: "RingBuffer",
            targets: ["RingBuffer"]),
         .library(
             name: "PVAudio-Dynamic",
             type: .dynamic,
             targets: ["PVAudio"]),
         .library(
             name: "PVAudio-Static",
             type: .static,
             targets: ["PVAudio"])
    ]
add("PVAudio", [
        // MARK: - PVAudio
        .target(
            name: "PVAudio",
            dependencies: [
                "RingBuffer",
                "PVRingBuffer",
                "AppleRingBuffer",
                "OERingBuffer",
                "CARingBuffer",
                "PVLogging"
            ],
            resources: privacyResource
        ),
        // MARK: - RingBuffer Protocol
        .target(
            name: "RingBuffer",
            dependencies: [
                "PVLogging"
            ],
            resources: privacyResource
        ),
        // MARK: - PVRingBuffer
        .target(
            name: "PVRingBuffer",
            dependencies: [
                "RingBuffer",
                "PVLogging",
                .product(name: "Atomics", package: "swift-atomics")
            ],
            path: "Sources/Ring Buffers/PVRingBuffer",
            resources: privacyResource
        ),
        // MARK: - AppleRingBuffer
        .target(
            name: "AppleRingBuffer",
            dependencies: [
                "RingBuffer",
                "PVLogging"
            ],
            path: "Sources/Ring Buffers/AppleRingBuffer",
            resources: privacyResource
        ),
        // MARK: - OERingBuffer
        .target(
            name: "OERingBuffer",
            dependencies: [
                "RingBuffer",
                "PVLogging"
            ],
            path: "Sources/Ring Buffers/OERingBuffer",
            resources: privacyResource
        ),
        // MARK: - CARingBuffer
        .target(
            name: "CARingBuffer",
            dependencies: [
                "RingBuffer",
                "PVLogging"
            ],
            path: "Sources/Ring Buffers/CARingBuffer",
            resources: privacyResource
        ),
        // MARK: - Tests
        .testTarget(
            name: "PVAudioTests",
            dependencies: ["PVAudio", "OERingBuffer", "PVRingBuffer", "AppleRingBuffer"]
        )
    ])

// MARK: - PVCoreBridge

products += [
        .library(
            name: "PVCoreBridge",
            targets: ["PVCoreBridge"]),
        .library(
            name: "PVCoreBridge-Dynamic",
            type: .dynamic,
            targets: ["PVCoreBridge"]),
        .library(
            name: "PVCoreBridge-Static",
            type: .static,
            targets: ["PVCoreBridge"]),
        // ObjC-compatible forward declarations — import in .h files
        .library(
            name: "PVCoreBridgeTypes",
            targets: ["PVCoreBridgeTypes"]),
    ]
add("PVCoreBridge", [
        .target(
            name: "PVCoreBridge",
            dependencies: [
                .product(name: "PVSystems", package: "PVSystems"),
                "PVAudio",
                "PVLogging",
                "PVPlists",
                "PVObjCUtils",
                "PVPrimitives",
                "PVSettings",
                "Defaults"
        //                "SwiftMacros"
            ],
            resources: [.copy("PrivacyInfo.xcprivacy")],
            cSettings: [
                .define("GL_SILENCE_DEPRECATION", to: "1"),
                .define("GLES_SILENCE_DEPRECATION", to: "1"),
                .define("CI_SILENCE_GL_DEPRECATION", to: "1")
            ],
            swiftSettings: [
                .define("USE_OPENGL", .when(platforms: [.macCatalyst, .macOS])),
                .define("USE_OPENGLES", .when(platforms: [.iOS, .tvOS, .visionOS])),
                .define("USE_METAL", .when(platforms: [.macCatalyst, .macOS])),
                .define("USE_EFFECT", .when(platforms: [.iOS, .tvOS, .visionOS, .macCatalyst])),
                .define("GL_SILENCE_DEPRECATION"),
                .define("GLES_SILENCE_DEPRECATION"),
                .define("CI_SILENCE_GL_DEPRECATION")
            ],
            linkerSettings: [
                // CoreMIDI is available on iOS, tvOS, macOS, Catalyst, and visionOS.
                // watchOS does not ship CoreMIDI; all usage is guarded with
                // `#if canImport(CoreMIDI)` in source files.
                .linkedFramework("CoreMIDI",
                    .when(platforms: [.iOS, .tvOS, .macOS, .macCatalyst, .visionOS]))
            ]
        ),

//        .target(
//            name: "PVCoreObjCBridge",
//            dependencies: [
//                "PVLogging",
//                "PVCoreBridge",
//                "PVObjCUtils"
//            ],
//            cSettings: [
//                .unsafeFlags(["-fmodules", "-fcxx-modules"])
//            ]
//        ),


        // Pure ObjC header target — forward-declares all @objc types from PVCoreBridge.
        // ObjC .h files can `#import <PVCoreBridgeTypes/PVCoreBridgeTypes.h>` or `@import PVCoreBridgeTypes;`
        // then `@import PVCoreBridge;` in .m/.mm files for full definitions.
        .target(
            name: "PVCoreBridgeTypes",
            dependencies: [],
            publicHeadersPath: "include"
        ),

        // MARK: SwiftPM tests
        .testTarget(
            name: "PVCoreBridgeTests",
            dependencies: [
                .product(name: "PVSystems", package: "PVSystems"),
                "PVCoreBridge",
                "PVPrimitives",
            ]
        )
    ])

// MARK: - PVCoreAudio

products.append(.library(name: "PVMixerTransport", targets: ["PVMixerTransport"]))

products += [
        .library(
            name: "PVCoreAudio",
            targets: ["PVCoreAudio"]),
         .library(
             name: "PVCoreAudio-Dynamic",
             type: .dynamic,
             targets: ["PVCoreAudio"]),
         .library(
             name: "PVCoreAudio-Static",
             type: .static,
             targets: ["PVCoreAudio"]),
    ]
add("PVCoreAudio", [
        // MARK: - PVCoreAudio
        .target(name: "PVMixerTransport"),
        .target(
            name: "PVCoreAudio",
            dependencies: [
                "PVCoreBridge",
                "PVMixerTransport",
                "PVSettings",
                "Defaults",
                .target(name: "PVAudio"),
                .product(name: "PVLogging", package: "PVLogging"),
//                "NotifyWrapper"
            ],
            path: "Sources/PVCoreAudio",
            cSettings: [
                .headerSearchPath("Utilities"),
            ]
        ),

        // MARK: SwiftPM tests
        .testTarget(
            name: "PVCoreAudioTests",
            dependencies: [
                "PVCoreAudio",
                "PVMixerTransport",
                "Defaults",
                .target(name: "PVAudio")
            ]
        )
    ])

// MARK: - PVCoreObjCBridge

products += [
        .library(
            name: "PVCoreObjCBridge",
            targets: ["PVCoreObjCBridge"]),
        .library(
            name: "PVCoreObjCBridge-Dynamic",
            type: .dynamic,
            targets: ["PVCoreObjCBridge"]),
        .library(
            name: "PVCoreObjCBridge-Static",
            type: .static,
            targets: ["PVCoreObjCBridge"]),
    ]
add("PVCoreObjCBridge", [
        .target(
            name: "PVCoreObjCBridge",
            dependencies: [
                "PVLogging",
                "PVCoreBridge",
                "PVObjCUtils",
                "PVAudio",
                .target(name: "RingBuffer"),
                "PVCoreAudio",
                "PVSettings",
            ],
            cSettings: [
                .unsafeFlags(["-fmodules", "-fcxx-modules"])
            ]
        ),


        // MARK: SwiftPM tests
        .testTarget(
            name: "PVCoreObjCBridgeTests",
            dependencies: ["PVCoreObjCBridge"],
            path: "Tests/PVCoreBridgeTests"
        )
    ])

// MARK: - PVEmulatorCore

#if swift(>=5.9)
var pvemulatorCoreSwiftFlags: [SwiftSetting] = [
    .define("GL_SILENCE_DEPRECATION"),
    .define("GLES_SILENCE_DEPRECATION"),
    .define("CI_SILENCE_GL_DEPRECATION"),
    .interoperabilityMode(.C)
]
#else
var pvemulatorCoreSwiftFlags: [SwiftSetting] = [
    .define("GL_SILENCE_DEPRECATION"),
    .define("GLES_SILENCE_DEPRECATION"),
    .define("CI_SILENCE_GL_DEPRECATION")
]
#endif

products += [
        .library(
            name: "PVEmulatorCore",
            targets: ["PVEmulatorCore"]),
         .library(
             name: "PVEmulatorCore-Dynamic",
             type: .dynamic,
             targets: ["PVEmulatorCore"]),
         .library(
             name: "PVEmulatorCore-Static",
             type: .static,
             targets: ["PVEmulatorCore"]),
    ]
add("PVEmulatorCore", [
        // MARK: - PVEmulatorCore
        .target(
            name: "PVEmulatorCore",
            dependencies: [
                "PVCoreBridge",
                "PVPrimitives",
                .target(name: "PVSupport"),
                .product(name: "PVLogging", package: "PVLogging"),
                .target(name: "PVAudio")
            ],
            resources: [.copy("PrivacyInfo.xcprivacy")],
            cSettings: [
                .define("GL_SILENCE_DEPRECATION",
                        .when(platforms: [.macOS, .macCatalyst])),
                .define("GLES_SILENCE_DEPRECATION",
                        .when(platforms: [.iOS, .tvOS, .watchOS, .macCatalyst])),
                .define("CI_SILENCE_GL_DEPRECATION")
            ],
            swiftSettings: pvemulatorCoreSwiftFlags,
            linkerSettings: [
                .linkedFramework("Metal", .when(platforms: [.iOS, .tvOS, .macOS, .macCatalyst])),
				.linkedFramework("MetalKit", .when(platforms: [.iOS, .tvOS, .macOS, .macCatalyst])),
                .linkedFramework("GameController", .when(platforms: [.iOS, .tvOS, .macCatalyst])),
				.linkedFramework("UIKit", .when(platforms: [.iOS, .tvOS, .macCatalyst])),
                .linkedFramework("OpenGLES", .when(platforms: [.iOS, .tvOS])),
                .linkedFramework("OpenGL", .when(platforms: [.macOS])),
				.linkedFramework("AppKit", .when(platforms: [.macOS])),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("WatchKit", .when(platforms: [.watchOS]))
            ]
        ),

        // MARK: SwiftPM tests
        .testTarget(
            name: "PVEmulatorCoreTests",
            dependencies: ["PVEmulatorCore"]
        )
    ])

// MARK: - PVRcheevos

// rcheevos C source files (relative to the rcheevos/ submodule root)
let rcheevosSources: [String] = [
    // Top-level client
    "src/rc_client.c",
    "src/rc_client_external.c",
    // Utilities
    "src/rc_compat.c",
    "src/rc_util.c",
    "src/rc_version.c",
    // libretro memory-map helper (flat<->bus address translation for thin wrapper)
    "src/rc_libretro.c",
    // REST API helpers (in rapi/ subdirectory)
    "src/rapi/rc_api_common.c",
    "src/rapi/rc_api_editor.c",
    "src/rapi/rc_api_info.c",
    "src/rapi/rc_api_runtime.c",
    "src/rapi/rc_api_user.c",
    // Core evaluation engine
    "src/rcheevos/alloc.c",
    "src/rcheevos/condition.c",
    "src/rcheevos/condset.c",
    "src/rcheevos/consoleinfo.c",
    "src/rcheevos/format.c",
    "src/rcheevos/lboard.c",
    "src/rcheevos/memref.c",
    "src/rcheevos/operand.c",
    "src/rcheevos/rc_validate.c",
    "src/rcheevos/richpresence.c",
    "src/rcheevos/runtime.c",
    "src/rcheevos/runtime_progress.c",
    "src/rcheevos/trigger.c",
    "src/rcheevos/value.c",
    // ROM hashing
    "src/rhash/aes.c",
    "src/rhash/cdreader.c",
    "src/rhash/hash.c",
    "src/rhash/hash_disc.c",
    "src/rhash/hash_encrypted.c",
    "src/rhash/hash_rom.c",
    "src/rhash/hash_zip.c",
    "src/rhash/md5.c",
]

products += [
        // PVRcheevos re-exports CRcheevos and PVRcheevosCore for Swift consumers.
        .library(name: "PVRcheevos",  targets: ["PVRcheevos"]),
        // CRcheevos is exposed separately so ObjC/C++ targets can depend on it directly.
        .library(name: "CRcheevos",   targets: ["CRcheevos"]),
    ]
add("PVRcheevos", [
        // MARK: - CRcheevos (C library)
        .target(
            name: "CRcheevos",
            path: "rcheevos",
            sources: rcheevosSources,
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("include"),
                // rc_libretro.c includes "libretro.h", which rcheevos vendors under test/.
                .headerSearchPath("test"),
                // RC_NO_THREADS removes rcheevos's internal mutex entirely.
                // This is safe for Mednafen (single emulator thread) but means any
                // core that calls doFrame from a different thread than loginAndLoadGame
                // must provide its own synchronisation.  Do NOT set this flag in cores
                // that drive rc_client from multiple threads.
                .define("RC_NO_THREADS", to: "1"),
                // RC_CLIENT_SUPPORTS_HASH compiles in `rc_client_begin_identify_and_load_game`
                // (and the iterator-driven hashing glue it uses). RetroArch's full cheevos.c
                // calls this entry point with `RC_CONSOLE_UNKNOWN` and lets rcheevos pick the
                // matching console + hash from the file path/contents — we want the same
                // capability available to Provenance frontends.
                .define("RC_CLIENT_SUPPORTS_HASH", to: "1"),
            ]
        ),
        // MARK: - PVRcheevos (Swift entry point, re-exports both)
        .target(
            name: "PVRcheevos",
            dependencies: [
                "CRcheevos",
                .product(name: "PVRcheevosCore", package: "PVRcheevosCore"),
            ],
            path: "Sources/PVRcheevos"
        ),
    ])

// MARK: - PVRcheevosBridge

products += [
        .library(name: "PVRcheevosBridge", targets: ["PVRcheevosBridge"]),
    ]
add("PVRcheevosBridge", [
        .target(
            name: "PVRcheevosBridge",
            dependencies: [
                .target(name: "PVRcheevos"),
                .target(name: "PVCoreBridge"),
                .product(name: "PVLogging", package: "PVLogging"),
            ],
            path: "Sources/PVRcheevosBridge"
        ),
    ])

// MARK: - PVShaders

products += [
        .library(
            name: "PVShaders",
            targets: ["PVShaders"]
        )
    ]
// Xcode gives both the forwarding product and the dependency the same GUID
// when building all products at the workspace root. Keep the forwarding target
// in the build and preserve the legacy product for package consumers.
if Context.environment["PVCORESDK_STANDALONE_BUILD"] != "1" {
    products.append(.library(name: "PVSlangRuntime", targets: ["PVSlangRuntimeExports"]))
}
add("PVShaders", [
        .target(
            name: "PVSlangRuntimeExports",
            dependencies: [.product(name: "PVSlangRuntime", package: "PVSlangRuntime")]
        ),
        .target(
            name: "PVShaders",
            dependencies: [
                .product(name: "PVSlangRuntime", package: "PVSlangRuntime"),
                "PVPrimitives",
                "PVLogging",
                "PVSettings",
                "Defaults"
            ],
            resources: [
                .process("Resources/Metal")
            ]
        ),
        .testTarget(
            name: "PVShadersTests",
            dependencies: ["PVShaders"],
            resources: [
                .copy("Fixtures")
            ]
        )
    ])

// MARK: - PVTouchOverlay

products += [
        .library(name: "PVTouchOverlay", targets: ["PVTouchOverlay"])
    ]
add("PVTouchOverlay", [
        .target(
            name: "PVTouchOverlay",
            dependencies: [
                .product(name: "PVSystems", package: "PVSystems"),
                .target(name: "PVPrimitives"),
                "PVCoreBridge",
                "PVLogging",
                "PVSettings",
                "Defaults",
                .product(name: "SkinKitUI", package: "SkinKit"),
                .product(name: "SkinKit2Core", package: "SkinKit"),
                .product(name: "SkinKit2Render", package: "SkinKit")
            ]
        ),
        .testTarget(
            name: "PVTouchOverlayTests",
            dependencies: [
                "PVTouchOverlay",
                .product(name: "PVSystems", package: "PVSystems"),
                .product(name: "SkinKitUI", package: "SkinKit")
            ]
        )
    ])

let package = Package(
    name: "PVCoreSDK",
    platforms: [.iOS(.v17), .tvOS(.v17), .macCatalyst(.v17), .macOS(.v14), .watchOS(.v9), .visionOS(.v1)],
    products: products,
    dependencies: [
        .package(url: "https://github.com/Provenance-Emu/PVLogging.git", .upToNextMinor(from: "1.0.1")),
        .package(url: "https://github.com/sindresorhus/Defaults.git", from: "9.0.2"),
        .package(url: "https://github.com/Provenance-Emu/PVPlists.git", exact: "1.0.0"),
        .package(url: "https://github.com/Provenance-Emu/PVHashing.git", exact: "1.0.1"),
        .package(url: "https://github.com/Provenance-Emu/PVSystems.git", exact: "1.0.5"),
        .package(url: "https://github.com/apple/swift-atomics.git", from: "1.0.0"),
        .package(url: "https://github.com/Provenance-Emu/PVRcheevosCore.git", exact: "1.0.0"),
        .package(url: "https://github.com/Provenance-Emu/PVSlangRuntime.git", exact: "1.1.0"),
        .package(url: "https://github.com/Provenance-Emu/SkinKit", "0.17.6"..<"0.18.0"),
    ] + platformDeps,
    targets: targets,
    swiftLanguageModes: [.v5, .v6],
    cLanguageStandard: .gnu18,
    cxxLanguageStandard: .gnucxx20
)
