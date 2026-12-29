import UIKit

/// Debug-only: `--demo` fills the document with synthetic sample cards so
/// App Store screenshots show real content. Never included in user flows.
enum DemoCards {
    static func populateIfNeeded(_ document: ScanDocument) {
        guard ProcessInfo.processInfo.arguments.contains("--demo") else { return }
        if document.front == nil { document.front = card(front: true) }
        if document.back == nil { document.back = card(front: false) }
    }

    static func samplePhoto() -> UIImage {
        let size = CGSize(width: 1000, height: 1000)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor(white: 0.93, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            // Neutral portrait placeholder: head + shoulders silhouette
            UIColor(white: 0.45, alpha: 1).setFill()
            let head = CGRect(x: size.width * 0.38, y: size.height * 0.18, width: size.width * 0.24, height: size.height * 0.24)
            UIBezierPath(ovalIn: head).fill()
            let body = UIBezierPath(
                roundedRect: CGRect(x: size.width * 0.28, y: size.height * 0.44, width: size.width * 0.44, height: size.height * 0.40),
                cornerRadius: size.width * 0.08
            )
            body.fill()
        }
    }

    private static func card(front: Bool) -> UIImage {
        let size = CGSize(width: 1000, height: 750)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            // "Table" background
            UIColor(white: 0.22, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            // Card (ID-1 landscape proportions)
            let cardRect = CGRect(x: 100, y: 175, width: 800, height: 500)
            let card = UIBezierPath(roundedRect: cardRect, cornerRadius: 40)
            UIColor.white.setFill()
            card.fill()
            UIColor(white: 0.85, alpha: 1).setStroke()
            card.lineWidth = 3
            card.stroke()

            let title = front ? "SAMPLE LICENSE — FRONT" : "SAMPLE LICENSE — BACK"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 44, weight: .bold),
                .foregroundColor: UIColor(white: 0.25, alpha: 1)
            ]
            (title as NSString).draw(at: CGPoint(x: cardRect.minX + 50, y: cardRect.minY + 50), withAttributes: attrs)

            if front {
                // Photo box
                UIColor(white: 0.88, alpha: 1).setFill()
                UIBezierPath(roundedRect: CGRect(x: cardRect.minX + 50, y: cardRect.minY + 130, width: 180, height: 230), cornerRadius: 12).fill()
                // Info lines
                UIColor(white: 0.75, alpha: 1).setFill()
                for (i, width) in [420.0, 340.0, 380.0].enumerated() {
                    UIBezierPath(roundedRect: CGRect(x: cardRect.minX + 280, y: cardRect.minY + 160 + CGFloat(i) * 70, width: width, height: 26), cornerRadius: 13).fill()
                }
            } else {
                // Magstripe
                UIColor(white: 0.15, alpha: 1).setFill()
                ctx.fill(CGRect(x: cardRect.minX, y: cardRect.minY + 90, width: cardRect.width, height: 70))
                // Barcode
                UIColor(white: 0.2, alpha: 1).setFill()
                var x = cardRect.minX + 60
                while x < cardRect.maxX - 60 {
                    let w: CGFloat = [8, 14, 5, 18][Int(x) % 4]
                    ctx.fill(CGRect(x: x, y: cardRect.minY + 220, width: w, height: 200))
                    x += w + 9
                }
            }
        }
    }
}
