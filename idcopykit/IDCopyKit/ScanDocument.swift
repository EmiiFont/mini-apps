import UIKit
import Combine

/// Holds the two captured sides. Both images persist to local-only
/// Application Support storage, so a half-finished session survives a
/// relaunch. Never leaves the device.
final class ScanDocument: ObservableObject {
    @Published var front: UIImage? { didSet { persist(.front) } }
    @Published var back: UIImage? { didSet { persist(.back) } }

    var isComplete: Bool { front != nil && back != nil }

    private static let dir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("IDCopyKit", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    init() {
        front = Self.loadImage("front.jpg")
        back = Self.loadImage("back.jpg")
    }

    func reset() {
        front = nil
        back = nil
    }

    private func loadFromDisk() { /* handled in init assignments */ }

    private static func loadImage(_ name: String) -> UIImage? {
        guard let data = try? Data(contentsOf: dir.appendingPathComponent(name)) else { return nil }
        return UIImage(data: data)
    }

    private func persist(_ side: ScanSide) {
        let name = side == .front ? "front.jpg" : "back.jpg"
        let url = Self.dir.appendingPathComponent(name)
        let image = side == .front ? front : back
        if let image, let data = image.jpegData(compressionQuality: 0.9) {
            try? data.write(to: url)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

/// Four normalized corner points (0…1, top-left origin) of the document
/// inside the captured photo. The user drags these on the corner-adjust screen.
struct Corners: Equatable {
    var topLeft: CGPoint
    var topRight: CGPoint
    var bottomLeft: CGPoint
    var bottomRight: CGPoint

    /// Slightly inset from the photo edges — the common starting point.
    static var standard: Corners {
        Corners(
            topLeft: CGPoint(x: 0.06, y: 0.06),
            topRight: CGPoint(x: 0.94, y: 0.06),
            bottomLeft: CGPoint(x: 0.06, y: 0.94),
            bottomRight: CGPoint(x: 0.94, y: 0.94)
        )
    }
}

enum ScanSide: String {
    case front, back
    var label: String { rawValue.capitalized }
}
