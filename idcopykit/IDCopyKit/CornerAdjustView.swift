import SwiftUI

/// Draggable four-corner crop with perspective correction.
/// The document scanner already auto-corrects; this fixes gallery imports
/// and lets perfectionists nudge the edges.
struct CornerAdjustView: View {
    let image: UIImage
    let onDone: (UIImage) -> Void

    @State private var corners: Corners
    @Environment(\.dismiss) private var dismiss

    init(image: UIImage, corners: Corners = .standard, onDone: @escaping (UIImage) -> Void) {
        self.image = image
        self.onDone = onDone
        _corners = State(initialValue: corners)
    }

    private enum Handle: CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    var body: some View {
        GeometryReader { geo in
            let layout = layout(in: geo.size)
            ZStack {
                Color.black.ignoresSafeArea()

                Image(uiImage: image)
                    .resizable()
                    .frame(width: layout.display.width, height: layout.display.height)
                    .position(
                        x: layout.origin.x + layout.display.width / 2,
                        y: layout.origin.y + layout.display.height / 2
                    )

                // Crop outline
                Path { path in
                    let p = [
                        point(for: .topLeft, layout),
                        point(for: .topRight, layout),
                        point(for: .bottomRight, layout),
                        point(for: .bottomLeft, layout)
                    ]
                    path.move(to: p[0])
                    path.addLines(p)
                    path.closeSubpath()
                }
                .stroke(Color.white, lineWidth: 2)

                ForEach(Handle.allCases, id: \.self) { handle in
                    Circle()
                        .fill(Color.white)
                        .frame(width: 30, height: 30)
                        .shadow(radius: 3)
                        .position(point(for: handle, layout))
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { value in
                                    move(handle, to: value.location, layout: layout)
                                }
                        )
                }
            }
        }
        .navigationTitle("Adjust corners")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    onDone(ImageOps.correctPerspective(image, corners: corners))
                    dismiss()
                }
                .fontWeight(.semibold)
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    // MARK: Layout math

    private struct Layout {
        var display: CGSize
        var origin: CGPoint
    }

    private func layout(in container: CGSize) -> Layout {
        let imageSize = image.size
        let scale = min(container.width / imageSize.width, container.height / imageSize.height)
        let display = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let origin = CGPoint(
            x: (container.width - display.width) / 2,
            y: (container.height - display.height) / 2
        )
        return Layout(display: display, origin: origin)
    }

    private func point(for handle: Handle, _ layout: Layout) -> CGPoint {
        let c: CGPoint
        switch handle {
        case .topLeft: c = corners.topLeft
        case .topRight: c = corners.topRight
        case .bottomLeft: c = corners.bottomLeft
        case .bottomRight: c = corners.bottomRight
        }
        return CGPoint(
            x: layout.origin.x + c.x * layout.display.width,
            y: layout.origin.y + c.y * layout.display.height
        )
    }

    private func move(_ handle: Handle, to location: CGPoint, layout: Layout) {
        func clamp(_ v: CGFloat) -> CGFloat { min(0.98, max(0.02, v)) }
        let nx = clamp((location.x - layout.origin.x) / layout.display.width)
        let ny = clamp((location.y - layout.origin.y) / layout.display.height)
        let p = CGPoint(x: nx, y: ny)
        switch handle {
        case .topLeft: corners.topLeft = p
        case .topRight: corners.topRight = p
        case .bottomLeft: corners.bottomLeft = p
        case .bottomRight: corners.bottomRight = p
        }
    }
}
