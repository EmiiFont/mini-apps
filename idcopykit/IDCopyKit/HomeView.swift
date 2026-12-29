import SwiftUI
import StoreKit

struct HomeView: View {
    @EnvironmentObject private var document: ScanDocument
    @EnvironmentObject private var store: StoreManager
    @Environment(\.requestReview) private var requestReview
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    @State private var config = ExportConfig.load()

    @State private var scanning = false
    @State private var pickingSide: ScanSide?
    @State private var adjusting: PendingAdjust?
    @State private var photoCrop: PendingPhotoCrop?
    @State private var cameraPhoto = false
    @State private var pdfData: Data?
    @State private var photoData: Data?
    @State private var isExporting = false
    @State private var showPaywall = false
    @State private var showPreview = false
    @State private var exportError: String?
    @State private var cameraFailed = false
    @State private var faceCheck: FaceCheckResult?
    @State private var showSettings = false

    private let purposes = ["Rental Application", "Employment", "Bank Account", "Visa Application", "Loan Application"]

    private var photoSpec: PhotoSpec { PhotoSpec.spec(id: config.photoSpecID) }
    private var portal: PortalProfile { PortalProfile.profile(id: config.portalID) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Output", selection: $config.mode) {
                        Text("Document PDF").tag(ExportMode.document)
                        Text("Photo").tag(ExportMode.photo)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }

                if config.mode == .document {
                    documentSections
                } else {
                    photoSections
                }
            }
            .navigationTitle("Passport & ID Scan")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if store.unlocked {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(Color.accentColor)
                    } else {
                        Button("Unlock") { showPaywall = true }
                            .font(.subheadline)
                    }
                }
                if document.front != nil || document.back != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Start over", role: .destructive) {
                            document.reset()
                        }
                        .font(.subheadline)
                    }
                }
            }
            .onChange(of: config) { _, _ in config.save() }
            .onChange(of: config.mode) { _, _ in updateFaceCheck() }
            .onAppear {
                DemoCards.populateIfNeeded(document)
                updateFaceCheck()
                let args = ProcessInfo.processInfo.arguments
                if args.contains("--show-settings") { showSettings = true }
                if args.contains("--show-paywall") { showPaywall = true }
                if args.contains("--show-preview"), document.isComplete { export() }
            }
            .sheet(isPresented: $scanning) {
                ScannerView(
                    onDone: { pages in assign(pages) },
                    onError: { cameraFailed = true }
                )
                .ignoresSafeArea()
            }
            .sheet(item: $pickingSide) { side in
                GalleryPicker { image in
                    if config.mode == .photo {
                        photoCrop = PendingPhotoCrop(image: image, aspect: photoSpec.pixels.width / photoSpec.pixels.height)
                    } else {
                        handlePicked(image, side: side)
                    }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $cameraPhoto) {
                CameraPicker { image in
                    photoCrop = PendingPhotoCrop(image: image, aspect: photoSpec.pixels.width / photoSpec.pixels.height)
                }
                .ignoresSafeArea()
            }
            .sheet(item: $photoCrop) { item in
                PhotoCropView(image: item.image, aspect: item.aspect) { cropped in
                    document.front = cropped
                    updateFaceCheck()
                }
            }
            .sheet(item: $adjusting) { item in
                NavigationStack {
                    CornerAdjustView(image: item.image) { corrected in
                        switch item.side {
                        case .front: document.front = corrected
                        case .back: document.back = corrected
                        }
                    }
                }
            }
            .sheet(isPresented: $showPreview) {
                if config.mode == .document, let pdfData {
                    PDFPreviewView(data: pdfData)
                } else if let photoData {
                    PhotoPreviewView(data: photoData, spec: photoSpec)
                }
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView(store: store)
            }
            .fullScreenCover(isPresented: .init(
                get: { !hasSeenOnboarding },
                set: { if !$0 { hasSeenOnboarding = true } }
            )) {
                OnboardingView(onDone: { hasSeenOnboarding = true })
            }
            .alert("Camera unavailable", isPresented: $cameraFailed) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow camera access in Settings → Privacy → Camera, or use the gallery button instead.")
            }
            .alert("Export failed", isPresented: .init(
                get: { exportError != nil },
                set: { _ in exportError = nil }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(exportError ?? "")
            }
        }
    }

    // MARK: Document mode

    @ViewBuilder
    private var documentSections: some View {
        Section {
            PageThumbnailView(
                front: document.front,
                back: document.back,
                sheet: config.sheet,
                cardSize: config.cardSize,
                watermark: config.watermarkOn || !store.unlocked,
                watermarkText: config.watermarkText
            )
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
            .frame(height: 300)

            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
        }

        Section {
            sideRow(.front, title: "Front")
            sideRow(.back, title: "Back")
        }

        Section("Privacy watermark") {
            purposeChips
            Toggle("Add watermark", isOn: $config.watermarkOn)
            if config.watermarkOn {
                TextField(
                    "For Rental Application Only — Dec 2026",
                    text: $config.watermarkText
                )
            }
            if !store.unlocked {
                Text("Free exports include the watermark. Unlock removes it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        settingsSection

        Section {
            buildButton
        } footer: {
            Text("Nothing leaves your phone — scanning, layout and export all run on-device.")
        }
    }

    // MARK: Photo mode

    @ViewBuilder
    private var photoSections: some View {
        Section {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
                    if let image = document.front {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 170, height: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        Image(systemName: "person.crop.square.badge.camera")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                            .frame(width: 170, height: 170)
                    }
                }
                .frame(height: 190)

                Text("\(Int(photoSpec.pixels.width)) × \(Int(photoSpec.pixels.height)) px · ≤ \(photoSpec.maxBytes / 1024) KB · JPEG")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))

            if let status = photoStatus {
                Label {
                    Text(status.text).font(.subheadline.weight(status.ok ? .semibold : .regular))
                } icon: {
                    Image(systemName: status.ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                }
                .foregroundStyle(status.ok ? Color.green : Color.orange)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
            } else {
                Text("Face centered — the crop keeps the spec's aspect automatically.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
            }
        }

        if let check = faceCheck, check.faceFound {
            Section("Composition checks") {
                checkRow(
                    check.headOK,
                    check.headOK
                        ? "Head height \(Int((check.headFraction * 100).rounded()))% of frame — within the 50–69% spec"
                        : "Head fills \(Int((check.headFraction * 100).rounded()))% of frame — tap ✏️ and zoom in (target 50–69%)"
                )
                checkRow(
                    check.centeredOK,
                    check.centeredOK ? "Face centered horizontally" : "Face is off-center — drag the photo in the crop screen"
                )
                checkRow(check.eyesOK, "Eye line in the upper band")
                checkRow(
                    check.backgroundOK,
                    check.backgroundOK
                        ? "Background bright & uniform"
                        : "Background too dark or uneven — retake against a plain, bright wall"
                )
            }
        }

        Section {
            sideRow(.front, title: "Photo")
        }

        Section {
            Picker("Country spec", selection: $config.photoSpecID) {
                ForEach(PhotoSpec.all, id: \.id) { spec in
                    Text(spec.name).tag(spec.id)
                }
            }
        } header: {
            Text("Country spec — US passport is the default")
        }

        Section {
            buildButton
        } footer: {
            Text("Exact pixels, sRGB JPEG, under the size cap — the portal's rejection triggers, handled.")
        }
    }

    private var photoStatus: (text: String, ok: Bool)? {
        guard let check = faceCheck else { return nil }
        if !check.faceFound {
            return ("No face detected — this spec needs a face photo", false)
        }
        let fails = [check.headOK, check.centeredOK, check.eyesOK, check.backgroundOK].filter { !$0 }.count
        if fails == 0 {
            return ("All composition checks passed — ready to upload", true)
        }
        return ("\(fails) composition check\(fails == 1 ? "" : "s") need attention — see below", false)
    }

    // MARK: Shared

    @ViewBuilder
    private var settingsSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showSettings) {
                Picker("Destination", selection: $config.portalID) {
                    ForEach(PortalProfile.all, id: \.id) { profile in
                        Text(profile.name).tag(profile.id)
                    }
                }
                Text(portal.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("Sheet", selection: $config.sheet) {
                    ForEach(SheetSize.allCases) { size in Text(size.label).tag(size) }
                }
                Picker("ID size", selection: $config.cardSize) {
                    ForEach(IDCardSize.allCases) { size in Text(size.label).tag(size) }
                }
                Picker("Color", selection: $config.colorMode) {
                    ForEach(ColorMode.allCases) { mode in Text(mode.label).tag(mode) }
                }
            } label: {
                Text("Destination & page settings")
            }
        } header: {
            Text("Defaults chosen for portal uploads — change if you like")
        }
    }

    private var caption: String {
        if document.front == nil && document.back == nil {
            return "Scan the front, flip, scan the back — one session, done."
        }
        if document.back == nil {
            return "Front captured. Flip the ID and scan the back."
        }
        return "Both sides ready — your PDF matches portal limits."
    }

    private var primaryTitle: String {
        if config.mode == .photo {
            if document.front == nil { return "Add photo" }
            return isExporting ? "Exporting…" : "Export photo"
        }
        if document.front == nil && document.back == nil {
            return "Scan ID — front & back"
        }
        if document.front == nil { return "Scan front side" }
        if document.back == nil { return "Scan back side" }
        return isExporting ? "Building PDF…" : "Build PDF"
    }

    private func primaryAction() {
        if config.mode == .photo {
            if document.front != nil {
                exportPhoto()
            } else {
                cameraPhoto = true
            }
        } else if document.isComplete {
            export()
        } else {
            scanning = true
        }
    }

    /// Gallery imports get automatic rectangle detection: a confident quad
    /// applies instantly; otherwise the manual corner screen opens pre-filled.
    private func handlePicked(_ image: UIImage, side: ScanSide) {
        DispatchQueue.global(qos: .userInitiated).async {
            let corners = ImageOps.detectQuad(in: image)
            DispatchQueue.main.async {
                if let corners {
                    let corrected = ImageOps.correctPerspective(image, corners: corners)
                    switch side {
                    case .front: document.front = corrected
                    case .back: document.back = corrected
                    }
                    updateFaceCheck()
                } else {
                    adjusting = PendingAdjust(side: side, image: image, corners: .standard)
                }
            }
        }
    }

    /// One session can capture both sides: page 1 → front, page 2 → back.
    private func assign(_ pages: [UIImage], preferred: ScanSide? = nil) {
        var iterator = pages.makeIterator()
        if let first = iterator.next() {
            switch preferred {
            case .front:
                document.front = first
            case .back:
                document.back = first
            case .none:
                if document.front == nil {
                    document.front = first
                } else if document.back == nil {
                    document.back = first
                }
            }
        }
        while let page = iterator.next() {
            if document.front == nil {
                document.front = page
            } else if document.back == nil {
                document.back = page
            } else {
                break
            }
        }
        updateFaceCheck()
    }

    private func sideRow(_ side: ScanSide, title: String) -> some View {
        let image = side == .front ? document.front : document.back
        return HStack(spacing: 14) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Rectangle().fill(.quaternary)
                        Image(systemName: "plus")
                    }
                }
            }
            .frame(width: 76, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel(title)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(image == nil ? "Scan or choose a photo" : "Ready — tap ✏️ to adjust corners")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 16) {
                if let image {
                    Button {
                        if config.mode == .photo {
                            photoCrop = PendingPhotoCrop(image: image, aspect: photoSpec.pixels.width / photoSpec.pixels.height)
                        } else {
                            adjusting = PendingAdjust(side: side, image: image)
                        }
                    } label: {
                        Image(systemName: "pencil.circle")
                            .font(.title3)
                    }
                    .accessibilityLabel("Adjust \(title) crop")

                    Menu {
                        Button {
                            pickingSide = side
                        } label: {
                            Label("Replace from gallery", systemImage: "photo.on.rectangle")
                        }
                        Button(role: .destructive) {
                            switch side {
                            case .front: document.front = nil
                            case .back: document.back = nil
                            }
                        } label: {
                            Label("Remove", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.title3)
                    }
                    .accessibilityLabel("More options for \(title)")
                } else {
                    Button {
                        pickingSide = side
                    } label: {
                        Image(systemName: "photo.on.rectangle")
                            .font(.title3)
                    }
                    .accessibilityLabel("Choose \(title) from gallery")

                    Button {
                        if config.mode == .photo {
                            cameraPhoto = true
                        } else {
                            scanning = true
                        }
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("Capture \(title) with camera")
                }
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }

    private var purposeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(purposes, id: \.self) { purpose in
                    Button {
                        config.watermarkText = "For \(purpose) — \(Date().formatted(date: .abbreviated, time: .omitted))"
                    } label: {
                        Text(purpose)
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(
                                    config.watermarkText.hasPrefix("For \(purpose)")
                                        ? Color.accentColor.opacity(0.18)
                                        : Color.secondary.opacity(0.12)
                                )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private var buildButton: some View {
        Button {
            primaryAction()
        } label: {
            HStack {
                if isExporting { ProgressView().padding(.trailing, 6) }
                Text(primaryTitle)
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 6)
        }
        .disabled(isExporting)
    }

    // MARK: Export

    private func export() {
        guard let front = document.front, let back = document.back else { return }
        isExporting = true

        // Honest gate: free exports always carry the watermark; the unlock removes it.
        let effectiveWatermark: String? = {
            if store.unlocked {
                return config.watermarkOn ? config.watermarkText : nil
            }
            return config.watermarkText
        }()

        let settings = PDFBuilder.Settings(
            sheet: config.sheet,
            cardSize: config.cardSize,
            colorMode: config.colorMode,
            maxBytes: portal.maxBytes,
            watermarkText: effectiveWatermark,
            rasterScale: store.unlocked ? 3.0 : 2.0
        )

        // Build off the main thread — compression can take a moment.
        Task {
            let data = await Task.detached(priority: .userInitiated) {
                PDFBuilder.build(front: front, back: back, settings: settings)
            }.value
            isExporting = false
            guard !data.isEmpty else {
                exportError = "Couldn't build the PDF. Try re-scanning."
                return
            }
            pdfData = data
            showPreview = true
            askForRating(afterExport: countExports())
        }
    }

    private func exportPhoto() {
        guard let image = document.front else { return }
        isExporting = true
        let spec = photoSpec

        Task {
            let data = await Task.detached(priority: .userInitiated) {
                PhotoExporter.export(image, spec: spec)
            }.value
            isExporting = false
            guard !data.isEmpty else {
                exportError = "Couldn't process the photo. Try another."
                return
            }
            photoData = data
            showPreview = true
            askForRating(afterExport: countExports())
        }
    }

    private func countExports() -> Int {
        let count = UserDefaults.standard.integer(forKey: "exportCount") + 1
        UserDefaults.standard.set(count, forKey: "exportCount")
        return count
    }

    /// Ask at the moment of success, rarely: 2nd export, then every 10th.
    private func askForRating(afterExport count: Int) {
        if count == 2 || count % 10 == 0 {
            requestReview()
        }
    }

    private func updateFaceCheck() {
        guard config.mode == .photo, let image = document.front else {
            faceCheck = nil
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = FaceCheck.analyze(image)
            DispatchQueue.main.async {
                faceCheck = result
            }
        }
    }

    private func checkRow(_ ok: Bool, _ text: String) -> some View {
        Label(text, systemImage: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .font(.subheadline)
            .foregroundStyle(ok ? Color.green : Color.orange)
    }
}

extension ScanSide: Identifiable {
    var id: String { rawValue }
}

/// An image waiting for the photo crop screen (photo mode).
struct PendingPhotoCrop: Identifiable {
    let image: UIImage
    let aspect: CGFloat
    var id: String { "\(aspect)" }
}

/// An image captured (or picked) that is waiting for corner adjustment.
struct PendingAdjust: Identifiable {
    let side: ScanSide
    let image: UIImage
    var corners = Corners.standard
    var id: String { side.rawValue }
}
