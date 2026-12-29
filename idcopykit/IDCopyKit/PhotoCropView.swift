import SwiftUI
import UIKit

/// Interactive crop for digital photos: pinch to zoom, drag to position,
/// with a fixed spec-aspect window and a head-size guide (the face should
/// fill 50–69% of the final photo height, per the US State Dept spec).
struct PhotoCropView: View {
    let image: UIImage
    let aspect: CGFloat // target width / height (e.g., 1.0 for 600×600)
    var onDone: (UIImage) -> Void

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { geo in
            let win = cropWindow(in: geo.size)
            ZStack {
                Color.black.ignoresSafeArea()

                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: win.width, height: win.height)
                    .scaleEffect(scale)
                    .offset(offset)
                    .frame(width: win.width, height: win.height)
                    .clipped()
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)

                // Guide: head oval the user should align with
                headGuide(win: win)

                // Window border
                Rectangle()
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: win.width, height: win.height)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(win: win).simultaneously(with: zoomGesture(win: win)))
            .onAppear(perform: clampOffset(win: win))
        }
        .ignoresSafeArea()
        .navigationTitle("Crop photo")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    onDone(cropped())
                    dismiss()
                }
                .fontWeight(.semibold)
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    // MARK: Guide overlay

    @ViewBuilder
    private func headGuide(win: CGSize) -> some View {
        GeometryReader { geo in
            let w = win.width
            let h = win.height
            // Head should span ~50–69% of height; draw an oval at the middle
            // of that band (crown ~10% from top, chin ~59%).
            let headHeight = h * 0.49
            let headWidth = headHeight * 0.72
            ZStack {
                Ellipse()
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: headWidth, height: headHeight)
                    .position(x: w / 2, y: h * (0.10 + headHeight / 2))

                Text("Align the head with the guide")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.9))
                    .position(x: w / 2, y: h - 18)
            }
            .frame(width: w, height: h)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    // MARK: Gestures

    private func dragGesture(win: CGSize) -> some Gesture {
        DragGesture()
            .onChanged { value in
                let base = lastOffset
                var next = CGSize(width: base.width + value.translation.width,
                                  height: base.height + value.translation.height)
                next = clamp(offset: next, win: win)
                offset = next
            }
            .onEnded { _ in lastOffset = offset }
    }

    private func zoomGesture(win: CGSize) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let next = min(max(lastScale * value, 1.0), 6.0)
                scale = next
                offset = clamp(offset: offset, win: win)
            }
            .onEnded { _ in
                lastScale = scale
                lastOffset = offset
            }
    }

    // MARK: Geometry

    private func cropWindow(in container: CGSize) -> CGSize {
        // The window fits inside the container with padding, at the spec aspect.
        let pad: CGFloat = 48
        let availW = container.width - pad
        let availH = container.height - pad
        var w = availW
        var h = w / aspect
        if h > availH {
            h = availH
            w = h * aspect
        }
        return CGSize(width: w, height: h)
    }

    /// Base displayed size of the image when aspect-filled into the window.
    private func filledSize(win: CGSize) -> CGSize {
        let imgSize = image.size
        let fill = max(win.width / imgSize.width, win.height / imgSize.height)
        return CGSize(width: imgSize.width * fill, height: imgSize.height * fill)
    }

    private func maxOffset(win: CGSize) -> CGSize {
        let d = filledSize(win: win)
        let w = d.width * scale - win.width
        let h = d.height * scale - win.height
        return CGSize(width: max(w, 0) / 2, height: max(h, 0) / 2)
    }

    private func clamp(offset o: CGSize, win: CGSize) -> CGSize {
        let m = maxOffset(win: win)
        return CGSize(width: min(m.width, max(-m.width, o.width)),
                      height: min(m.height, max(-m.height, o.height)))
    }

    private func clampOffset(win: CGSize) -> () -> Void {
        return { offset = clamp(offset: offset, win: win) }
    }

    /// The visible window region mapped back into source-image points.
    private func cropped() -> UIImage {
        let win = cropWindow(in: CGSize(width: 1000, height: 1000)) // ratios only
        let d0 = filledSize(win: win)
        // Visible rect in base-displayed points (center-relative):
        let visW = win.width / scale
        let visH = win.height / scale
        let originX = (d0.width - visW) / 2 - offset.width / scale
        let originY = (d0.height - visH) / 2 - offset.height / scale
        // Base-displayed points → image points (fill factor):
        let imgSize = image.size
        let fill = max(win.width / imgSize.width, win.height / imgSize.height)
        let rect = CGRect(x: originX / fill, y: originY / fill, width: visW / fill, height: visH / fill)
            .intersection(CGRect(origin: .zero, size: imgSize))
        guard !rect.isEmpty else { return image }
        let renderer = UIGraphicsImageRenderer(size: rect.size)
        return renderer.image { _ in
            image.draw(at: CGPoint(x: -rect.origin.x, y: -rect.origin.y))
        }
    }
}
