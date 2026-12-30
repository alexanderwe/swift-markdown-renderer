#!/usr/bin/env bash
#MISE description="Build the documentation"

set -euo pipefail

### Variables ###
VERSION="${DOCS_VERSION:-latest}"

# The scheme builds all targets of the package, but only the modules are documented. A module comes before those that export it.
SCHEMES=("swift-markdown-renderer")
MODULES=("MarkdownRendererCore" "MarkdownRenderer")

DOCC_BUNDLE_PATH="./Sources/Documentation.docc"
ASSETS_DIR="${PWD}/.mise/tasks/docs/assets"

# Contains everything that is only needed during the build, so .build itself stays untouched.
BUILD_DIR="${PWD}/.build/docs-build"
DERIVED_DATA_DIR="${BUILD_DIR}/deriveddata"
SYMBOL_GRAPHS_DIR="${BUILD_DIR}/symbol-graphs"

WEBSITE_OUTPUT_PATH="${PWD}/.docs-out"
FALLBACK_BUNDLE_IDENTIFIER="dev.alexanderweiss.swift_markdown_renderer"
FALLBACK_DISPLAY_NAME="SwiftMarkdownRenderer"
SITE_BASE_PATH="/swift-markdown-renderer"
HOSTING_BASE_PATH="${SITE_BASE_PATH}/${VERSION}"
DOCCARCHIVE_PATH="${PWD}/${FALLBACK_DISPLAY_NAME}.doccarchive"

### Methods ###
build_for_platform() {
    local LOC_SYMBOL_GRAPHS_DIR=$1
    local LOC_DERIVED_DATA_DIR=$2
    local LOC_PLATFORM=$3
    local LOC_SCHEME=$4

    echo "  📂 SYMBOL_GRAPHS_DIR: ${LOC_SYMBOL_GRAPHS_DIR}"
    echo "  📂 DERIVED_DATA_DIR: ${LOC_DERIVED_DATA_DIR}"
    echo "  🎯 PLATFORM: ${LOC_PLATFORM}"
    echo "  📦 SCHEME: ${LOC_SCHEME}"

    mkdir -p "${LOC_SYMBOL_GRAPHS_DIR}"

    # All architectures would write to the same files, so only one is built.
    xcodebuild build \
        -scheme "${LOC_SCHEME}" \
        -destination "${LOC_PLATFORM}" \
        -derivedDataPath "${LOC_DERIVED_DATA_DIR}" \
        ARCHS=arm64 \
        DOCC_EXTRACT_EXTENSION_SYMBOLS=YES \
        OTHER_SWIFT_FLAGS="\$(inherited) -Xfrontend -emit-symbol-graph -Xfrontend -emit-symbol-graph-dir -Xfrontend ${LOC_SYMBOL_GRAPHS_DIR} -Xfrontend -emit-extension-block-symbols" | xcbeautify
}

platforms=(
    "iOS,📱"
    "watchOS,⌚"
    "visionOS,🕶️"
    "tvOS,📺"
    "macOS,💻"
)

# Symbols are only written when a target is compiled, so an earlier build that failed must not leave anything behind.
rm -rf "${BUILD_DIR}" "${DOCCARCHIVE_PATH}" "${WEBSITE_OUTPUT_PATH}"

# Iterate over available platforms
for SCHEME in "${SCHEMES[@]}"; do
    echo "Building documentation symbols for ${SCHEME}"
    for input in "${platforms[@]}"; do
        IFS="," read -r platform icon <<<"${input}"
        platform_symbol_graphs_dir="${SYMBOL_GRAPHS_DIR}/${SCHEME}/${platform}"
        echo "${icon} Building ${SCHEME} for ${platform}"
        build_for_platform \
            "${platform_symbol_graphs_dir}" \
            "${DERIVED_DATA_DIR}" \
            "generic/platform=${platform}" \
            "${SCHEME}"
        python3 -I "${ASSETS_DIR}/filter-symbols.py" "${platform_symbol_graphs_dir}" "${MODULES[@]}"
    done
done

### Creating Archive ###
echo "📦 Creating .doccarchive"
# Create a .doccarchive from the combined symbol graphs. The setting sorts the keys in the JSON files. Otherwise almost every
# file is different after each build, and gh-pages grows with every deployment.
DOCC_JSON_PRETTYPRINT=YES xcrun docc convert "${DOCC_BUNDLE_PATH}" \
    --fallback-display-name "${FALLBACK_DISPLAY_NAME}" \
    --fallback-bundle-identifier "${FALLBACK_BUNDLE_IDENTIFIER}" \
    --fallback-bundle-version 1 \
    --output-dir "${DOCCARCHIVE_PATH}" \
    --additional-symbol-graph-dir "${SYMBOL_GRAPHS_DIR}" \
    --enable-experimental-markdown-output \
    --enable-experimental-markdown-output-manifest

### Processing Archive ###
echo "⚙️  Processing .doccarchive"
mkdir -p "${WEBSITE_OUTPUT_PATH}"
xcrun docc process-archive \
    transform-for-static-hosting "${DOCCARCHIVE_PATH}" \
    --output-path "${WEBSITE_OUTPUT_PATH}" \
    --hosting-base-path "${HOSTING_BASE_PATH}"

echo "🔧 Injecting version picker script"

PICKER_SCRIPT="<script defer src=\"${SITE_BASE_PATH}/version-picker.js\"></script>"

find "${WEBSITE_OUTPUT_PATH}" -name 'index.html' -exec \
    perl -pi -e "s|</body>|${PICKER_SCRIPT}</body>|" {} +

echo "${VERSION}" >"${WEBSITE_OUTPUT_PATH}/.docs-version"

# Clean up.
rm -rf "${BUILD_DIR}"

echo "✅ Documentation built successfully (version: ${VERSION})"
