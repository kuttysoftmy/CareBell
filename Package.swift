// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CareBell",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "CareBellCore",
            targets: ["CareBellCore"]
        ),
        .executable(
            name: "CareBell",
            targets: ["CareBell"]
        )
    ],
    targets: [
        .target(
            name: "CareBellCore",
            resources: [
                .copy("Resources/Sounds")
            ]
        ),
        .executableTarget(
            name: "CareBell",
            dependencies: ["CareBellCore"]
        ),
        .testTarget(
            name: "CareBellCoreTests",
            dependencies: ["CareBellCore"]
        )
    ]
)
