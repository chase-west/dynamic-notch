#!/bin/bash
# One-shot: build, install to /Applications, launch, and register for launch-at-login.
#
# Usage:
#   ./install.sh              — build + install + launch
#   ./install.sh uninstall    — kill + remove + unregister

set -euo pipefail

APP_NAME="DynamicNotch"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR"

INSTALL_DIR="/Applications"
APP_BUNDLE="$APP_NAME.app"

uninstall() {
    echo "→ Stopping any running instance..."
    osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true
    pkill -f "$INSTALL_DIR/$APP_BUNDLE/Contents/MacOS/$APP_NAME" >/dev/null 2>&1 || true
    sleep 0.3
    echo "→ Removing $INSTALL_DIR/$APP_BUNDLE..."
    rm -rf "$INSTALL_DIR/$APP_BUNDLE"
    # The app unregisters itself from launch-at-login on first launch only if
    # the user toggled it off. For uninstall, also remove launch agents just in case.
    launchctl bootout "gui/$(id -u)" "$INSTALL_DIR/$APP_BUNDLE" >/dev/null 2>&1 || true
    echo "✓ Uninstalled."
}

if [[ "${1:-}" == "uninstall" ]]; then
    uninstall
    exit 0
fi

# ---- Build -----------------------------------------------------------------
./build.sh

# ---- Stop any running instance --------------------------------------------
echo "→ Stopping any running instance..."
osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true
pkill -f "$INSTALL_DIR/$APP_BUNDLE/Contents/MacOS/$APP_NAME" >/dev/null 2>&1 || true
sleep 0.4

# ---- Install ---------------------------------------------------------------
echo "→ Installing to $INSTALL_DIR..."
rm -rf "$INSTALL_DIR/$APP_BUNDLE"
cp -R "$APP_BUNDLE" "$INSTALL_DIR/"

# Strip quarantine so double-clicking doesn't need Gatekeeper approval.
xattr -cr "$INSTALL_DIR/$APP_BUNDLE" 2>/dev/null || true

# ---- Launch ----------------------------------------------------------------
echo "→ Launching..."
open "$INSTALL_DIR/$APP_BUNDLE"

cat <<'EOF'

✓ Dynamic Notch is running.

  • A small black notch should appear at the top-center of your screen.
  • Hover it to expand — music controls, battery, and clock appear.
  • Click the notch icon in the menu bar for options (launch-at-login is on).
  • First time you click ▶︎/⏭︎, macOS will ask permission to control Spotify/Music.

To uninstall later:
  ./install.sh uninstall

EOF
