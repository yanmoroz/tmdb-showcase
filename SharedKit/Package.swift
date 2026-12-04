// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "SharedKit",
    platforms: [
        .iOS(.v17),
        // Not a supported product platform: SwiftData needs macOS 14+ to
        // compile, and `swift build` builds for the host.
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "DomainKit",
            targets: ["DomainKit"]
        ),
        .library(
            name: "DataKit",
            targets: ["DataKit"]
        ),
    ],
    targets: [
        .target(
            name: "DomainKit"
        ),
        .target(
            name: "DataKit",
            dependencies: ["DomainKit"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
