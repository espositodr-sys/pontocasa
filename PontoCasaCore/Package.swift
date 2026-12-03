// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PontoCasaCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PontoCasaCore", targets: ["PontoCasaCore"]),
    ],
    targets: [
        .target(name: "PontoCasaCore"),
        .testTarget(name: "PontoCasaCoreTests", dependencies: ["PontoCasaCore"]),
    ]
)
