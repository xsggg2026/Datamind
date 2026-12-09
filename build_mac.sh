#!/usr/bin/env bash
# Build a distributable macOS app for DataMind (Apple Silicon).
#
# Produces, in dist/:
#   DataMind-<version>-macos-<arch>.zip  (: DataMind.app + USER_GUIDE.txt)
#   DataMind-<version>-macos-<arch>.dmg  (drag-to-Applications installer)
#
# Usage: ./build_mac.sh [version]
#   version defaults to the latest git tag (v-prefix stripped), else 1.0.0.
#
# Notes on signing: the bundle is signed ad-hoc (`codesign -s -`), which is what
# an unsigned open-source release can do without a paid Apple Developer ID.
# macOS therefore asks the user to confirm on first launch; USER_GUIDE.txt walks
# them through it. If you later obtain a Developer ID, set CODESIGN_IDENTITY and
# the same script will sign for real (notarization still needs NOTARY_* creds).
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="DataMind"
BUNDLE_ID="com.datamind.datamind"
MIN_MACOS="11.0"

VERSION_INPUT="${1:-}"
if [ -z "$VERSION_INPUT" ]; then
  VERSION_INPUT="$(git describe --tags --abbrev=0 2>/dev/null || echo v1.0.0)"
fi
# Bundle metadata wants a numeric version; artifact names keep the "v" prefix
# so they match the tag and the names used in the README / release notes.
VERSION_PLAIN="${VERSION_INPUT#v}"
VERSION_TAG="v${VERSION_PLAIN}"

ARCH="$(uname -m)"
case "$ARCH" in
  arm64) ;;
  x86_64) ;;
  *) echo "Unsupported macOS architecture: $ARCH" >&2; exit 1 ;;
esac

ZIP_NAME="DataMind-${VERSION_TAG}-macos-${ARCH}.zip"
DMG_NAME="DataMind-${VERSION_TAG}-macos-${ARCH}.dmg"

echo "==> Building ${APP_NAME} ${VERSION_PLAIN} for macOS ${ARCH}"

rm -rf build dist
mkdir -p build

# --- App icon: derive .icns from the committed PWA PNG (no extra tooling) -----
ICON_ARGS=()
SRC_ICON="static/icons/icon-512.png"
if [ -f "$SRC_ICON" ] && command -v iconutil >/dev/null 2>&1; then
  ICONSET="build/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$SRC_ICON" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    retina=$((size * 2))
    sips -z "$retina" "$retina" "$SRC_ICON" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  if iconutil -c icns "$ICONSET" -o build/AppIcon.icns >/dev/null 2>&1; then
    ICON_ARGS=(--icon build/AppIcon.icns)
    echo "==> Icon: build/AppIcon.icns"
  else
    echo "==> Icon: iconutil failed, falling back to the default bundler icon"
  fi
else
  echo "==> Icon: source PNG missing, falling back to the default bundler icon"
fi

# --- PyInstaller app bundle ---------------------------------------------------
python -m PyInstaller \
  --noconfirm --clean --windowed \
  --name "$APP_NAME" \
  --osx-bundle-identifier "$BUNDLE_ID" \
  --collect-submodules numpy \
  --collect-submodules pandas \
  --collect-submodules openpyxl \
  --collect-submodules pypdf \
  --add-data "templates:templates" \
  --add-data "static:static" \
  ${ICON_ARGS[@]+"${ICON_ARGS[@]}"} \
  web_portal.py

APP="dist/${APP_NAME}.app"
PLIST="$APP/Contents/Info.plist"
[ -d "$APP" ] || { echo "Build produced no $APP" >&2; exit 1; }

# --- Metadata: real version + identifier + minimum system ---------------------
plist_set() {
  local key="$1" value="$2"
  /usr/libexec/PlistBuddy -c "Set :${key} \"${value}\"" "$PLIST" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :${key} string \"${value}\"" "$PLIST"
}

plist_set CFBundleIdentifier "$BUNDLE_ID"
plist_set CFBundleShortVersionString "$VERSION_PLAIN"
plist_set CFBundleVersion "$VERSION_PLAIN"
plist_set CFBundleName "$APP_NAME"
plist_set LSMinimumSystemVersion "$MIN_MACOS"
plist_set NSHumanReadableCopyright "MIT licensed. Report issues on GitHub."
plist_set NSHighResolutionCapable true

# --- Ad-hoc signing (required for arm64 binaries to launch at all) ------------
IDENTITY="${CODESIGN_IDENTITY:--}"
xattr -cr "$APP" 2>/dev/null || true
echo "==> Signing with identity: ${IDENTITY}"
codesign --force --deep --sign "$IDENTITY" --timestamp=none "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

# --- Zip: app bundle + Chinese user guide ------------------------------------
ZIP_STAGE="dist/${APP_NAME}-${VERSION_TAG}-macos-${ARCH}"
rm -rf "$ZIP_STAGE"
mkdir -p "$ZIP_STAGE"
ditto "$APP" "$ZIP_STAGE/${APP_NAME}.app"
cp USER_GUIDE_MAC.txt "$ZIP_STAGE/USER_GUIDE.txt"
(cd dist && ditto -c -k --sequesterRsrc --keepParent "${APP_NAME}-${VERSION_TAG}-macos-${ARCH}" "$ZIP_NAME")

# --- DMG: classic drag-to-Applications installer ------------------------------
DMG_STAGE="build/dmg"
rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
ditto "$APP" "$DMG_STAGE/${APP_NAME}.app"
cp USER_GUIDE_MAC.txt "$DMG_STAGE/USER_GUIDE.txt"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -volname "${APP_NAME} ${VERSION_PLAIN}" \
  -srcfolder "$DMG_STAGE" -ov -format UDZO "dist/${DMG_NAME}" >/dev/null

# --- Report -------------------------------------------------------------------
echo
echo "==> Artifacts"
ls -lh "dist/${ZIP_NAME}" "dist/${DMG_NAME}"
shasum -a 256 "dist/${ZIP_NAME}" "dist/${DMG_NAME}"
echo
echo "Done."
echo "  zip: dist/${ZIP_NAME}"
echo "  dmg: dist/${DMG_NAME}"
