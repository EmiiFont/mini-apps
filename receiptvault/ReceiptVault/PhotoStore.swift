import UIKit

/// Stores receipt photos as JPEG files on-device — never uploads them.
/// Downsamples to 1800px on save so a 48 MP photo doesn't bloat memory.
nonisolated enum PhotoStore {
    static let maxDimension: CGFloat = 1800

    private static var photosDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ReceiptVault/Photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    /// Downsamples at scale 1 (1pt = 1px) — avoids the 3× bitmap memory trap.
    static func downsampled(_ image: UIImage, maxDimension: CGFloat = maxDimension) -> UIImage {
        let maxDim = max(image.size.width, image.size.height)
        guard maxDim > maxDimension, maxDim > 0 else { return image }
        let factor = maxDimension / maxDim
        let size = CGSize(width: (image.size.width * factor).rounded(),
                          height: (image.size.height * factor).rounded())
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        return UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Saves images in a background task and returns their stored filenames.
    static func saveImages(_ images: [UIImage]) async -> [String] {
        await Task.detached(priority: .userInitiated) {
            var names: [String] = []
            for img in images {
                let clean = downsampled(img)
                let name = "\(UUID().uuidString).jpg"
                if let data = clean.jpegData(compressionQuality: 0.82) {
                    try? data.write(to: photosDir.appendingPathComponent(name), options: .atomic)
                    names.append(name)
                }
            }
            return names
        }.value
    }

    static func loadImage(named filename: String) -> UIImage? {
        guard let data = try? Data(contentsOf: photosDir.appendingPathComponent(filename)) else { return nil }
        return UIImage(data: data)
    }

    /// Loads a memory-light thumbnail (capped at 600px) for lists and previews.
    static func loadThumbnail(named filename: String, maxDimension: CGFloat = 600) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: photosDir.appendingPathComponent(filename)),
                  let image = UIImage(data: data) else { return nil }
            return downsampled(image, maxDimension: maxDimension)
        }.value
    }

    static func delete(names: [String]) {
        for name in names {
            try? FileManager.default.removeItem(at: photosDir.appendingPathComponent(name))
        }
    }
}
