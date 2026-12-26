#!/bin/bash
# Builds OMLXMenu.app, installs it and starts it.
#   ./build.sh                     install to ~/Applications (change it with INSTALL_DIR)
#   ./build.sh --no-install        only build
#   ./build.sh --dmg               only build and pack the app into build/OMLXMenu-VERSION.dmg
#   ./build.sh --snapshot [SEC]    only build and save a picture of every page to build/snapshots
# The installed app stays as it is when the build fails.
set -euo pipefail
cd "$(dirname "$0")"

INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"
APP=build/OMLXMenu.app

swift build -c release
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
cp LICENSE THIRD_PARTY.md "$APP/Contents/Resources/"
cp "$(swift build -c release --show-bin-path)/OMLXMenu" "$APP/Contents/MacOS/OMLXMenu"
codesign --force --sign - "$APP"

case "${1:-}" in
  --no-install)
    echo "Built $APP"
    exit 0
    ;;
  --dmg)
    VERSION="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)"
    DMG="build/OMLXMenu-$VERSION.dmg"
    STAGE="$(mktemp -d)"
    trap 'rm -rf "$STAGE"' EXIT
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    codesign --verify --deep --strict "$STAGE/OMLXMenu.app"
    rm -f "$DMG"
    hdiutil create -quiet -volname OMLXMenu -srcfolder "$STAGE" -format UDZO "$DMG"
    hdiutil verify -quiet "$DMG"
    echo "Built $DMG"
    exit 0
    ;;
  --snapshot)
    pkill -x OMLXMenu && sleep 1 || true
    "$APP/Contents/MacOS/OMLXMenu" --snapshot build/snapshots "${2:-9}"
    echo "Pictures are in build/snapshots"
    exit 0
    ;;
esac

pkill -x OMLXMenu && sleep 1 || true
mkdir -p "$INSTALL_DIR"
rm -rf "$INSTALL_DIR/OMLXMenu.app"
cp -R "$APP" "$INSTALL_DIR/OMLXMenu.app"
open "$INSTALL_DIR/OMLXMenu.app"
echo "OMLXMenu is running from $INSTALL_DIR"
