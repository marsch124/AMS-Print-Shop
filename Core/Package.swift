// swift-tools-version: 5.9
// The rules of AMS Print Shop: what a course, a round and a handicap are; strokes received, Stableford points, the
// round against the handicap; how two copies of the file become one; how a "Bring in" file is read.
// No screens here, so `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented courses and rounds.
import PackageDescription

let package = Package(
    name: "PrintCore",
    defaultLocalization: "en",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "PrintCore", targets: ["PrintCore"])],
    targets: [
        .target(name: "PrintCore"),
        .testTarget(name: "PrintCoreTests", dependencies: ["PrintCore"]),
    ]
)
