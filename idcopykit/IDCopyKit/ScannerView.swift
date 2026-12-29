import SwiftUI
import VisionKit

/// Wraps the free system document scanner (VisionKit): edge detection,
/// perspective correction and cleanup happen on-device at no cost.
struct ScannerView: UIViewControllerRepresentable {
    /// Receives every page scanned in the session — one session can capture
    /// front and back together.
    var onDone: ([UIImage]) -> Void
    var onError: () -> Void = {}

    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: ScannerView
        init(_ parent: ScannerView) { self.parent = parent }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            var pages: [UIImage] = []
            for index in 0..<max(scan.pageCount, 0) {
                pages.append(scan.imageOfPage(at: index))
            }
            parent.onDone(pages)
            parent.dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            parent.onError()
            parent.dismiss()
        }
    }
}
