// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EchoPath",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(
            name: "EchoPath",
            targets: ["EchoPath"]
        )
    ],
    targets: [
        .target(
            name: "EchoPath",
            path: "Sources",
            resources: [],
            swiftSettings: []
        )
    ]
)
