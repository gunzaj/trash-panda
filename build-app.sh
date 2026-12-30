#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

APP_NAME="TrashPanda"
BUNDLE_ID="com.gunzaj.trashpanda"
VERSION="1.0.1"
APP_BUNDLE="$SCRIPT_DIR/${APP_NAME}.app"

echo "==> Checking Swift toolchain..."
if ! command -v swift >/dev/null 2>&1; then
  echo ""
  echo "Swift is not installed yet on this Mac."
  echo "To install Apple's lightweight Command Line Tools (no full Xcode needed):"
  echo "  1. Run:  xcode-select --install"
  echo "  2. Click 'Install' in the popup window."
  echo "  3. Once finished, run ./build-app.sh again."
  exit 1
fi

if ! swift --version >/dev/null 2>&1; then
  echo ""
  echo "Swift is installed but not ready yet."
  echo "Run:  xcode-select --install"
  echo "Then run ./build-app.sh again."
  exit 1
fi

swift --version

echo ""
# UNIVERSAL=1 builds one app for both Apple Silicon and Intel. That needs full Xcode, so it's off by default.
ARCH_FLAGS=""
if [[ "${UNIVERSAL:-}" == "1" ]]; then
  ARCH_FLAGS="--arch arm64 --arch x86_64"
fi

echo "==> Building ${APP_NAME} (release)..."
# shellcheck disable=SC2086
swift build -c release $ARCH_FLAGS

BIN_PATH="$SCRIPT_DIR/.build/release/${APP_NAME}"
if [[ -n "$ARCH_FLAGS" ]]; then
  # shellcheck disable=SC2086
  BIN_PATH="$(swift build -c release $ARCH_FLAGS --show-bin-path)/${APP_NAME}"
elif [[ ! -f "$BIN_PATH" ]]; then
  # Fallback for architecture-scoped SwiftPM output paths
  BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
fi

if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: Could not locate compiled binary at $BIN_PATH"
  exit 1
fi

echo ""
echo "==> Creating ${APP_NAME}.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
chmod +x "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"

# Build .icns icon from Resources/AppIcon.png using built-in macOS tools
ICON_PNG="$SCRIPT_DIR/Resources/AppIcon.png"
# Bundle the mascot artwork so the app can show the raccoon in its header and confirmation sheet
if [[ -f "$ICON_PNG" ]]; then
  cp "$ICON_PNG" "$APP_BUNDLE/Contents/Resources/TrashPandaMascot.png"
fi

if [[ -f "$ICON_PNG" ]] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
  echo "==> Generating AppIcon.icns..."
  ICONSET_DIR="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "$ICONSET_DIR"
  sips -z 16 16     "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16.png"      >/dev/null
  sips -z 32 32     "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16@2x.png"   >/dev/null
  sips -z 32 32     "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32.png"      >/dev/null
  sips -z 64 64     "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32@2x.png"   >/dev/null
  sips -z 128 128   "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128.png"    >/dev/null
  sips -z 256 256   "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128@2x.png" >/dev/null
  sips -z 256 256   "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256.png"    >/dev/null
  sips -z 512 512   "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256@2x.png" >/dev/null
  sips -z 512 512   "$ICON_PNG" --out "$ICONSET_DIR/icon_512x512.png"    >/dev/null
  sips -z 1024 1024 "$ICON_PNG" --out "$ICONSET_DIR/icon_512x512@2x.png" >/dev/null
  if ! iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"; then
    echo "Note: Could not build the app icon. TrashPanda will use the default icon."
  fi
  rm -rf "$(dirname "$ICONSET_DIR")"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS treats the locally built bundle cleanly
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
fi

echo ""
echo "Built: $APP_BUNDLE"
echo ""

REPLY="Y"
if [[ -t 0 ]]; then
  read -r -p "Copy TrashPanda.app to /Applications and open it now? [Y/n] " REPLY || REPLY="Y"
  REPLY="${REPLY:-Y}"
fi

if [[ "$REPLY" =~ ^[Yy]$ ]]; then
  DEST="/Applications/${APP_NAME}.app"
  if [[ -d "$DEST" ]]; then
    echo "Replacing the existing $DEST ..."
    # Ask a running copy to quit so the replacement is clean.
    osascript -e 'tell application "TrashPanda" to quit' >/dev/null 2>&1 || true
    rm -rf "$DEST"
  fi
  cp -R "$APP_BUNDLE" "$DEST"
  echo "Installed to $DEST"
  open "$DEST"
else
  echo "Opening local bundle..."
  open "$APP_BUNDLE"
fi
