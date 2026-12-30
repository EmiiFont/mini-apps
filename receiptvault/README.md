# Receipt Vault

On-device return-window and warranty vault with local deadline notifications and warranty-claim PDF exports.

## Core features
- Scan paper receipts with VisionKit auto-edge detection, or import from photo library (up to 6 photos per item)
- Return presets (14/30/60/90 days), warranty presets (6mo/1yr/2yr), or custom day length
- Visual countdown, progress bar, filters (All / Expiring ≤7d / Returns / Warranties / Expired) and search
- **Local push notifications** scheduled at 9:00 AM on your phone (1, 3, or 7 days before deadline) — tap a notification to open that receipt
- Share original photos via iOS share sheet (send to Files, iCloud Drive, Google Drive — user-controlled backup)
- **Honest pricing:** free for 5 vault items; **$4.99 one-time Pro** unlocks unlimited items + formatted claim PDF export (summary cover page + receipt pages)
- Built with `@Observable` models, native `Tab` navigation, semantic Light/Dark colors, 44pt touch targets, verified SF Symbols, no alpha icon channel

## Build
```bash
xcodegen generate
xcodebuild -project ReceiptVault.xcodeproj -scheme ReceiptVault -destination 'generic/platform=iOS Simulator' build
```

## Debug screenshot flags
`--demo` (seeds 4 sample items), `--seed-photo-demo` (attaches a synthetic receipt image to first item),
`--open-first` (pushes first item detail), `--show-paywall` (opens Pro screen with $4.99 label),
`--show-add` (opens New Receipt form), `--show-settings` (opens Settings tab), `--verify-symbols` (checks SF Symbols).
