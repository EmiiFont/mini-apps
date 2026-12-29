import UIKit
import CoreImage
import Vision

/// On-device composition checks for digital ID photos. The US State Dept
/// spec requires the head (crown→chin) to be 50–69% of frame height, the
/// face centered, and a plain bright background — the composition errors
/// behind the documented rejections in passport-photo apps.
struct FaceCheckResult {
    var faceFound = false
    var headFraction: CGFloat = 0
    var headOK = false
    var faceMidX: CGFloat = 0.5
    var centeredOK = false
    var eyesY: CGFloat = 0.5
    var eyesOK = false
    var backgroundMean: CGFloat = 0
    var backgroundSpread: CGFloat = 0
    var backgroundOK = false
}

enum FaceCheck {
    /// State Dept: head (crown→chin) is 50–69% of frame height. Vision's face
    /// box spans roughly brows→chin, so scale up ~1.2× to approximate crown→chin.
    private static let headBand: ClosedRange<CGFloat> = 0.45...0.85
    private static let centerBand: ClosedRange<CGFloat> = 0.30...0.70
    private static let eyesBand: ClosedRange<CGFloat> = 0.25...0.60

    static func analyze(_ image: UIImage, aspect: CGFloat = 1.0) -> FaceCheckResult {
        // Measure the frame the portal will see: apply the same center-crop
        // to the spec aspect that PhotoExporter applies on export. Measuring
        // the raw photo would report head sizes that the crop changes.
        let cropped = PhotoExporter.croppedToAspect(image, aspect: aspect)
        guard let ci = CIImage(image: cropped) else { return FaceCheckResult() }
        let bounds = ci.extent
        let rectangles = VNDetectFaceRectanglesRequest()
        let landmarks = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(ciImage: ci, options: [:])
        try? handler.perform([rectangles, landmarks])
        guard let face = rectangles.results?.first else { return FaceCheckResult() }

        var result = FaceCheckResult()
        result.faceFound = true

        // Head height (approximate crown→chin, normalized to frame height).
        let headFraction = face.boundingBox.height * 1.2
        result.headFraction = headFraction
        result.headOK = headBand.contains(headFraction)

        // Horizontal centering.
        let midX = face.boundingBox.midX
        result.faceMidX = midX
        result.centeredOK = centerBand.contains(midX)

        // Eye line: prefer real landmark positions, fall back to a
        // proportional estimate inside the face box.
        var eyesY = 1 - (face.boundingBox.minY + face.boundingBox.height * 0.4)
        if let marks = face.landmarks,
           let left = marks.leftEye?.pointsInImage(imageSize: ci.extent.size),
           let right = marks.rightEye?.pointsInImage(imageSize: ci.extent.size),
           !left.isEmpty, !right.isEmpty {
            let ly = left.map(\.y).reduce(0, +) / CGFloat(left.count)
            let ry = right.map(\.y).reduce(0, +) / CGFloat(right.count)
            eyesY = 1 - (ly + ry) / 2
        }
        result.eyesY = eyesY
        result.eyesOK = eyesBand.contains(eyesY)

        // Background: sample the border ring — bright and uniform passes.
        let stats = backgroundStats(ci)
        result.backgroundMean = stats.mean
        result.backgroundSpread = stats.spread
        result.backgroundOK = stats.mean >= 0.18 && stats.spread <= 0.20

        return result
    }

    /// Mean brightness and spread of the image's border ring (the background
    /// around the subject). Rendered to a 64×64 bitmap, sRGB.
    private static func backgroundStats(_ ci: CIImage) -> (mean: CGFloat, spread: CGFloat) {
        let side = 64
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let scaled = ci.transformed(by: CGAffineTransform(
            scaleX: CGFloat(side) / ci.extent.width,
            y: CGFloat(side) / ci.extent.height
        ))
        let ctx = CIContext()
        ctx.render(
            scaled, toBitmap: &pixels, rowBytes: side * 4,
            bounds: CGRect(x: 0, y: 0, width: side, height: side),
            format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!
        )

        var values: [CGFloat] = []
        for y in 0..<side {
            for x in 0..<side {
                let isEdge = x < 3 || x >= side - 3 || y < 3 || y >= side - 3
                guard isEdge else { continue }
                let i = (y * side + x) * 4
                let lum = 0.299 * CGFloat(pixels[i])
                    + 0.587 * CGFloat(pixels[i + 1])
                    + 0.114 * CGFloat(pixels[i + 2])
                values.append(lum / 255)
            }
        }
        guard !values.isEmpty else { return (0, 0) }
        let mean = values.reduce(0, +) / CGFloat(values.count)
        let spread = (values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / CGFloat(values.count)).squareRoot()
        return (mean, spread)
    }
}
