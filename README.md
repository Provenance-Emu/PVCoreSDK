# PVCoreSDK

Shared emulator frontend libraries from [Provenance](https://github.com/Provenance-Emu/Provenance/tree/fb931450cfd9c2b7a3085747aee775a2d4636812). The SwiftPM package preserves the individual product and module names. Choose the products your target needs, for example

    .product(name: "PVCoreBridge", package: "PVCoreSDK")
    .product(name: "PVEmulatorCore", package: "PVCoreSDK")

The package includes Objective-C utilities, settings, support, primitives, ring buffers, audio engines, Swift and Objective-C core interfaces, achievements, shader integration and touch overlays. The frontend owns core discovery, native engines, controller UI policy and the downloadable shader catalog.

This initial integration uses a source revision. It does not advertise prebuilt SDK artifacts. Keep all consumers on the same revision until release validation. PVCoreAudio retains Swift 5 language mode.

## Provenance and licensing

See LICENSE.md and individual file notices. The rcheevos library sources, public headers, test/libretro.h and LICENSE are from the original PVRcheevos/rcheevos gitlink at 1a69df43bc0fd431077033c7d75ca7b765f9b9e9. Keep the engine headers in sync when advancing this snapshot.
