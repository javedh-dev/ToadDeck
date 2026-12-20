// swift-tools-version:5.9
import PackageDescription

// Swift language mode 5 on purpose: IOKit C callbacks + SwiftUI are much less
// noisy than under Swift 6 strict concurrency. Revisit once the agent is split out.
let package = Package(
    name: "ToadDeck",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ToadCore", targets: ["ToadCore"]),
        .executable(name: "ToadDeck", targets: ["ToadDeck"]),
    ],
    targets: [
        .target(name: "ToadCore"),
        .executableTarget(name: "ToadDeck", dependencies: ["ToadCore"]),
        .testTarget(name: "ToadCoreTests", dependencies: ["ToadCore"]),
    ]
)
