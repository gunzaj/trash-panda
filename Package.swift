// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TrashPanda",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "TrashPanda", targets: ["TrashPanda"])
    ],
    targets: [
        .executableTarget(
            name: "TrashPanda",
            path: "Sources/TrashPanda"
        )
    ]
)
