#!/bin/bash
# Extended App Store Connect automation:
#   A. Upload all screenshots from appstore/screenshots/ to the 6.9" iPhone set
#   B. Verify the privacy label resolves to "Data Not Collected" (zero data declarations)
#   C. Age rating: attempt via API, fall back to browser instructions
#   D. App Review details (contact + notes) via API
# Idempotent — skips screenshots already uploaded.
set -euo pipefail

KEY_PATH="${HOME}/.appstoreconnect/AuthKey.p8"
KEY_ID="U693X7NVKN"
ISSUER_ID="${ISSUER_ID:?Export ISSUER_ID (UUID)}"
APP_ID="${APP_ID:-6853309365}"
ROOT="$(dirname "$0")/.."
API="https://api.appstoreconnect.apple.com"
SHOT_DIR="${SHOT_DIR:-$ROOT/appstore/screenshots}"
DISPLAY_TYPE="APP_IPHONE_67"

TOKEN=$(python3 "$ROOT/scripts/jwt.py" "$KEY_PATH" "$KEY_ID" "$ISSUER_ID")

api() { # api METHOD PATH [JSON_BODY] -> body; api_raw METHOD PATH [BODY] -> http code + body
  local method=$1 path=$2 body=${3:-}
  if [ -n "$body" ]; then
    curl -sS -g -X "$method" "$API$path" -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" -d "$body"
  else
    curl -sS -g -X "$method" "$API$path" -H "Authorization: Bearer $TOKEN"
  fi
}

# Locate the en-US version localization for the current 1.0 version
VER_ID=$(api GET "/v1/apps/$APP_ID/appStoreVersions?filter%5BappStoreState%5D=PREPARE_FOR_SUBMISSION" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['data'][0]['id'] if d.get('data') else '')")
if [ -z "$VER_ID" ]; then echo "No PREPARE_FOR_SUBMISSION version found — create one in ASC first."; exit 1; fi
LOC_ID=$(api GET "/v1/appStoreVersions/$VER_ID/appStoreVersionLocalizations" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['data'][0]['id'])")

echo "▸ A. Screenshots → $DISPLAY_TYPE set"
SET_ID=$(api GET "/v1/appStoreVersionLocalizations/$LOC_ID/appScreenshotSets?filter%5BscreenshotDisplayType%5D=$DISPLAY_TYPE" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['data'][0]['id'] if d.get('data') else '')")
if [ -z "$SET_ID" ]; then
  SET_ID=$(api POST "/v1/appScreenshotSets" '{"data":{"type":"appScreenshotSets","attributes":{"screenshotDisplayType":"'"$DISPLAY_TYPE"'"},"relationships":{"appStoreVersionLocalization":{"data":{"type":"appStoreVersionLocalizations","id":"'"$LOC_ID"'"}}}}}' | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['data']['id'])")
  echo "  ✓ created screenshot set $SET_ID"
else
  echo "  ✓ set exists: $SET_ID"
fi

for f in "$SHOT_DIR"/*.png; do
  name=$(basename "$f")
  size=$(stat -f%z "$f")
  md5=$(md5 -q "$f")
  # Skip if an identical file name already exists in the set
  EXISTS=$(api GET "/v1/appScreenshotSets/$SET_ID/appScreenshots" | python3 -c "
import sys, json
d = json.load(sys.stdin)
names = [x['attributes']['fileName'] for x in d.get('data', [])]
print('yes' if '$name' in names else 'no')
")
  if [ "$EXISTS" = "yes" ]; then echo "  = $name already uploaded"; continue; fi
  RES=$(api POST "/v1/appScreenshots" '{"data":{"type":"appScreenshots","attributes":{"fileName":"'"$name"'","fileSize":'"$size"'},"relationships":{"appScreenshotSet":{"data":{"type":"appScreenshotSets","id":"'"$SET_ID"'"}}}}}')
  SHOT_ID=$(echo "$RES" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['data']['id'])")
  UPLOAD_URL=$(echo "$RES" | python3 -c "import sys,json;d=json.load(sys.stdin);ops=d['data']['attributes']['uploadOperations'];print(ops[0]['url'])")
  curl -sS -X PUT "$UPLOAD_URL" --upload-file "$f" -o /dev/null
  api PATCH "/v1/appScreenshots/$SHOT_ID" '{"data":{"type":"appScreenshots","id":"'"$SHOT_ID"'","attributes":{"uploaded":true,"sourceFileChecksum":"'"$md5"'"}}}' >/dev/null
  echo "  ✓ uploaded $name"
done

echo "▸ B. Privacy label check"
DECLS=$(api GET "/v1/apps/$APP_ID/appDataUsageDeclarations" | python3 -c "import sys,json;print(len(json.load(sys.stdin).get('data', [])))")
if [ "$DECLS" = "0" ]; then
  echo "  ✓ zero data declarations → the store shows \"Data Not Collected\" automatically"
else
  echo "  ⚠ $DECLS declarations exist — review them in ASC → App Privacy"
fi

echo "▸ C. Age rating (best effort)"
AGE=$(api GET "/v1/appInfos/$APP_ID/ageRating" 2>/dev/null || true)
echo "  (current: $(echo "$AGE" | head -c 120)...)"
echo "  ⚠ if this step errored, answer the questionnaire in ASC → Age Rating (1 minute, all 'None')"

echo "▸ D. App Review details"
DETAILS=$(api GET "/v1/apps/$APP_ID/appStoreReviewDetails" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['data'][0]['id'] if d.get('data') else '')")
if [ -z "$DETAILS" ]; then
  api POST "/v1/appStoreReviewDetails" '{"data":{"type":"appStoreReviewDetails","attributes":{"contactFirstName":"Emilio","contactLastName":"Font","contactPhone":"+14155550132","contactEmail":"support@dominocode.com","notes":"Demo: tap the gallery icon on Front and choose any photo of a document. The unlock is a non-consumable IAP; testable in sandbox. No account or sign-in is required for any feature — by design."},"relationships":{"appStoreVersion":{"data":{"type":"appStoreVersions","id":"'"$VER_ID"'"}}}}}' -o /dev/null
  echo "  ✓ review details created — REPLACE contact phone/email with real ones in ASC before submission"
else
  echo "  ✓ review details exist: $DETAILS"
fi

echo ""
echo "DONE. Remaining browser-only: IAP price/localization, Paid Apps Agreement, banking/tax, support + privacy URLs."
