#!/bin/sh
# Builds build/ToadDeck.app: release build, app icon drawn by the app itself, Info.plist, signature.
set -e
cd "$(dirname "$0")/.."
A=build/ToadDeck.app
VERSION=$(cat .version)
swift build -c release
rm -rf "$A" && mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
cp .build/release/ToadDeck "$A/Contents/MacOS/ToadDeck"

# App icon, drawn by the app itself (same art as the sidebar logo).
T=$(mktemp -d) && mkdir "$T/AppIcon.iconset"
"$A/Contents/MacOS/ToadDeck" --make-iconset "$T/AppIcon.iconset"
iconutil -c icns "$T/AppIcon.iconset" -o "$A/Contents/Resources/AppIcon.icns"
rm -rf "$T"

cp Resources/Info.plist "$A/Contents/Info.plist"
for kv in "CFBundleShortVersionString $VERSION" "CFBundleVersion $VERSION"; do
    /usr/libexec/PlistBuddy -c "Set :${kv%% *} ${kv#* }" "$A/Contents/Info.plist"
done

# Signing. With the local certificate (make-cert.sh) the signature stays the same
# across rebuilds. Without it, plain ad-hoc.
# SIGN_ID="..." overrides the identity.
IDENT="${SIGN_ID:-}"
if [ -z "$IDENT" ] && security find-identity -p codesigning | grep -q "ToadDeck Local Signing"; then IDENT="ToadDeck Local Signing"; fi
if [ -z "$IDENT" ]; then echo "note: no 'ToadDeck Local Signing' certificate (run Scripts/make-cert.sh once); signing ad-hoc"; IDENT="-"; fi
codesign -s "$IDENT" --force "$A"
echo "Built $(pwd)/$A ($VERSION)"
