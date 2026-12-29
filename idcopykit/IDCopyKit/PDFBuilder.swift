import UIKit

/// Builds the one-page PDF: both sides of the ID at exact real-world
/// dimensions on an A4/Letter sheet, optional diagonal watermark,
/// compressed to the user's target file size.
enum PDFBuilder {
    struct Settings {
        var sheet: SheetSize = .letter
        var cardSize: IDCardSize = .idCard
        var colorMode: ColorMode = .color
        var maxBytes: Int?
        var watermarkText: String?
        /// Raster scale — 2× is crisp for print and portals; unlock raises it.
        var rasterScale: CGFloat = 2.0
    }

    static func build(front: UIImage, back: UIImage, settings: Settings) -> Data {
        let pageImage = composePage(front: front, back: back, settings: settings)
        let compressed = compressForPDF(pageImage, target: settings.maxBytes)
        return pdfData(from: compressed, pageSize: settings.sheet.points)
    }

    // MARK: Page composition

    private static func composePage(front: UIImage, back: UIImage, settings: Settings) -> UIImage {
        let sheet = settings.sheet.points
        let format = UIGraphicsImageRendererFormat()
        format.scale = settings.rasterScale

        let renderer = UIGraphicsImageRenderer(size: sheet, format: format)
        return renderer.image { ctx in
            // White background.
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: sheet))

            // Shrink the card only if two copies + spacing would not fit.
            let margin: CGFloat = 36
            let gap: CGFloat = 54
            let available = sheet.height - margin * 2 - gap
            let fit = min(1, available / (settings.cardSize.points.height * 2))
            let card = CGSize(
                width: settings.cardSize.points.width * fit,
                height: settings.cardSize.points.height * fit
            )
            let x = (sheet.width - card.width) / 2
            let frontRect = CGRect(x: x, y: margin, width: card.width, height: card.height)
            let backRect = CGRect(x: x, y: margin + card.height + gap, width: card.width, height: card.height)

            let frontToned = ImageOps.applyColorMode(front, mode: settings.colorMode)
            let backToned = ImageOps.applyColorMode(back, mode: settings.colorMode)
            frontToned.draw(in: frontRect)
            backToned.draw(in: backRect)

            if let watermark = settings.watermarkText, !watermark.isEmpty {
                drawDiagonalWatermark(watermark, page: sheet, context: ctx)
            }
        }
    }

    private static func drawDiagonalWatermark(_ text: String, page: CGSize, context: UIGraphicsImageRendererContext) {
        let cg = context.cgContext
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: page.width * 0.075, weight: .bold),
            .foregroundColor: UIColor.black.withAlphaComponent(0.13)
        ]
        let size = (text as NSString).size(withAttributes: attrs)

        cg.saveGState()
        cg.translateBy(x: page.width / 2, y: page.height / 2)
        cg.rotate(by: -.pi / 4)
        (text as NSString).draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2), withAttributes: attrs)
        cg.restoreGState()
    }

    // MARK: File-size targeting

    private static func compressForPDF(_ page: UIImage, target: Int?) -> UIImage {
        guard let target else { return page }
        var scale: CGFloat = 1.0
        var best = page
        while true {
            let source = ImageOps.scaled(page, scale: scale)
            var lo: CGFloat = 0.08
            var hi: CGFloat = 0.95
            var fits: UIImage?
            while hi - lo > 0.02 {
                let mid = (lo + hi) / 2
                if let d = source.jpegData(compressionQuality: mid), d.count <= target {
                    lo = mid
                    if let img = UIImage(data: d) { fits = img }
                } else {
                    hi = mid
                }
            }
            if let fits { return fits }
            if scale <= 0.4 { return best }
            scale *= 0.8
            best = source
        }
    }

    // MARK: PDF wrapping

    /// Wraps the page image into a single-page PDF whose page is exactly
    /// `pageSize` points — so the printed/exported ID keeps real-world size.
    private static func pdfData(from pageImage: UIImage, pageSize: CGSize) -> Data {
        let bounds = CGRect(origin: .zero, size: pageSize)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            pageImage.draw(in: bounds)
        }
    }
}
