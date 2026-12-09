#!/usr/bin/env bash
# Builds "build/ManyClaudes.app" (ad-hoc signed).
#   --install    copy it to /Applications
#   --universal  build for both Apple silicon and Intel (arm64 + x86_64)
#   --zip        also write "build/ManyClaudes.zip", ready to download
#   --dmg        also write "build/ManyClaudes.dmg": the app and an Applications shortcut to drag it onto
#                (needs python3: installs dmgbuild into build/ on first use)
# VERSION=1.2.3 sets the app's version (CFBundleShortVersionString).
set -euo pipefail

cd "$(dirname "$0")/.."

APP_NAME="ManyClaudes"
EXECUTABLE="ManyClaudes"
APP="build/$APP_NAME.app"
ZIP="build/ManyClaudes.zip"
DMG="build/ManyClaudes.dmg"

INSTALL=false
ZIP_IT=false
DMG_IT=false
UNIVERSAL=false
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=true ;;
    --universal) UNIVERSAL=true ;;
    --zip) ZIP_IT=true ;;
    --dmg) DMG_IT=true ;;
    *) echo "Unknown option: $arg" >&2; exit 64 ;;
  esac
done

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if $UNIVERSAL; then
  # One build per architecture, merged with lipo: works with the Command Line Tools alone.
  SLICES=()
  for arch in arm64 x86_64; do
    swift build -c release --arch "$arch"
    SLICES+=("$(swift build -c release --arch "$arch" --show-bin-path)/$EXECUTABLE")
  done
  lipo -create "${SLICES[@]}" -output "$APP/Contents/MacOS/$EXECUTABLE"
else
  swift build -c release
  cp "$(swift build -c release --show-bin-path)/$EXECUTABLE" "$APP/Contents/MacOS/$EXECUTABLE"
fi

cp Resources/Info.plist "$APP/Contents/Info.plist"
if [[ -f Resources/AppIcon.icns ]]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi
if [[ -n "${VERSION:-}" ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
fi

codesign --force --sign - "$APP"
echo "Built $APP"

if $ZIP_IT; then
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"
  echo "Zipped $ZIP"
fi

if $DMG_IT; then
  # dmgbuild writes the window layout itself; installed once into build/, pinned by requirements.txt.
  VENV="build/dmgbuild-venv"
  if [[ ! -x "$VENV/bin/dmgbuild" ]]; then
    python3 -m venv "$VENV"
    "$VENV/bin/pip" install --quiet --disable-pip-version-check -r scripts/dmg/requirements.txt
  fi
  rm -f "$DMG"
  "$VENV/bin/dmgbuild" -s scripts/dmg/settings.py -D app="$APP" "$APP_NAME" "$DMG"
  echo "Packed $DMG"
fi

if $INSTALL; then
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP" /Applications/
  echo "Installed /Applications/$APP_NAME.app"
fi
