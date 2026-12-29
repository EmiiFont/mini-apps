import Foundation

/// All export settings in one Codable blob, persisted to UserDefaults so a
/// half-finished session survives a relaunch.
enum ExportMode: String, Codable, Equatable {
    case document
    case photo

    var label: String {
        switch self {
        case .document: return "Document PDF"
        case .photo: return "Passport photo"
        }
    }
}

struct ExportConfig: Codable, Equatable {
    var mode: ExportMode = .document
    var sheet: SheetSize = .letter
    var cardSize: IDCardSize = .idCard
    var colorMode: ColorMode = .color
    var portalID: String = PortalProfile.rental.id
    var photoSpecID: String = PhotoSpec.us.id
    var watermarkOn = true
    var watermarkText = "Copy — submitted \(Date().formatted(date: .abbreviated, time: .omitted))"

    private static let storageKey = "exportConfig"

    static func load() -> ExportConfig {
        // Debug: `simctl launch <dev> <bundle> --photo-mode` opens in photo mode.
        if ProcessInfo.processInfo.arguments.contains("--photo-mode") {
            var forced = ExportConfig()
            forced.mode = .photo
            return forced
        }
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let config = try? JSONDecoder().decode(ExportConfig.self, from: data) {
            return config
        }
        return ExportConfig()
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
