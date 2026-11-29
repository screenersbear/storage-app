// swift-tools-version:5.9
// Clearance: a small Mac app that shows what's filling the disk.
//
// StorageCore holds all the logic (scanning, size maths, cache, growth
// history, duplicates) and only needs Foundation, so its tests also run on
// Linux. The app itself (SwiftUI) and the icon maker only build on macOS.

import PackageDescription

var products: [Product] = [
    .library(name: "StorageCore", targets: ["StorageCore"]),
]

var targets: [Target] = [
    .target(name: "StorageCore"),
    .testTarget(name: "StorageCoreTests", dependencies: ["StorageCore"]),
]

#if os(macOS)
products.append(.executable(name: "Clearance", targets: ["Clearance"]))
products.append(.executable(name: "IconMaker", targets: ["IconMaker"]))
targets.append(.executableTarget(name: "Clearance", dependencies: ["StorageCore"]))
targets.append(.executableTarget(name: "IconMaker"))
#endif

let package = Package(
    name: "Clearance",
    platforms: [.macOS(.v13)],
    products: products,
    targets: targets
)
