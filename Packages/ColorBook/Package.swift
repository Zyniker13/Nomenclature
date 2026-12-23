// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ColorBook",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ColorBook", targets: ["ColorBook"])],
    targets: [
        .target(name: "ColorBook", resources: [.process("Resources")]),
        .testTarget(name: "ColorBookTests", dependencies: ["ColorBook"]),
    ]
)
