// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "SmartBAUArchWorkspace",
    dependencies: [.package(path: "Packages/SmartBAUCore"), .package(path: "Packages/SmartBAUUI")],
    targets: [.testTarget(name: "SmartBAUCoreTests", dependencies: [
        .product(name: "SmartBAUCore", package: "SmartBAUCore"),
        .product(name: "SmartBAUUI", package: "SmartBAUUI")
    ], path: "Tests/SmartBAUCoreTests")]
)
