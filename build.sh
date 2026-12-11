#!/bin/bash
# Build DynamicNotch.app from Swift sources.
# Requires: Xcode Command Line Tools (run `xcode-select --install` if missing).

set -euo pipefail

APP_NAME="DynamicNotch"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR"

# ---- Sanity checks ---------------------------------------------------------

if ! command -v swift >/dev/null 2>&1; then
    echo "✘ 'swift' not found. Install Xcode Command Line Tools:"
    echo "    xcode-select --install"
    exit 1
fi

if [[ "$(uname)" != "Darwin" ]]; then
    echo "✘ This app is for macOS."
    exit 1
fi

# ---- Build -----------------------------------------------------------------

echo "→ Building $APP_NAME (release)..."

# Prefer a universal binary when building on Apple Silicon.
ARCH_FLAGS=()
if [[ "$(uname -m)" == "arm64" ]]; then
    ARCH_FLAGS=(--arch arm64 --arch x86_64)
fi

# First try universal; if the user's SDK doesn't have x86_64 slices (rare), fall back.
if ! swift build -c release "${ARCH_FLAGS[@]}" 2>/dev/null; then
    swift build -c release
fi

# Find the built binary — SwiftPM puts it in different places depending on
# whether the build was single-arch or universal.
BUILD_BIN=""
for candidate in \
    ".build/apple/Products/Release/$APP_NAME" \
    ".build/release/$APP_NAME" \
    ".build/arm64-apple-macosx/release/$APP_NAME" \
    ".build/x86_64-apple-macosx/release/$APP_NAME"; do
    if [[ -f "$candidate" ]]; then BUILD_BIN="$candidate"; break; fi
done

if [[ -z "$BUILD_BIN" ]]; then
    echo "✘ Could not find built binary under .build/"
    exit 1
fi

# ---- Assemble .app bundle --------------------------------------------------

APP_BUNDLE="$APP_NAME.app"
echo "→ Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BUILD_BIN" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP_BUNDLE/Contents/Info.plist"

# Ad-hoc sign so macOS treats the app bundle as a stable identity.
# (Proper distribution would use a Developer ID; ad-hoc is fine for personal use.)
echo "→ Ad-hoc signing..."
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "✓ Built $APP_BUNDLE"
