// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "LAME",
    platforms: [
        .macOS(.v10_13),
        .iOS(.v12),
    ],
    products: [
        .library(name: "LAME", targets: ["LAME"]),
    ],
    targets: [
        // Local development / local-first checkout: run
        //   ./scripts/build-xcframework.sh
        // so LAME.xcframework exists at the package root (committed when size allows).
        // A GitHub release zip + checksum can replace this path later without
        // changing the product name.
        .binaryTarget(
            name: "LAME",
            path: "LAME.xcframework"
        ),
    ]
)
