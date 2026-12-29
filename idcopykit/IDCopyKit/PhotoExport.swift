import Foundation
import UIKit

/// Digital photo specs: exact pixel dimensions, JPEG format, byte cap —
/// the portal-rejection traps documented in the complaint mining
/// (US State Dept 600×600 ≤240 KB; users charged and refused refunds
/// when portals rejected oversized files).
struct PhotoSpec: Equatable {
    let id: String
    let name: String
    let pixels: CGSize
    let maxBytes: Int

    static let us = PhotoSpec(
        id: "us",
        name: "US passport / visa · 600×600 px · ≤240 KB",
        pixels: CGSize(width: 600, height: 600),
        maxBytes: 240 * 1024
    )
    static let india = PhotoSpec(
        id: "in",
        name: "India / OCI · 350×350 px · ≤300 KB",
        pixels: CGSize(width: 350, height: 350),
        maxBytes: 300 * 1024
    )
    static let schengen = PhotoSpec(
        id: "eu",
        name: "Schengen / UK · 413×531 px (35×45 mm) · ≤1 MB",
        pixels: CGSize(width: 413, height: 531),
        maxBytes: 1024 * 1024
    )
    static let canada = PhotoSpec(
        id: "ca",
        name: "Canada · 420×540 px · ≤1 MB",
        pixels: CGSize(width: 420, height: 540),
        maxBytes: 1024 * 1024
    )

    static let all: [PhotoSpec] = [us, india, schengen, canada]
    static func spec(id: String) -> PhotoSpec {
        all.first { $0.id == id } ?? us
    }
}

/// Produces spec-exact digital photos: center-crop to the target aspect,
/// scale to exact pixels, JPEG-compress under the byte cap.
/// Output is sRGB and metadata-stripped (UIImage re-encode drops EXIF).
enum PhotoExporter {
    static func export(_ image: UIImage, spec: PhotoSpec) -> Data {
        let aspect = spec.pixels.width / spec.pixels.height
        let cropped = croppedToAspect(image, aspect: aspect)
        let exact = resized(cropped, to: spec.pixels)
        return compressExact(exact, maxBytes: spec.maxBytes)
    }

    private static func croppedToAspect(_ image: UIImage, aspect: CGFloat) -> UIImage {
        let size = image.size
        let current = size.width / size.height
        let cropRect: CGRect
        if current > aspect {
            let w = size.height * aspect
            cropRect = CGRect(x: (size.width - w) / 2, y: 0, width: w, height: size.height)
        } else {
            let h = size.width / aspect
            cropRect = CGRect(x: 0, y: (size.height - h) / 2, width: size.width, height: h)
        }
        let renderer = UIGraphicsImageRenderer(size: cropRect.size)
        return renderer.image { _ in
            image.draw(at: CGPoint(x: -cropRect.origin.x, y: -cropRect.origin.y))
        }
    }

    private static func resized(_ image: UIImage, to pixels: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1 // one pixel per pixel — exact dimensions
        let renderer = UIGraphicsImageRenderer(size: pixels, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: pixels))
        }
    }

    /// Quality search only — resolution must stay exactly on spec, so unlike
    /// the PDF path we never downscale to reach the byte cap.
    private static func compressExact(_ image: UIImage, maxBytes: Int) -> Data {
        var lo: CGFloat = 0.05
        var hi: CGFloat = 0.95
        var best = image.jpegData(compressionQuality: 0.85) ?? Data()
        while hi - lo > 0.02 {
            let mid = (lo + hi) / 2
            if let d = image.jpegData(compressionQuality: mid), d.count <= maxBytes {
                lo = mid
                best = d
            } else {
                hi = mid
            }
        }
        return best
    }
}
