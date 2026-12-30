import SwiftUI

struct ItemDetailView: View {
    let itemID: UUID
    @Environment(VaultStore.self) private var vault
    @Environment(StoreManager.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var showEdit = false
    @State private var showPaywall = false
    @State private var showDeleteConfirm = false
    @State private var isExporting = false
    @State private var pdfURL: URL?
    @State private var showShare = false
    @State private var fullScreenPhoto: UIImage?

    private var item: VaultItem? {
        vault.items.first { $0.id == itemID }
    }

    private var dateFmt: DateFormatter {
        let df = DateFormatter()
        df.dateStyle = .medium
        return df
    }

    var body: some View {
        Group {
            if let item {
                detail(item)
                    .navigationTitle(item.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Edit") { showEdit = true }
                        }
                    }
                    .sheet(isPresented: $showEdit) {
                        AddEditItemView(item: item)
                    }
                    .sheet(isPresented: $showPaywall) {
                        PaywallView()
                    }
                    .sheet(isPresented: $showShare) {
                        if let pdfURL {
                            ShareSheet(activityItems: [pdfURL])
                        }
                    }
                    .sheet(item: photoSheetItem) { wrapper in
                        FullScreenPhotoSheet(image: wrapper.image)
                    }
                    .confirmationDialog("Delete this receipt?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                        Button("Delete receipt and photos", role: .destructive) {
                            vault.delete(item)
                            dismiss()
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This removes the record, local reminder, and photos from your phone.")
                    }
            } else {
                ContentUnavailableView("Receipt removed", systemImage: "trash")
            }
        }
        .sensoryFeedback(.success, trigger: showShare)
    }

    // Full-screen photo presentation wrapper
    private var photoSheetItem: Binding<PhotoSheet?> {
        Binding(
            get: { fullScreenPhoto.map { PhotoSheet(image: $0) } },
            set: { newValue in fullScreenPhoto = newValue?.image }
        )
    }

    @ViewBuilder
    private func detail(_ item: VaultItem) -> some View {
        let d = item.daysRemaining()
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(d < 0 ? "Expired" : (d == 0 ? "Last day today" : "\(d)"))
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .monospacedDigit()
                        if d > 0 {
                            Text(d == 1 ? "day left" : "days left")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Label(item.category.label, systemImage: item.category.icon)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.accentColor)
                    }
                    ProgressView(value: item.elapsedFraction)
                        .tint(d <= 7 ? .orange : Color.accentColor)
                    Text("Deadline: \(dateFmt.string(from: item.expiryDate))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }

            Section("Details") {
                if !item.merchant.isEmpty {
                    LabeledContent("Store", value: item.merchant)
                }
                LabeledContent("Purchase date", value: dateFmt.string(from: item.purchaseDate))
                LabeledContent("Window length", value: "\(item.windowDays) days")
                if item.remindBeforeDays > 0 {
                    LabeledContent("Reminder", value: "\(item.remindBeforeDays) day\(item.remindBeforeDays == 1 ? "" : "s") before")
                } else {
                    LabeledContent("Reminder", value: "Off")
                }
            }

            if !item.photoFilenames.isEmpty {
                Section("Receipt photos") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            ForEach(item.photoFilenames, id: \.self) { file in
                                DetailPhotoTile(filename: file) { loaded in
                                    fullScreenPhoto = loaded
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))

                    Button {
                        shareImages(item.photoFilenames)
                    } label: {
                        Label("Share original photos", systemImage: "square.and.arrow.up")
                    }
                }
            }

            if !item.notes.isEmpty {
                Section("Notes") {
                    Text(item.notes)
                        .font(.body)
                }
            }

            Section {
                Button {
                    if store.unlocked {
                        exportPDF(item)
                    } else {
                        showPaywall = true
                    }
                } label: {
                    HStack {
                        if isExporting { ProgressView().padding(.trailing, 4) }
                        Label(isExporting ? "Preparing PDF…" : "Export claim PDF",
                              systemImage: "doc.richtext")
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 32)
                    }
                    .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isExporting)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if !store.unlocked {
                    Text("Formatted PDF exports (receipt summary + photos in one file) are included with the one-time Pro unlock.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Button("Delete receipt", role: .destructive) {
                    showDeleteConfirm = true
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func exportPDF(_ item: VaultItem) {
        isExporting = true
        Task {
            let data = await ClaimPDFExporter.export(item: item)
            isExporting = false
            guard let data else { return }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("Claim-\(item.name.prefix(24)).pdf")
            do {
                try data.write(to: url)
                pdfURL = url
                showShare = true
            } catch { }
        }
    }

    private func shareImages(_ filenames: [String]) {
        let urls = filenames.compactMap { name -> URL? in
            guard let data = try? Data(contentsOf: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("ReceiptVault/Photos/\(name)")) else { return nil }
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            try? data.write(to: dest)
            return dest
        }
        guard !urls.isEmpty else { return }
        let vc = UIActivityViewController(activityItems: urls, applicationActivities: nil)
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let root = scene.windows.first?.rootViewController {
            var top = root
            while let presented = top.presentedViewController { top = presented }
            top.present(vc, animated: true)
        }
    }
}

private struct PhotoSheet: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct DetailPhotoTile: View {
    let filename: String
    let onTap: (UIImage) -> Void
    @State private var image: UIImage?

    var body: some View {
        Button {
            guard let image else { return }
            onTap(image)
        } label: {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ProgressView()
                }
            }
            .frame(width: 120, height: 150)
            .clipShape(.rect(cornerRadius: 12))
            .overlay {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.caption)
                    .foregroundStyle(.white)
                    .padding(6)
                    .background(.black.opacity(0.5), in: Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(8)
            }
        }
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel("Open receipt photo")
        .task(id: filename) {
            image = await PhotoStore.loadThumbnail(named: filename, maxDimension: 600)
        }
    }
}

struct FullScreenPhotoSheet: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in scale = min(max(value, 0.8), 5) }
                            .onEnded { _ in if scale < 1 { scale = 1 } }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation { scale = scale > 1.2 ? 1 : 2 }
                    }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
