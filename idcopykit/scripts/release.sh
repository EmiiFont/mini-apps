#!/bin/bash
# Release build: archive + TestFlight upload with cloud signing via ASC API key.
# Env: ISSUER_ID required. Optional: TEAM_ID (default DCD82H7F8R), BUNDLE_ID.
set -euo pipefail

TEAM_ID="${TEAM_ID:-DCD82H7F8R}"
BUNDLE_ID="${BUNDLE_ID:-com.dominocode.idcopykit}"
ISSUER_ID="${ISSUER_ID:?Export ISSUER_ID (UUID from Integrations page)}"
KEY_PATH="${KEY_PATH:-$HOME/.appstoreconnect/AuthKey.p8}"
KEY_ID="U693X7NVKN"
SCHEME="IDCopyKit"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCHIVE="$ROOT/build/IDCopyKit.xcarchive"

mkdir -p "$ROOT/build"

cat > "$ROOT/build/ExportOptions.plist" <<PLEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>app-store-connect</string>
    <key>teamID</key><string>$TEAM_ID</string>
    <key>uploadSymbols</key><true/>
    <key>destination</key><string>upload</string>
    <key>signingStyle</key><string>automatic</string>
</dict>
</plist>
PLEOF

cd "$ROOT"

echo "▸ Archiving..."
xcodebuild \
  -project IDCopyKit.xcodeproj \
  -scheme "$SCHEME" \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID" \
  archive | tail -3

echo "▸ Exporting + uploading to App Store Connect (TestFlight)..."
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$ROOT/build/ExportOptions.plist" \
  -allowProvisioningUpdates | tail -15

echo "▸ Upload complete. The build processes for ~15 minutes, then:"
echo "  ASC → TestFlight → install on your phone; icon + screenshots go live with it."
