# App Store listing — copy & paste into App Store Connect

## Identity
- **App Name:** Passport & ID Scan to PDF
- **Subtitle:** No uploads. No subscription.
- **Bundle ID:** com.dominocode.idcopykit (IAP: com.dominocode.idcopykit.unlock)
- **Primary Category:** Utilities · **Secondary:** Photo & Video
- **Price:** Free with $3.99 non-consumable IAP (`com.dominocode.idcopykit.unlock`)

## Keywords (100 chars max — none repeat name/subtitle words)
```
passport,visa,photo,license,front,back,resize,compress,uscis,rental,application,kyc,immigration
```

## Promotional text (170 chars max, editable any time)
```
Submit your ID and passport photo on the first try — exact sizes, portal
limits, face checks. On-device only. Free to scan and export.
```

## Description (first 3 lines carry everything)
```
Submitting your ID keeps failing — rejected files, wrong sizes, scanner
subscriptions that cost $10/week for a job you do twice a year.

Passport & ID Scan to PDF is the honest scanner for ID submissions:

SCAN — one session captures front and back, auto-crops, straightens.
COPY — both sides on one page at exact real-world size (85.6 × 54 mm).
PROTECT — one-tap watermark: "For Rental Application Only — Dec 2026".
FIT — built-in destination limits: USCIS 12 MB, rental portals 5 MB,
government forms 500 KB, email 2 MB. Your file fits the first time.
PASSPORT PHOTO — 600 × 600 px under 240 KB for US visa applications,
plus India, Schengen/UK and Canada specs. Face-composition checks
(head height, centering, eye line, background) flag problems before
you upload, not after a rejection.

PRIVATE BY DESIGN — everything runs on your phone. No account, no
uploads, no analytics. The privacy label says "Data Not Collected"
and we mean it.

FREE — scan, preview and export free with a watermark. One $3.99
purchase removes it forever. No subscription, ever.

Download, scan both sides, submit. Done.
```

## What's New (1.0)
```
First release: ID-to-PDF copies at exact real-world size, portal file-size
profiles, passport/visa photo mode with composition checks, privacy
watermark — all on-device.
```

## Privacy nutrition label (Data Not Collected)
- Data Used to Track You: none
- Data Linked to You: none
- Data Not Linked to You: none
(No SDKs, no analytics, no network calls — verifiable in source.)

## IAP setup (App Store Connect → Features → In-App Purchases)
1. Paid Applications agreement must be signed (Agreements, Tax, and Banking)
2. Non-Consumable: product ID `com.dominocode.idcopykit.unlock`, price $3.99 (Tier 4)
3. Display name: "ID Copy Kit Unlock" — description: removes watermark, high-res export, lifetime
4. Add a screenshot of the paywall screen for review

## Review notes (paste into App Review information)
```
Demo: tap the gallery icon on "Front" and choose any photo of a document.
The unlock purchase is a non-consumable IAP; it can be tested in sandbox.
No account or sign-in is required for any feature — by design.
```

## Screenshot plan (6.9" + 6.1" sets, use --demo build)
1. Onboarding — "Your ID never leaves your phone"
2. Document home, both sides filled, live page preview + watermark
3. Destination settings expanded (USCIS / rental / government profiles)
4. Passport photo tab with green "All checks passed"
5. PDF preview with size badge
6. Paywall

Capture: `xcrun simctl io <dev> screenshot` on an iPhone 18 Pro Max sim
(runs the app with `--demo` for filled content).
