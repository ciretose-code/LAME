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
            url: "https://github.com/ciretose-code/LAME/releases/download/4.0.0/LAME.xcframework.zip",
            checksum: "b20ed516b28d81fc8d47aee79bffec2017524c3af1cb9b1c2b0d3321325fc941"
        ),
    ]
)
