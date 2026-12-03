// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "SmartBAUUI",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SmartBAUUI", targets: ["SmartBAUUI"])],
    targets: [.target(name: "SmartBAUUI")]
)
