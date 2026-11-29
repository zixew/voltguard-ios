#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

DERIVED_DIR="$ROOT_DIR/.build/ipa-derived"
DIST_DIR="$ROOT_DIR/dist"
rm -rf "$DERIVED_DIR" "$DIST_DIR"
mkdir -p "$DIST_DIR"

echo "==> Building Release iOS app (unsigned for sideload IPA)..."
xcodebuild build \
  -project VoltGuard.xcodeproj \
  -scheme VoltGuard \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath "$DERIVED_DIR" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY=""

APP_PATH="$DERIVED_DIR/Build/Products/Release-iphoneos/VoltGuard.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "VoltGuard.app not found at $APP_PATH" >&2
  exit 1
fi

STAGE_DIR="$DIST_DIR/Payload"
mkdir -p "$STAGE_DIR"
cp -R "$APP_PATH" "$STAGE_DIR/VoltGuard.app"

(cd "$DIST_DIR" && zip -qry "VoltGuard-iOS.ipa" Payload)
rm -rf "$STAGE_DIR"

shasum -a 256 "$DIST_DIR/VoltGuard-iOS.ipa" | awk '{print $1}' > "$DIST_DIR/VoltGuard-iOS.ipa.sha256"
echo "==> Packaged $DIST_DIR/VoltGuard-iOS.ipa"
