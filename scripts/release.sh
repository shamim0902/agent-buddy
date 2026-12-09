#!/bin/bash
# Builds Agent Buddy for other Macs: Release build → signed app → DMG → (optional) notarized + stapled.
#
#   scripts/release.sh [version]          e.g. scripts/release.sh 1.1
#
# Signing: uses your "Developer ID Application" certificate if the keychain has one,
#          otherwise signs ad-hoc (fine for testing; other Macs will warn on first open).
# Notarizing: set NOTARY_PROFILE to a profile saved once with
#   xcrun notarytool store-credentials agentbuddy --apple-id <you> --team-id <TEAMID>
# then run:  NOTARY_PROFILE=agentbuddy scripts/release.sh 1.1
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="AgentBuddy"
VERSION="${1:-$(grep -m1 'MARKETING_VERSION' AgentBuddy.xcodeproj/project.pbxproj | sed -E 's/.*= ([^;]+);/\1/')}"
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
DERIVED="build/release"
DIST="dist"
APP="$DERIVED/Build/Products/Release/$APP_NAME.app"
DMG="$DIST/$APP_NAME-$VERSION.dmg"

echo "▶ Building $APP_NAME $VERSION ($BUILD_NUMBER)…"
rm -rf "$DERIVED/Build/Products/Release"
xcodebuild -project AgentBuddy.xcodeproj -scheme AgentBuddy -configuration Release \
  -derivedDataPath "$DERIVED" -destination 'generic/platform=macOS' \
  MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
  build -quiet

IDENTITY="$(security find-identity -v -p codesigning | grep -m1 'Developer ID Application' | sed -E 's/.*"(.*)"/\1/' || true)"
if [[ -n "$IDENTITY" ]]; then
  echo "▶ Signing with: $IDENTITY"
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
else
  echo "⚠ No 'Developer ID Application' certificate found: signing ad-hoc (testing only, not notarizable)."
  codesign --force --options runtime --sign - "$APP"
fi
codesign --verify --strict --verbose=1 "$APP"

echo "▶ Making ${DMG}…"
mkdir -p "$DIST"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname "Agent Buddy" -srcfolder "$STAGE" -ov -format UDZO "$DMG" -quiet
rm -rf "$STAGE"
[[ -n "$IDENTITY" ]] && codesign --force --timestamp --sign "$IDENTITY" "$DMG"

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  [[ -n "$IDENTITY" ]] || { echo "✗ Notarizing needs a Developer ID certificate."; exit 1; }
  echo "▶ Notarizing (usually 1–5 minutes)…"
  xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG"
  spctl --assess --type open --context context:primary-signature --verbose "$DMG" || true
else
  echo "ℹ Not notarized (set NOTARY_PROFILE to notarize)."
fi

# a fixed name too, so ".../releases/latest/download/AgentBuddy.dmg" always works
cp "$DMG" "$DIST/$APP_NAME.dmg"
shasum -a 256 "$DMG"
echo "✓ Done: $DMG"
