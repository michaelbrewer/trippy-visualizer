#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

# Set BUNDLE_MILKDROP_PACK=0 when building a clean public release without local third-party .milk packs
BUNDLE_MILKDROP_PACK="${BUNDLE_MILKDROP_PACK:-1}"
if [[ -z "${CODESIGN_IDENTITY+x}" ]]; then
  # For local builds, prefer a local Apple Development identity so macOS TCC remembers audio permission across rebuilds
  if [[ -z "${CI:-}" && "$BUNDLE_MILKDROP_PACK" == "1" ]]; then
    AUTO_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/^[[:space:]]*[0-9]*)[[:space:]]*[0-9A-F]\{40\}[[:space:]]*"\(Apple Development:[^"]*\)"/\1/p' | head -n 1 || true)"
    CODESIGN_IDENTITY="${AUTO_IDENTITY:--}"
  else
    CODESIGN_IDENTITY="-"
  fi
fi
APP_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"

if [[ ! -f "vendor/projectm-install/lib/libprojectM-4.dylib" ]]; then
  echo "libprojectM-4.dylib not built yet; running scripts/setup-projectm.sh..."
  ./scripts/setup-projectm.sh
fi

echo "Building TrippyVisualizer (release)..."
swift build -c release

APP_DIR="$ROOT_DIR/TrippyVisualizer.app"
BIN_SRC="$ROOT_DIR/.build/release/TrippyVisualizer"
LIB_DIR="$ROOT_DIR/vendor/projectm-install/lib"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Frameworks" "$APP_DIR/Contents/Resources/Presets"

cp "$BIN_SRC" "$APP_DIR/Contents/MacOS/TrippyVisualizer"

# Embed libprojectM-4.dylib inside Contents/Frameworks for portability & LGPL-2.1 compliance
cp -a "$LIB_DIR"/libprojectM-4*.dylib "$APP_DIR/Contents/Frameworks/"
# Remove build-machine dev rpath so the .app always resolves its bundled Frameworks/ dylib
install_name_tool -delete_rpath "$LIB_DIR" "$APP_DIR/Contents/MacOS/TrippyVisualizer" 2>/dev/null || true

# Copy built-in original shaders and starter presets
if [[ -d "$ROOT_DIR/Resources/Presets/Custom" ]]; then
  cp -R "$ROOT_DIR/Resources/Presets/Custom" "$APP_DIR/Contents/Resources/Presets/"
fi
if [[ -d "$ROOT_DIR/Resources/Presets/Starter" ]]; then
  cp -R "$ROOT_DIR/Resources/Presets/Starter" "$APP_DIR/Contents/Resources/Presets/"
fi

# Include locally downloaded MilkDrop packs and personal Local shaders in local builds when present
if [[ "$BUNDLE_MILKDROP_PACK" == "1" ]]; then
  if [[ -d "$ROOT_DIR/Resources/Presets/Local" ]]; then
    cp -R "$ROOT_DIR/Resources/Presets/Local" "$APP_DIR/Contents/Resources/Presets/"
  fi
  if [[ -d "$ROOT_DIR/Resources/Presets/Milkdrop-Original" ]]; then
    cp -R "$ROOT_DIR/Resources/Presets/Milkdrop-Original" "$APP_DIR/Contents/Resources/Presets/"
  fi
  if [[ -d "$ROOT_DIR/Resources/Presets/Milkdrop-Textures" ]]; then
    cp -R "$ROOT_DIR/Resources/Presets/Milkdrop-Textures" "$APP_DIR/Contents/Resources/Presets/"
  fi
fi

if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
  cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi

# Include license notices inside the bundle
cp "$ROOT_DIR/LICENSE" "$APP_DIR/Contents/Resources/LICENSE"
cp "$ROOT_DIR/THIRD_PARTY_LICENSES.md" "$APP_DIR/Contents/Resources/THIRD_PARTY_LICENSES.md"

cat > "$APP_DIR/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>TrippyVisualizer</string>
    <key>CFBundleIdentifier</key>
    <string>com.trippyvisualizer.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Trippy Visualizer</string>
    <key>CFBundleDisplayName</key>
    <string>Trippy Visualizer</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.2</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAudioCaptureUsageDescription</key>
    <string>Trippy Visualizer captures live Mac system audio so visuals react directly to your music without virtual drivers.</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>Trippy Visualizer can optionally listen to your microphone or audio interface input to drive visuals.</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>Trippy Visualizer optionally communicates with Apple Music or Spotify to display the current song, send play/pause/skip controls, and import playlists for visual matching.</string>
</dict>
</plist>
EOF

echo "Signing TrippyVisualizer.app (identity: ${CODESIGN_IDENTITY})..."
SIGN_ARGS=(--force --sign "$CODESIGN_IDENTITY")
ENTITLEMENTS_PATH="$ROOT_DIR/Resources/TrippyVisualizer.entitlements"
if [[ "$CODESIGN_IDENTITY" != "-" ]]; then
  if [[ "$CODESIGN_IDENTITY" == Developer\ ID* ]]; then
    SIGN_ARGS+=(--options runtime --timestamp)
  else
    SIGN_ARGS+=(--options runtime)
  fi
  if [[ -f "$ENTITLEMENTS_PATH" ]]; then
    SIGN_ARGS+=(--entitlements "$ENTITLEMENTS_PATH")
  fi
fi

# Sign embedded dylib first (without app entitlements), then the outer .app bundle
DYLIB_SIGN_ARGS=(--force --sign "$CODESIGN_IDENTITY")
if [[ "$CODESIGN_IDENTITY" == Developer\ ID* ]]; then
  DYLIB_SIGN_ARGS+=(--timestamp)
fi
for dylib in "$APP_DIR"/Contents/Frameworks/*.dylib; do
  if [[ -f "$dylib" && ! -L "$dylib" ]]; then
    codesign "${DYLIB_SIGN_ARGS[@]}" "$dylib"
  fi
done
codesign "${SIGN_ARGS[@]}" "$APP_DIR"

echo "Done! Launch with: open \"$APP_DIR\""
