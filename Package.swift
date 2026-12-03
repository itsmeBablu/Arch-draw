// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "SmartBAUCore",
    products: [.library(name: "SmartBAUCore", targets: ["SmartBAUCore"])],
    targets: [
        .target(name: "SmartBAUCore", path: "SmartBAUArch", exclude: ["EditorView.swift", "Store.swift", "SmartBAUArchApp.swift", "Assets.xcassets"], sources: ["Model.swift"]),
        .testTarget(name: "SmartBAUCoreTests", dependencies: ["SmartBAUCore"], path: "Tests/SmartBAUCoreTests")
    ]
)
