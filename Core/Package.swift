// swift-tools-version:4.2
import PackageDescription

let package = Package(
    name: "dueNorthCore",
    products: [
        .library(name: "dueNorthCore", type: .dynamic, targets: ["dueNorthCore"])
    ],
    targets: [
        .target(name: "dueNorthCore"),
        .testTarget(name: "dueNorthCoreTests", dependencies: ["dueNorthCore"])
    ]
)
