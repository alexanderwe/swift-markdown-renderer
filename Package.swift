// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "swift-markdown-renderer",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .tvOS(.v26),
        .visionOS(.v26),
        .watchOS(.v26),
    ],
    products: [
        .library(
            name: "MarkdownRenderer",
            targets: ["MarkdownRenderer"],
        ),
    ],
    traits: [
        // Off by default, so apps without formulas never download SwiftMath and its fonts.
        .trait(name: "Math", description: "Renders LaTeX formulas with SwiftMath on iOS, macOS and visionOS."),
        // Off by default, because the parsers of all languages make an app several megabytes larger.
        .trait(name: "SyntaxHighlighting", description: "Colors the code in code blocks with Tree-sitter."),
    ],
    dependencies: [
        // Newer versions are allowed, so apps can combine this package with others that need them. After a change of these
        // versions, compare the licenses with THIRD_PARTY_NOTICES.md.
        .package(url: "https://github.com/swiftlang/swift-cmark.git", from: "0.9.0"),
        .package(url: "https://github.com/mgriebling/SwiftMath.git", from: "1.8.1"),
    ],
    targets: [
        // Parsing and the document model. Contains no user interface code.
        .target(
            name: "MarkdownRendererCore",
            dependencies: [
                .product(name: "cmark-gfm", package: "swift-cmark"),
                .product(name: "cmark-gfm-extensions", package: "swift-cmark"),
            ],
        ),
        .target(
            name: "MarkdownRenderer",
            dependencies: [
                "MarkdownRendererCore",
                // SwiftMath 1.8.1 declares tvOS and watchOS but does not compile there.
                .product(
                    name: "SwiftMath",
                    package: "SwiftMath",
                    condition: .when(platforms: [.iOS, .macOS, .visionOS, .macCatalyst], traits: ["Math"]),
                ),
                .target(name: "MarkdownRendererSyntax", condition: .when(traits: ["SyntaxHighlighting"])),
            ],
            resources: [
                .process("Resources"),
            ],
        ),
        // Finds the keywords, strings and so on in code.
        .target(
            name: "MarkdownRendererSyntax",
            dependencies: ["MarkdownRendererTreeSitter"],
            resources: [
                .process("Queries"),
            ],
        ),
        // Tree-sitter and its parsers. Scripts/update-parsers.py creates everything in this folder.
        .target(
            name: "MarkdownRendererTreeSitter",
            exclude: ["Licenses"],
            cSettings: [
                // As in all releases of Tree-sitter. A failed assertion would end the app.
                .define("NDEBUG"),
            ],
        ),
        .testTarget(
            name: "MarkdownRendererCoreTests",
            dependencies: ["MarkdownRendererCore"],
        ),
        .testTarget(
            name: "MarkdownRendererSyntaxTests",
            dependencies: ["MarkdownRendererSyntax"],
        ),
        .testTarget(
            name: "MarkdownRendererTests",
            dependencies: ["MarkdownRenderer"],
        ),
    ],
)

for target in package.targets where target.name != "MarkdownRendererTreeSitter" {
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
