// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PaisaKhoi",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "ExpenseCore"),
        .executableTarget(
            name: "PaisaKhoi",
            dependencies: ["ExpenseCore"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "ExpenseCoreTests", dependencies: ["ExpenseCore"]),
    ]
)
