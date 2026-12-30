#!/bin/bash
# Archive the iOS app and upload to App Store Connect (TestFlight).
# Place in the app's scripts/ directory. Expects ../appstore/asc-config.json
#
# Signing: uses the local "Apple Distribution" certificate (create once via
# Xcode → Settings → Accounts → Manage Certificates → +). Falls back to
# cloud signing with the API key when CLOUD_SIGNING=1.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="$ROOT/appstore/asc-config.json"
[ -f "$CONFIG" ] || { echo "Missing $CONFIG — create it (see SKILL.md)"; exit 1; }

TEAM_ID=$(python3 -c "import json;print(json.load(open('$CONFIG'))['team_id'])")
BUNDLE_ID=$(python3 -c "import json;print(json.load(open('$CONFIG'))['bundle_id'])")
ISSUER_ID=$(python3 -c "import json;print(json.load(open('$CONFIG'))['issuer_id'])")
KEY_ID=$(python3 -c "import json;print(json.load(open('$CONFIG'))['key_id'])")
KEY_PATH=$(python3 -c "import json,os;print(os.path.expanduser(json.load(open('$CONFIG'))['key_path']))")
VERSION=$(python3 -c "import json;print(json.load(open('$CONFIG')).get('version','1.0'))")
BUILD=$(python3 -c "import json;print(json.load(open('$CONFIG')).get('build','1'))")
PROJECT=$(find "$ROOT" -maxdepth 1 -name "*.xcodeproj" | head -1)
SCHEME=$(basename "$PROJECT" .xcodeproj)
ARCHIVE="$ROOT/build/$SCHEME.xcarchive"

mkdir -p "$ROOT/build"

cat > "$ROOT/build/ExportOptions.plist" <<PLIST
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
PLIST

echo "▸ Archiving $SCHEME (version $VERSION build $BUILD)..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  CURRENT_PROJECT_VERSION="$BUILD" \
  MARKETING_VERSION="$VERSION" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID" \
  archive | tail -3

echo "▸ Exporting + uploading to App Store Connect..."
# Local signing: works when a distribution certificate is in the keychain
# (Xcode → Settings → Accounts → Manage Certificates → + Apple Distribution).
if [ "${CLOUD_SIGNING:-0}" = "1" ]; then
  xcodebuild -exportArchive -archivePath "$ARCHIVE" \
    -exportOptionsPlist "$ROOT/build/ExportOptions.plist" \
    -allowProvisioningUpdates \
    -authenticationKeyPath "$KEY_PATH" \
    -authenticationKeyID "$KEY_ID" \
    -authenticationKeyIssuerID "$ISSUER_ID" | tail -8
else
  xcodebuild -exportArchive -archivePath "$ARCHIVE" \
    -exportOptionsPlist "$ROOT/build/ExportOptions.plist" \
    -allowProvisioningUpdates | tail -8
fi

echo "▸ Upload complete. The build processes for ~15 minutes, then appears"
echo "  in TestFlight (asc.py betafy wires the group, build, and tester)."
