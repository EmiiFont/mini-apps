import SwiftUI

/// Preview for a spec-exact digital photo (photo mode).
struct PhotoPreviewView: View {
    let data: Data
    let spec: PhotoSpec
    @State private var showShare = false
    @Environment(\.dismiss) private var dismiss

    private var fileURL: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("visa-photo-\(Int(Date().timeIntervalSince1970)).jpg")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let image = UIImage(data: data) {
                    GeometryReader { geo in
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .overlay(alignment: .bottom) {
                                Text("\(Int(spec.pixels.width)) × \(Int(spec.pixels.height)) px · \(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)) · JPEG")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(.thinMaterial, in: Capsule())
                                    .padding(.bottom, 8)
                            }
                            .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                } else {
                    Text("Couldn't load the photo.")
                        .foregroundStyle(.secondary)
                }

                Button {
                    share()
                } label: {
                    Label("Share photo", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .padding()
            }
            .navigationTitle("Photo preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showShare) {
                ActivityView(activityItems: [fileURL])
            }
            .onAppear { writeToFile() }
        }
    }

    private func writeToFile() {
        try? data.write(to: fileURL)
    }

    private func share() {
        writeToFile()
        showShare = true
    }
}
