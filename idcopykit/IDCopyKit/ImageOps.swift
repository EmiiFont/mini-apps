import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Vision

enum ImageOps {
    private static let ciContext = CIContext()

    // MARK: Orientation

    private static func orientedCIImage(from image: UIImage) -> CIImage? {
        guard var ci = CIImage(image: image) else { return nil }
        let exif: Int32
        switch image.imageOrientation {
        case .up: exif = 1
        case .down: exif = 3
        case .left: exif = 8
        case .right: exif = 6
        case .upMirrored: exif = 2
        case .downMirrored: exif = 4
        case .leftMirrored: exif = 5
        case .rightMirrored: exif = 7
        @unknown default: exif = 1
        }
        ci = ci.oriented(forExifOrientation: exif)
        return ci
    }

    private static func uiImage(from ci: CIImage) -> UIImage {
        if let cg = ciContext.createCGImage(ci, from: ci.extent) {
            return UIImage(cgImage: cg)
        }
        return UIImage()
    }

    // MARK: Document detection

    /// Finds the document's corners in a photo (for gallery imports, where the
    /// VisionKit scanner's automatic correction didn't run).
    /// Returns normalized corners (0…1, top-left origin), or nil if no
    /// confident rectangle is found.
    static func detectQuad(in image: UIImage) -> Corners? {
        guard let ci = orientedCIImage(from: image) else { return nil }
        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 1
        request.minimumConfidence = 0.6
        request.minimumSize = 0.15
        request.minimumAspectRatio = 0.3
        request.quadratureTolerance = 25
        let handler = VNImageRequestHandler(ciImage: ci, options: [:])
        try? handler.perform([request])
        guard let rect = request.results?.first else { return nil }

        // Vision returns normalized coordinates with a bottom-left origin;
        // our Corners use a top-left origin.
        func flip(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: 1 - p.y) }
        return Corners(
            topLeft: flip(rect.topLeft),
            topRight: flip(rect.topRight),
            bottomLeft: flip(rect.bottomLeft),
            bottomRight: flip(rect.bottomRight)
        )
    }

    // MARK: Perspective correction

    /// Crops the photo to the four dragged corners and removes the perspective tilt.
    static func correctPerspective(_ image: UIImage, corners: Corners) -> UIImage {
        guard let ci = orientedCIImage(from: image) else { return image }
        let w = ci.extent.width
        let h = ci.extent.height
        // Convert from normalized (top-left origin) to CI coordinates (bottom-left origin).
        let filter = CIFilter.perspectiveCorrection()
        filter.inputImage = ci
        filter.topLeft = CGPoint(x: corners.topLeft.x * w, y: (1 - corners.topLeft.y) * h)
        filter.topRight = CGPoint(x: corners.topRight.x * w, y: (1 - corners.topRight.y) * h)
        filter.bottomLeft = CGPoint(x: corners.bottomLeft.x * w, y: (1 - corners.bottomLeft.y) * h)
        filter.bottomRight = CGPoint(x: corners.bottomRight.x * w, y: (1 - corners.bottomRight.y) * h)
        guard let out = filter.outputImage else { return image }
        return uiImage(from: out)
    }

    // MARK: Color modes

    static func applyColorMode(_ image: UIImage, mode: ColorMode) -> UIImage {
        guard mode != .color, let ci = orientedCIImage(from: image) else { return image }

        let controls = CIFilter.colorControls()
        controls.inputImage = ci
        controls.saturation = 0
        controls.contrast = mode == .blackWhite ? 1.35 : 1.08
        var output = controls.outputImage ?? ci

        if mode == .blackWhite {
            let tone = CIFilter.toneCurve()
            tone.inputImage = output
            tone.point0 = CGPoint(x: 0.0, y: 0.0)
            tone.point1 = CGPoint(x: 0.28, y: 0.06)
            tone.point2 = CGPoint(x: 0.72, y: 0.95)
            tone.point3 = CGPoint(x: 1.0, y: 1.0)
            output = tone.outputImage ?? output
        }

        return uiImage(from: output.cropped(to: ci.extent))
    }

    // MARK: Compression

    /// Compresses to the largest JPEG that still fits the target byte budget.
    /// Walks quality down first, then resolution — print dimensions in the PDF
    /// are unaffected because the PDF draws the image into fixed points.
    static func compressedJPEG(_ image: UIImage, targetBytes: Int?) -> Data {
        guard let target = targetBytes else {
            return image.jpegData(compressionQuality: 0.9) ?? Data()
        }
        var scale: CGFloat = 1.0
        var best = image.jpegData(compressionQuality: 0.9) ?? Data()
        while true {
            let source = scaled(image, scale: scale)
            // Binary search on JPEG quality.
            var lo: CGFloat = 0.05
            var hi: CGFloat = 0.95
            if let d = source.jpegData(compressionQuality: hi), d.count <= target {
                return d
            }
            while hi - lo > 0.02 {
                let mid = (lo + hi) / 2
                if let d = source.jpegData(compressionQuality: mid), d.count <= target {
                    lo = mid
                    best = d
                } else {
                    hi = mid
                }
            }
            if best.count <= target || scale <= 0.35 { return best }
            scale *= 0.8
        }
    }

    static func scaled(_ image: UIImage, scale: CGFloat) -> UIImage {
        guard scale < 1 else { return image }
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
