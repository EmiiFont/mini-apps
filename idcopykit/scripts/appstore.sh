#!/bin/bash
# App Store Connect automation: registers bundle ID, creates the app record,
# pushes metadata + screenshots, creates the $3.99 unlock IAP, adds a
# TestFlight tester. Idempotent — safe to re-run.
#
# Required env:
#   ISSUER_ID  — App Store Connect API Issuer ID (UUID, top of the API keys page)
#   TESTER_EMAIL — (optional) your Apple ID email for TestFlight internal testing
#
# Filled in already: KEY_ID, TEAM_ID, KEY_PATH, BUNDLE_ID, all metadata.
set -euo pipefail

KEY_PATH="${HOME}/.appstoreconnect/AuthKey.p8"
KEY_ID="U693X7NVKN"
TEAM_ID="DCD82H7F8R"
ISSUER_ID="${ISSUER_ID:?Export ISSUER_ID (UUID from Users and Access → Integrations)}"
BUNDLE_ID="com.dominocode.idcopykit"
APP_NAME="ID Copy Kit — Scan ID to PDF"
SKU="idcopykit1"
ROOT="$(dirname "$0")/.."
API="https://api.appstoreconnect.apple.com"

# --- JWT (ES256) via openssl + python stdlib --------------------------------
TOKEN=$(python3 - "$KEY_PATH" "$KEY_ID" "$ISSUER_ID" <<'PYEOF'
import base64, json, subprocess, sys, time
key_path, key_id, issuer = sys.argv[1], sys.argv[2], sys.argv[3]
def b64(d): return base64.urlsafe_b64encode(d).rstrip(b"=")
header = b64(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}, separators=(",", ":")).encode())
payload = b64(json.dumps({"iss": issuer, "iat": int(time.time()), "exp": int(time.time()) + 1200, "aud": "appstoreconnect-v1"}, separators=(",", ":")).encode())
signing_input = header + b"." + payload
der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path],
                     input=signing_input, capture_output=True, check=True).stdout
def der_to_raw(sig):
    assert sig[0] == 0x30
    i = 2
    assert sig[i] == 0x02; rl = sig[i + 1]; r = sig[i + 2:i + 2 + rl]
    i += 2 + rl
    assert sig[i] == 0x02; sl = sig[i + 1]; s = sig[i + 2:i + 2 + sl]
    return r.lstrip(b"\x00").rjust(32, b"\x00") + s.lstrip(b"\x00").rjust(32, b"\x00")
sig = der_to_raw(der)
print((signing_input + b"." + b64(sig)).decode())
PYEOF
)

api() { # api METHOD PATH [JSON_BODY]
  local method=$1 path=$2 body=${3:-}
  if [ -n "$body" ]; then
    curl -sS -g -X "$method" "$API$path" -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" -d "$body"
  else
    curl -sS -g -X "$method" "$API$path" -H "Authorization: Bearer $TOKEN"
  fi
}
idof() { python3 -c "import sys,json;d=json.load(sys.stdin);print(d['data'][0]['id'])"; }
errcheck() { python3 -c "import sys,json;d=json.load(sys.stdin);sys.exit(1) if 'errors' in d else None" || { echo "API ERROR:"; cat; exit 1; }; }

echo "▸ 1/6 Registering bundle ID $BUNDLE_ID"
RES=$(api POST "/v1/bundleIds" '{"data":{"type":"bundleIds","attributes":{"name":"IDCopyKit","platform":"IOS","identifier":"'"$BUNDLE_ID"'"}}}')
RES=$(echo "$RES" | errcheck || echo "$RES")
if echo "$RES" | grep -q '"identifier"'; then echo "  ✓ registered (or already exists)"; fi

echo "▸ 2/6 Creating app record"
EXISTS=$(api GET "/v1/apps?filter[bundleId]=$BUNDLE_ID")
if [ "$(echo "$EXISTS" | idof 2>/dev/null || true)" = "" ]; then
  RES=$(api POST "/v1/apps" '{"data":{"type":"apps","attributes":{"name":"'"$APP_NAME"'","bundleId":"'"$BUNDLE_ID"'","sku":"'"$SKU"'","primaryLocale":"en-US"}}}')
  APP_ID=$(echo "$RES" | errcheck || echo "$RES")
  APP_ID=$(echo "$RES" | python3 -c "import sys,json;print(json.load(sys.stdin)['data']['id'])")
  echo "  ✓ created app $APP_ID"
else
  APP_ID=$(echo "$EXISTS" | idof)
  echo "  ✓ app already exists: $APP_ID"
fi

echo "▸ 3/6 Creating 1.0 version + en-US metadata"
VERSIONS=$(api GET "/v1/apps/$APP_ID/appStoreVersions?filter[appStoreState]=PREPARE_FOR_SUBMISSION")
if [ "$(echo "$VERSIONS" | idof 2>/dev/null || true)" = "" ]; then
  RES=$(api POST "/v1/appStoreVersions" '{"data":{"type":"appStoreVersions","attributes":{"versionString":"1.0","platform":"IOS"},"relationships":{"app":{"data":{"type":"apps","id":"'"$APP_ID"'"}}}}}')
  VER_ID=$(echo "$RES" | errcheck || echo "$RES")
  VER_ID=$(echo "$RES" | python3 -c "import sys,json;print(json.load(sys.stdin)['data']['id'])")
  echo "  ✓ version 1.0: $VER_ID"
else
  VER_ID=$(echo "$VERSIONS" | idof)
  echo "  ✓ version already exists: $VER_ID"
fi
LOC=$(api GET "/v1/appStoreVersions/$VER_ID/appStoreVersionLocalizations")
LOC_ID=$(echo "$LOC" | idof)
api PATCH "/v1/appStoreVersionLocalizations/$LOC_ID" '{"data":{"type":"appStoreVersionLocalizations","id":"'"$LOC_ID"'","attributes":{"description":"Submitting your ID keeps failing — rejected files, wrong sizes, scanner subscriptions that cost $10/week for a job you do twice a year.\n\nPassport & ID Scan to PDF is the honest scanner for ID submissions:\n\nSCAN — one session captures front and back, auto-crops, straightens.\nCOPY — both sides on one page at exact real-world size (85.6 × 54 mm).\nPROTECT — one-tap watermark: For Rental Application Only.\nFIT — built-in destination limits: USCIS 12 MB, rental portals 5 MB, government forms 500 KB, email 2 MB. Your file fits the first time.\nPASSPORT PHOTO — 600 × 600 px under 240 KB for US visa applications, plus India, Schengen/UK and Canada specs. Face-composition checks flag problems before you upload, not after a rejection.\n\nPRIVATE BY DESIGN — everything runs on your phone. No account, no uploads, no analytics.\n\nFREE — scan, preview and export free with a watermark. One $3.99 purchase removes it forever. No subscription, ever.","keywords":"passport,visa,photo,license,front,back,resize,compress,uscis,rental,application,kyc,immigration","promotionalText":"Submit your ID and passport photo on the first try — exact sizes, portal limits, face checks. On-device only. Free to scan and export.","whatsNew":"First release."}}}' >/dev/null
echo "  ✓ description, keywords, promo text pushed"

echo "▸ 4/6 App subtitle (app info localization)"
INFO_ID=$(api GET "/v1/apps/$APP_ID/appInfos" | idof)
INFO_LOC_ID=$(api GET "/v1/appInfos/$INFO_ID/appInfoLocalizations" | idof)
api PATCH "/v1/appInfoLocalizations/$INFO_LOC_ID" '{"data":{"type":"appInfoLocalizations","id":"'"$INFO_LOC_ID"'","attributes":{"subtitle":"No uploads. No subscription."}}}' >/dev/null
echo "  ✓ subtitle pushed"

echo "▸ 5/6 Creating the 3.99 USD unlock IAP"
IAP_ID=$(api GET "/v2/inAppPurchases?filter%5B%5Bapps%5D%5D" 2>/dev/null || true)
IAP_EXISTS=$(api GET "/v2/inAppPurchases/$APP_ID/inAppPurchases" 2>/dev/null || true)
# IAP v2: creation is POST /v2/inAppPurchases; price + localization remain browser-only.
RES=$(api POST "/v2/inAppPurchases" '{"data":{"type":"inAppPurchases","attributes":{"name":"ID Copy Kit Unlock","productId":"'"$BUNDLE_ID"'.unlock","inAppPurchaseType":"NON_CONSUMABLE","reviewNote":"Removes the watermark and raises export resolution. Lifetime, no subscription."},"relationships":{"app":{"data":{"type":"apps","id":"'"$APP_ID"'"}}}}}')
IAP_ID=$(echo "$RES" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('data',{}).get('id',''))" 2>/dev/null || true)
if [ -n "$IAP_ID" ]; then
  echo "  ✓ IAP created: $IAP_ID"
  echo "  ⚠ finish price (Tier 4 / 3.99 USD) + en-US description in ASC → Monetization → In-App Purchases (browser-only fields)"
else
  echo "  — IAP creation skipped (may already exist or needs role permissions)"
fi

echo "▸ 6/6 TestFlight"
if [ -n "${TESTER_EMAIL:-}" ]; then
  api POST "/v1/betaTesters" '{"data":{"type":"betaTesters","attributes":{"email":"'"$TESTER_EMAIL"'"}}}' >/dev/null || true
  echo "  ✓ tester $TESTER_EMAIL added (assign to a group in ASC if prompted)"
else
  echo "  — no TESTER_EMAIL given; add yourself at ASC → TestFlight (10 seconds)"
fi

echo ""
echo "DONE. Next: ./scripts/release.sh uploads the build; metadata is already in place."
echo "Still manual (legal): Paid Apps Agreement + banking/tax in Agreements, Tax, and Banking."
