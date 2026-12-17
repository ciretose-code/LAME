// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "LAME",
    platforms: [
        .macOS(.v26),
        .iOS(.v12),
    ],
    products: [
        .library(name: "LAME", targets: ["LAME"]),
    ],
    targets: [
        .binaryTarget(
            name: "LAME",
            url: "https://github.com/ciretose-code/LAME/releases/download/4.1.0/LAME.xcframework.zip",
            checksum: "1bbcf232bb32722bcb0b8ad3de9d789069318737ce53ffe13d4db3f2bebf4e25"
        ),
    ]
)
