# Passport & ID Scan to PDF

Scan an ID front + back, place both sides on one page at exact real-world
dimensions, watermark it for safety, and compress it to portal upload limits.
Free scan → preview → export with watermark; one honest $7.99 unlock removes
the watermark. No accounts. No uploads. Everything runs on-device.

Positioning (from complaint mining of 2,380 live reviews — see
`research_notes/ID scanner gap mining/`): the category is a wall of
$4.99–9.99/**week** subscriptions with 41–48% money-complaint share and
verbatim "why is there no one-time option" rage. This app is the honest
alternative, aimed at the ID/passport submission job ("id to pdf",
"scan id front and back on one page", "under 1 MB") where no dedicated
incumbent has ratings.

## Project layout

```
project.yml              XcodeGen spec (optional — manual setup below also works)
IDCopyKit/
  IDCopyKitApp.swift     App entry, holds document + store objects
  HomeView.swift         Main screen: sides, page settings, export
  PageSpec.swift         A4/Letter + ID-1/passport size presets (exact points)
  ScanDocument.swift     Two-image model + normalized corner struct
  ImageOps.swift         Perspective correction, color modes, JPEG size targeting
  PDFBuilder.swift       One-page exact-size PDF, watermark, file-size targeting
  ScannerView.swift      VisionKit document scanner (free, on-device)
  GalleryPicker.swift    PHPicker (no photo permission needed)
  CornerAdjustView.swift Draggable 4-corner perspective crop
  PDFPreviewView.swift   PDFKit preview + share sheet
  PaywallView.swift      The one honest paywall
  StoreManager.swift     StoreKit 2, non-consumable unlock
  Products.storekit      Local StoreKit config for testing purchases in Xcode
```

## Build & run

### Option A — XcodeGen (fastest)

```bash
brew install xcodegen
cd id-copy-kit
xcodegen
open IDCopyKit.xcodeproj
```

### Option B — manual Xcode project

1. Xcode → New Project → iOS App. Name: `IDCopyKit`, interface: SwiftUI.
   Set bundle ID to `com.yourname.idcopykit` (or edit `StoreManager.productID`).
2. Delete the template `ContentView.swift`.
3. Add every file from `IDCopyKit/` to the project.
4. In the target's Info tab, add:
   `NSCameraUsageDescription` — "The camera captures your ID or document.
   Everything stays on your phone — nothing is uploaded."

### Test purchases locally (no App Store Connect needed)

1. Xcode → Edit Scheme → Run → Options → StoreKit Configuration →
   select `Products.storekit`.
2. Run in the simulator, tap **Unlock** — the $7.99 non-consumable is
   simulated locally, including restore.

## App Store Connect (for TestFlight / launch)

1. Sign the Paid Applications Agreement.
2. Create In-App Purchase: **Non-Consumable**, product ID
   `com.idcopykit.unlock`, price tier $7.99 (Tier 8), name "Passport & ID Scan to PDF
   Unlock".
3. Privacy nutrition label: **Data Not Collected** — this is a marketing
   asset, put it in your subtitle/reviews strategy.

## Launch checklist (from the research)

- [ ] Subtitle/job keywords: "id card to pdf", "scan id front and back",
      "under 1 MB" — avoid the polluted "id scanner" head term
- [ ] Screenshots show: one-page exact-size layout, size-target menu,
      watermark stamp, "No subscription. No uploads." banner
- [ ] Copy uses mined complaint language ("no pay-to-export", "your file
      fits the portal the first time")
- [ ] Free tier genuinely complete (scan → preview → watermarked export);
      the unlock only removes the watermark + raises resolution
- [ ] Test: 500 KB export actually fits (USCIS is 12 MB, RentCafe ~5 MB,
      KYC portals 10 KB–5 MB — the small targets are the selling point)
- [ ] App Privacy section + "on-device only" claim is literally true

## Cut from MVP on purpose (see research flags)

- **PDF password**: portals like USCIS reject encrypted PDFs, and PDFKit's
  AES-256 support is undocumented. Revisit only as an opt-in expert feature.
- **Manual SKU for other IDs** beyond ID-1 and passport page
- **Android version** (Kotlin + ML Kit Document Scanner — free, on-device,
  no quotas) and **PDFBox-Android (Apache 2.0)** for AES-256 there
- **Batch mode**, OCR autofill of the watermark purpose, auto rectangle
  detection for gallery imports

## Revenue math that justifies the scope

$3.99 one-time → ~251 sales/month = $1K MRR. At a 2–3% export-unlock
conversion that needs ~8–12K downloads/month — reachable on long-tail ASO
in a category where the dedicated "id to pdf" ranking is empty. Lower price
point sits inside the $2.99–15 range users name unprompted in reviews.
