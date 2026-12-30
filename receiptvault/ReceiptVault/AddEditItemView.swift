import SwiftUI
import PhotosUI

struct AddEditItemView: View {
    let item: VaultItem?
    @Environment(VaultStore.self) private var vault
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var merchant: String
    @State private var category: VaultCategory
    @State private var purchaseDate: Date
    @State private var windowDays: Int
    @State private var notes: String
    @State private var remindBeforeDays: Int
    @State private var photoFilenames: [String]
    @State private var addedDuringEdit: [String] = []

    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var showScanner = false
    @State private var isSavingPhotos = false
    @State private var showNotifyDeniedAlert = false

    init(item: VaultItem?) {
        self.item = item
        let defaultCategory: VaultCategory = item?.category ?? .returns
        _name = State(initialValue: item?.name ?? "")
        _merchant = State(initialValue: item?.merchant ?? "")
        _category = State(initialValue: defaultCategory)
        _purchaseDate = State(initialValue: item?.purchaseDate ?? Date())
        _windowDays = State(initialValue: item?.windowDays ?? 30)
        _notes = State(initialValue: item?.notes ?? "")
        _remindBeforeDays = State(initialValue: item.map { $0.remindBeforeDays == 0 ? 3 : $0.remindBeforeDays } ?? 3)
        _photoFilenames = State(initialValue: item?.photoFilenames ?? [])
    }

    private var deadline: Date {
        Calendar.current.date(byAdding: .day, value: windowDays, to: Calendar.current.startOfDay(for: purchaseDate))!
    }

    private var dateFmt: DateFormatter {
        let df = DateFormatter()
        df.dateStyle = .medium
        return df
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("What did you buy?") {
                    TextField("Item name (e.g., Sony headphones)", text: $name)
                        .textContentType(.none)
                    TextField("Store (e.g., Best Buy — optional)", text: $merchant)
                        .textContentType(.organizationName)
                    Picker("Type", selection: $category) {
                        ForEach(VaultCategory.allCases, id: \.self) { cat in
                            Label(cat.rawValue, systemImage: cat.icon).tag(cat)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: category) { _, newCat in
                        if !newCat.presets.contains(where: { $0.days == windowDays }) {
                            windowDays = newCat == .returns ? 30 : 365
                        }
                    }
                }

                Section("Return window / warranty") {
                    DatePicker("Purchase date", selection: $purchaseDate, in: ...Date(), displayedComponents: .date)
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(category.presets) { preset in
                                Button {
                                    windowDays = preset.days
                                } label: {
                                    Text(preset.label)
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 36)
                                        .foregroundStyle(windowDays == preset.days ? Color.white : Color.primary)
                                        .background(
                                            Capsule().fill(windowDays == preset.days ? Color.accentColor : Color(.tertiarySystemFill))
                                        )
                                }
                                .buttonStyle(.plain)
                                .frame(minHeight: 44)
                                .accessibilityLabel("\(preset.label), \(windowDays == preset.days ? "selected" : "not selected")")
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

                    Stepper("Custom length: \(windowDays) days", value: $windowDays, in: 1...1825)
                    LabeledContent("Deadline") {
                        Text(dateFmt.string(from: deadline))
                            .foregroundStyle(Color.accentColor)
                            .fontWeight(.medium)
                    }
                }

                Section {
                    if !photoFilenames.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: 10) {
                                ForEach(photoFilenames, id: \.self) { file in
                                    ReceiptThumb(filename: file) {
                                        photoFilenames.removeAll { $0 == file }
                                    }
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    }

                    Button {
                        showScanner = true
                    } label: {
                        Label("Scan receipt with camera", systemImage: "doc.viewfinder")
                    }
                    .disabled(photoFilenames.count >= 6)

                    PhotosPicker(
                        selection: $selectedPhotos,
                        maxSelectionCount: max(1, 6 - photoFilenames.count),
                        matching: .images
                    ) {
                        Label("Add photos from library", systemImage: "photo.on.rectangle")
                    }
                    .disabled(photoFilenames.count >= 6)

                    if isSavingPhotos {
                        HStack {
                            ProgressView()
                            Text("Processing photos on device…")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Receipt photos (up to 6)")
                } footer: {
                    Text("Saved only on your phone — great for stores that look up receipts digitally or if paper fades.")
                }

                Section {
                    Toggle("Remind me before it expires", isOn: Binding(
                        get: { remindBeforeDays > 0 },
                        set: { newValue in
                            remindBeforeDays = newValue ? 3 : 0
                            if newValue {
                                Task {
                                    let granted = await vault.requestNotifications()
                                    if !granted { showNotifyDeniedAlert = true }
                                }
                            }
                        }
                    ))
                    if remindBeforeDays > 0 {
                        Picker("Lead time", selection: $remindBeforeDays) {
                            Text("1 day before").tag(1)
                            Text("3 days before").tag(3)
                            Text("7 days before").tag(7)
                        }
                    }
                } header: {
                    Text("Deadline alerts")
                } footer: {
                    Text("Local push notification sent at 9:00 AM — scheduled right on your phone, no cloud needed.")
                }

                Section("Notes (order #, SKU, serial)") {
                    TextField("Optional details for a return or claim", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(item == nil ? "New Receipt" : "Edit Receipt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        PhotoStore.delete(names: addedDuringEdit)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.bold)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSavingPhotos)
                }
            }
            .sheet(isPresented: $showScanner) {
                DocumentScannerView { pages in
                    ingest(pages)
                }
                .ignoresSafeArea()
            }
            .onChange(of: selectedPhotos) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task {
                    isSavingPhotos = true
                    var images: [UIImage] = []
                    for pickerItem in newItems {
                        if let data = try? await pickerItem.loadTransferable(type: Data.self),
                           let img = UIImage(data: data) {
                            images.append(img)
                        }
                    }
                    ingest(images)
                    isSavingPhotos = false
                    selectedPhotos = []
                }
            }
            .alert("Notifications are turned off", isPresented: $showNotifyDeniedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your item still saves, but alerts won't arrive. Enable notifications in iOS Settings → Notifications → Receipt Vault.")
            }
        }
    }

    private func ingest(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        isSavingPhotos = true
        Task {
            let names = await PhotoStore.saveImages(images)
            photoFilenames.append(contentsOf: names)
            addedDuringEdit.append(contentsOf: names)
            isSavingPhotos = false
        }
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let merged: VaultItem
        if var existing = item {
            existing.name = cleanName
            existing.merchant = merchant
            existing.category = category
            existing.purchaseDate = purchaseDate
            existing.windowDays = windowDays
            existing.notes = notes
            existing.remindBeforeDays = remindBeforeDays
            existing.photoFilenames = photoFilenames
            merged = existing
        } else {
            merged = VaultItem(
                id: UUID(), name: cleanName, merchant: merchant,
                category: category, purchaseDate: purchaseDate, windowDays: windowDays,
                notes: notes, photoFilenames: photoFilenames, remindBeforeDays: remindBeforeDays
            )
        }
        // Delete from disk only photos that were removed AND saved (not on Cancel).
        if let original = item {
            let orphaned = original.photoFilenames.filter { !photoFilenames.contains($0) }
            PhotoStore.delete(names: orphaned)
        }
        vault.upsert(merged)

        dismiss()
    }
}

struct ReceiptThumb: View {
    let filename: String
    let onRemove: () -> Void
    @State private var image: UIImage?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ProgressView()
                }
            }
            .frame(width: 96, height: 120)
            .clipShape(.rect(cornerRadius: 10))

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.white, .black.opacity(0.6))
                    .frame(width: 44, height: 44, alignment: .topTrailing)
                    .padding(.top, 2)
                    .padding(.trailing, 2)
            }
            .accessibilityLabel("Remove photo")
        }
        .task(id: filename) {
            image = await PhotoStore.loadThumbnail(named: filename, maxDimension: 400)
        }
    }
}

