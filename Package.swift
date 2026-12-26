// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QRDrop",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "QRDrop", targets: ["QRDrop"])
    ],
    targets: [
        .executableTarget(
            name: "QRDrop",
            path: "Sources/QRDrop"
        ),
        .testTarget(
            name: "QRDropTests",
            dependencies: ["QRDrop"],
            path: "Tests/QRDropTests"
        )
    ]
)
