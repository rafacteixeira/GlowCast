#!/bin/bash
# Builds, signs, notarizes and publishes a release that anyone can download and open.
#   Scripts/release.sh 1.2 "What changed, in a line or two"
#   PUBLISH=0 Scripts/release.sh 1.2      (everything except publishing)
# Needs a "Developer ID Application" certificate, a notarytool keychain profile
# (NOTARY_PROFILE, default transcriber-notary) and gh signed in with access to REPO.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:?usage: Scripts/release.sh VERSION [NOTES]}"
NOTES="${2:-GlowCast $VERSION}"
REPO="${REPO:-rafacteixeira/GlowCast}"
PROFILE="${NOTARY_PROFILE:-transcriber-notary}"
APP=build/GlowCast.app
ZIP="build/GlowCast-$VERSION.zip"
fail() { echo "error: $1; nothing was published" >&2; exit 1; }

[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)+$ ]] || fail "the version must look like 1.2"
[ -z "$(git status --porcelain)" ] || fail "commit your changes first"
IDENTITY="$(security find-identity -v -p codesigning \
    | sed -n 's/^.*"\(Developer ID Application: .*\)"$/\1/p' | head -1)"
[ -n "$IDENTITY" ] || fail "no Developer ID certificate in the keychain"

bash Scripts/test.sh || fail "the tests failed"
UNIVERSAL=1 bash Scripts/make_app.sh

# Own bundle id, so this build and the original app never share settings or permissions.
plist() { /usr/libexec/PlistBuddy -c "Set :$1 $2" "$APP/Contents/Info.plist"; }
plist CFBundleIdentifier com.rafacteixeira.glowcast
plist CFBundleShortVersionString "$VERSION"
plist CFBundleVersion "$(git rev-list --count HEAD)"
cp LICENSE "$APP/Contents/Resources/LICENSE"

codesign --force --options runtime --timestamp --entitlements Scripts/GlowCast.entitlements --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict "$APP" || fail "the signature check failed"

rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "==> notarizing (usually a few minutes)"
RESULT="$(xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait --output-format json)" || true
[[ "$RESULT" =~ \"status\"\ *:\ *\"Accepted\" ]] || fail "notarization failed: $RESULT"
xcrun stapler staple "$APP" || fail "stapling failed"
spctl --assess --type execute -vv "$APP" || fail "the Gatekeeper check failed"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"   # again, now with Apple's ticket inside

if [ "${PUBLISH:-1}" = 0 ]; then echo "==> ready, not published: $ZIP"; exit 0; fi
git fetch -q "https://github.com/$REPO" main
[ "$(git rev-parse HEAD)" = "$(git rev-parse FETCH_HEAD)" ] || fail "push this commit to main on $REPO first"
gh release create "v$VERSION" "$ZIP" --repo "$REPO" --target "$(git rev-parse HEAD)" \
    --title "GlowCast $VERSION" --notes "$NOTES"
