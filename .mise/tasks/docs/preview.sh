#!/usr/bin/env bash
#MISE description="Preview the documentation locally"

set -euo pipefail

### Variables ###
PORT="${DOCS_PORT:-8080}"

# The target depends on the other module, so both are built. A module comes before those that export it.
TARGET="MarkdownRenderer"
MODULES=("MarkdownRendererCore" "MarkdownRenderer")

DOCC_BUNDLE_PATH="./Sources/Documentation.docc"
ASSETS_DIR="${PWD}/.mise/tasks/docs/assets"

# Symbol graphs are only written if a target is compiled, so they have to be stored next to the build products.
PREVIEW_DIR="${PWD}/.build/docs-preview"
SYMBOL_GRAPHS_DIR="${PREVIEW_DIR}/symbol-graphs"

FALLBACK_BUNDLE_IDENTIFIER="dev.alexanderweiss.swift_markdown_renderer"
FALLBACK_DISPLAY_NAME="SwiftMarkdownRenderer"

### Symbols ###
# Only macOS is built to keep the preview fast. Use docs:build for the symbols of all platforms.
echo "💻 Building documentation symbols for ${MODULES[*]}"
mkdir -p "${SYMBOL_GRAPHS_DIR}"

xcrun swift build \
    --target "${TARGET}" \
    --scratch-path "${PREVIEW_DIR}/build" \
    -Xswiftc -emit-symbol-graph \
    -Xswiftc -emit-symbol-graph-dir -Xswiftc "${SYMBOL_GRAPHS_DIR}" \
    -Xswiftc -emit-extension-block-symbols

python3 -I "${ASSETS_DIR}/filter-symbols.py" "${SYMBOL_GRAPHS_DIR}" "${MODULES[@]}"

### Preview ###
echo "👀 Starting preview at http://localhost:${PORT}/documentation/overview, press Ctrl+C to stop"
exec xcrun docc preview "${DOCC_BUNDLE_PATH}" \
    --port "${PORT}" \
    --fallback-display-name "${FALLBACK_DISPLAY_NAME}" \
    --fallback-bundle-identifier "${FALLBACK_BUNDLE_IDENTIFIER}" \
    --fallback-bundle-version 1 \
    --additional-symbol-graph-dir "${SYMBOL_GRAPHS_DIR}" \
    --output-dir "${PREVIEW_DIR}/${FALLBACK_DISPLAY_NAME}.doccarchive"
