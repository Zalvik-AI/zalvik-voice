// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ZalvikVoice",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "ZalvikVoice",
            targets: ["ZalvikVoice"]
        )
    ],
    targets: [
        .executableTarget(
            name: "ZalvikVoice",
            path: "Sources/ZalvikVoice"
        )
    ]
)
