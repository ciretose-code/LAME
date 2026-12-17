// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "LAME",
    platforms: [
        .macOS(.v11),
        .iOS(.v12),
    ],
    products: [
        .library(name: "LAME", targets: ["LAME"]),
    ],
    targets: [
        .binaryTarget(
            name: "LAME",
            url: "https://github.com/ciretose-code/LAME/releases/download/4.1.0/LAME.xcframework.zip",
            checksum: "33651a658a8075e8f705094ce0c2f31ace4bc1ffb30417e54de386e76ee5f050"
        ),
    ]
)
