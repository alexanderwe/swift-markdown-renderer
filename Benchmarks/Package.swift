// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

/// This is a package of its own, so apps that use the library never see the benchmarks.
let package = Package(
    name: "Benchmarks",
    platforms: [
        .macOS(.v26),
    ],
    dependencies: [
        // The name is explicit, because it would otherwise depend on the folder the repository was cloned into.
        .package(name: "swift-markdown-renderer", path: ".."),
    ],
    targets: [
        // The folder "Shared" is a link to the test documents and the report format of the sample app.
        .executableTarget(
            name: "markdown-benchmark",
            dependencies: [
                .product(name: "MarkdownRenderer", package: "swift-markdown-renderer"),
            ],
            resources: [
                .process("Shared/TestDocuments/Documents"),
                .process("Shared/TestDocuments/Gallery"),
            ],
        ),
        .testTarget(
            name: "BenchmarkTests",
            dependencies: ["markdown-benchmark"],
        ),
    ],
)

for target in package.targets {
    target.swiftSettings = target.swiftSettings ?? []
    target.swiftSettings?.append(contentsOf: [
        .enableUpcomingFeature("ExistentialAny"),
        .enableUpcomingFeature("ImmutableWeakCaptures"),
        .enableUpcomingFeature("InferIsolatedConformances"),
        .enableUpcomingFeature("InternalImportsByDefault"),
        .enableUpcomingFeature("MemberImportVisibility"),
        .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    ])
}
