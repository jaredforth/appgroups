// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "AppGroups",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "AppGroups", path: "Sources/AppGroups")]
)
