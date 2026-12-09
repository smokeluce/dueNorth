// swift-tools-version:4.2
import PackageDescription

let package = Package(
    name: "DueNorthCore",
    products: [
        .library(name: "DueNorthCore", type: .dynamic, targets: ["DueNorthCore"])
    ],
    targets: [
        .target(name: "DueNorthCore"),
        .testTarget(name: "DueNorthCoreTests", dependencies: ["DueNorthCore"])
    ]
)
