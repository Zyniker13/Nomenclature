// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Voyage",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "Voyage", targets: ["Voyage"]),
        .library(name: "Partners", targets: ["Partners"]),
        .library(name: "Desk", targets: ["Desk"]),
    ],
    dependencies: [.package(path: "../ColorBook")],
    targets: [
        // The rules: what a voyage is, what each partner may do, and what is true.
        .target(name: "Voyage", dependencies: ["ColorBook"], resources: [.process("Resources")]),
        // The partners a player can sail with when no one else is there.
        .target(name: "Partners", dependencies: ["Voyage", "ColorBook"]),
        // One player's side of a game, without a screen: drafts, wording, the guide, and the logbook.
        .target(name: "Desk", dependencies: ["Voyage", "Partners", "ColorBook"]),
        // Plays many voyages between partners: `swift run -c release voyage-sim`.
        .executableTarget(name: "voyage-sim", dependencies: ["Voyage", "Partners"]),
        .testTarget(name: "VoyageTests", dependencies: ["Voyage"]),
        .testTarget(name: "PartnersTests", dependencies: ["Partners", "Voyage"]),
        .testTarget(name: "DeskTests", dependencies: ["Desk", "Partners", "Voyage"]),
    ]
)
