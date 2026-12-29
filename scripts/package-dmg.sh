#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

# Clean public release DMG omits local third-party MilkDrop packs and never auto-selects personal Apple Development certs
export BUNDLE_MILKDROP_PACK="${BUNDLE_MILKDROP_PACK:-0}"
export CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
APP_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"

./scripts/build-app.sh

DIST_DIR="$ROOT_DIR/dist"
STAGE_DIR="$DIST_DIR/dmg-stage"
DMG_NAME="TrippyVisualizer-${APP_VERSION}.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"

rm -rf "$STAGE_DIR" "$DMG_PATH" "${DMG_PATH}.sha256"
mkdir -p "$STAGE_DIR"

cp -R "$ROOT_DIR/TrippyVisualizer.app" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"

echo "Creating $DMG_PATH..."
hdiutil create \
  -volname "Trippy Visualizer ${APP_VERSION}" \
  -srcfolder "$STAGE_DIR" \
  -ov -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGE_DIR"

if [[ -n "${CODESIGN_IDENTITY:-}" && "$CODESIGN_IDENTITY" != "-" ]]; then
  codesign --force --timestamp --sign "$CODESIGN_IDENTITY" "$DMG_PATH"
fi

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  echo "Submitting $DMG_PATH for Apple notarization (profile: $NOTARY_PROFILE)..."
  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG_PATH"
fi

(cd "$DIST_DIR" && shasum -a 256 "$DMG_NAME" > "${DMG_NAME}.sha256")
echo "Packaged DMG: $DMG_PATH"
cat "${DMG_PATH}.sha256"
