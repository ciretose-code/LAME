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
        .binaryTarget(
            name: "LAME",
            url: "https://github.com/ciretose-code/LAME/releases/download/4.1.0/LAME.xcframework.zip",
            checksum: "b249fe9339ac228e4d1ea50df5c168246b1855dc0d35973891007ddc2b41c0a1"
        ),
    ]
)
