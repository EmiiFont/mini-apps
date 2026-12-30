import UIKit

/// Exports a clean warranty/return claim PDF: a summary cover page with
/// item details and deadline, followed by each receipt photo on its own page.
nonisolated enum ClaimPDFExporter {
    static func export(item: VaultItem) async -> Data? {
        let filenames = item.photoFilenames
        let meta = ClaimMeta(
            name: item.name, merchant: item.merchant, category: item.category.label,
            purchaseDate: item.purchaseDate, expiryDate: item.expiryDate, windowDays: item.windowDays,
            daysLeft: item.daysRemaining(), notes: item.notes
        )
        return await Task.detached(priority: .userInitiated) {
            render(meta: meta, filenames: filenames)
        }.value
    }

    private struct ClaimMeta {
        let name, merchant, category: String
        let purchaseDate, expiryDate: Date
        let windowDays, daysLeft: Int
        let notes: String
    }

    private static func render(meta: ClaimMeta, filenames: [String]) -> Data {
        let page = CGSize(width: 595.28, height: 841.89) // A4 at 72pt
        let margin: CGFloat = 48
        let bounds = CGRect(origin: .zero, size: page)

        let df = DateFormatter()
        df.dateStyle = .medium

        let r = UIGraphicsPDFRenderer(bounds: bounds)
        return r.pdfData { ctx in
            // Page 1 — claim summary
            ctx.beginPage()
            UIColor.white.setFill()
            ctx.fill(bounds)

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 26),
                .foregroundColor: UIColor.black
            ]
            ("Warranty / Return Claim Record" as NSString).draw(at: CGPoint(x: margin, y: margin + 20), withAttributes: titleAttrs)

            var y = margin + 100
            let rows: [(String, String)] = [
                ("Item", meta.name),
                ("Merchant / Store", meta.merchant.isEmpty ? "—" : meta.merchant),
                ("Record type", meta.category),
                ("Purchase date", df.string(from: meta.purchaseDate)),
                ("Deadline date", df.string(from: meta.expiryDate)),
                ("Window length", "\(meta.windowDays) days"),
                ("Status today", meta.daysLeft >= 0 ? "Valid — \(meta.daysLeft) days remaining" : "Expired (\(-meta.daysLeft) days ago)"),
            ]
            for (label, value) in rows {
                (label.uppercased() as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11, weight: .bold),
                    .foregroundColor: UIColor.darkGray
                ])
                (value as NSString).draw(in: CGRect(x: margin, y: y + 18, width: page.width - margin * 2, height: 44), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 17, weight: .regular),
                    .foregroundColor: UIColor.black
                ])
                y += 72
                UIColor(white: 0.88, alpha: 1).setFill()
                ctx.cgContext.fill(CGRect(x: margin, y: y - 12, width: page.width - margin * 2, height: 1))
            }

            if !meta.notes.isEmpty {
                y += 16
                ("NOTES" as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: UIColor.darkGray
                ])
                (meta.notes as NSString).draw(in: CGRect(x: margin, y: y + 20, width: page.width - margin * 2, height: 100), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.black
                ])
            }

            let footer = "Generated locally on device by Receipt Vault — no personal data was uploaded."
            (footer as NSString).draw(at: CGPoint(x: margin, y: page.height - 70), withAttributes: [
                .font: UIFont.systemFont(ofSize: 10), .foregroundColor: UIColor.gray
            ])

            // Pages 2+ — each receipt photo fitted inside page margins
            for filename in filenames {
                guard let img = PhotoStore.loadImage(named: filename) else { continue }
                ctx.beginPage()
                UIColor.white.setFill()
                ctx.fill(bounds)

                let maxW = page.width - margin * 2
                let maxH = page.height - margin * 2
                let scale = min(maxW / img.size.width, maxH / img.size.height)
                let drawSize = CGSize(width: img.size.width * scale, height: img.size.height * scale)
                let drawRect = CGRect(
                    x: (page.width - drawSize.width) / 2,
                    y: (page.height - drawSize.height) / 2,
                    width: drawSize.width, height: drawSize.height
                )
                img.draw(in: drawRect)
            }
        }
    }
}
