import SwiftUI
import PDFKit

/// Full-screen PDF preview with the share sheet (email, WhatsApp, Files…).
struct PDFPreviewView: View {
    let data: Data
    @State private var showShare = false
    @Environment(\.dismiss) private var dismiss

    private var fileURL: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("id-copy-\(Int(Date().timeIntervalSince1970)).pdf")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let document = PDFDocument(data: data) {
                    PDFKitView(document: document)
                        .overlay(alignment: .bottom) {
                            Text("PDF · \(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(.thinMaterial, in: Capsule())
                                .padding(.bottom, 8)
                        }
                } else {
                    Text("Couldn't build the PDF.")
                        .foregroundStyle(.secondary)
                }

                Button {
                    share()
                } label: {
                    Label("Share PDF", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .padding()
            }
            .navigationTitle("Preview")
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

struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.document = document
        view.autoScales = true
        view.displayMode = .singlePage
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
