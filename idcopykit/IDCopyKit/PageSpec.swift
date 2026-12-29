import Foundation

enum SheetSize: String, CaseIterable, Identifiable, Codable {
    case letter
    case a4

    var id: String { rawValue }

    /// Points at 72 pt/inch — these are the exact physical PDF page dimensions.
    var points: CGSize {
        switch self {
        case .letter: return CGSize(width: 612, height: 792)
        case .a4: return CGSize(width: 595.28, height: 841.89)
        }
    }

    var label: String {
        switch self {
        case .letter: return "US Letter"
        case .a4: return "A4"
        }
    }
}

enum IDCardSize: String, CaseIterable, Identifiable, Codable {
    case idCard
    case passportPage

    var id: String { rawValue }

    /// Exact physical dimensions converted to points (72 pt/inch).
    var points: CGSize {
        switch self {
        case .idCard:
            // ID-1 / CR80: 85.6 × 54 mm — driver's licenses, most national IDs
            return CGSize(width: 242.6, height: 153.1)
        case .passportPage:
            // Passport data page: 125 × 88 mm
            return CGSize(width: 354.3, height: 249.4)
        }
    }

    var label: String {
        switch self {
        case .idCard: return "ID / license · 85.6 × 54 mm"
        case .passportPage: return "Passport page · 125 × 88 mm"
        }
    }
}

enum ColorMode: String, CaseIterable, Identifiable, Codable {
    case color
    case grayscale
    case blackWhite

    var id: String { rawValue }

    var label: String {
        switch self {
        case .color: return "Color"
        case .grayscale: return "Grayscale"
        case .blackWhite: return "B&W"
        }
    }
}

enum SizeTarget: String, CaseIterable, Identifiable, Codable {
    case original
    case kb500
    case mb1
    case mb2

    var id: String { rawValue }

    var label: String {
        switch self {
        case .original: return "Original size"
        case .kb500: return "Under 500 KB"
        case .mb1: return "Under 1 MB"
        case .mb2: return "Under 2 MB"
        }
    }

    var bytes: Int? {
        switch self {
        case .original: return nil
        case .kb500: return 500 * 1024
        case .mb1: return 1024 * 1024
        case .mb2: return 2 * 1024 * 1024
        }
    }
}

/// Named destinations instead of abstract byte caps — the user picks where
/// the file is going, the app picks the limit. Limits documented from the
/// portals themselves (USCIS help pages, rental portals, KYC flows).
struct PortalProfile: Equatable {
    let id: String
    let name: String
    let subtitle: String
    let maxBytes: Int?

    static let original = PortalProfile(
        id: "original", name: "Original quality",
        subtitle: "No compression", maxBytes: nil
    )
    static let uscis = PortalProfile(
        id: "uscis", name: "USCIS / immigration",
        subtitle: "12 MB limit", maxBytes: 12 * 1024 * 1024
    )
    static let rental = PortalProfile(
        id: "rental", name: "Rental application",
        subtitle: "5 MB limit — Zillow, RentCafe, Apartments.com", maxBytes: 5 * 1024 * 1024
    )
    static let bank = PortalProfile(
        id: "bank", name: "Bank / KYC",
        subtitle: "5 MB limit", maxBytes: 5 * 1024 * 1024
    )
    static let government = PortalProfile(
        id: "government", name: "Government form",
        subtitle: "500 KB limit — DMV, tax portals", maxBytes: 500 * 1024
    )
    static let email = PortalProfile(
        id: "email", name: "Email / WhatsApp",
        subtitle: "2 MB limit", maxBytes: 2 * 1024 * 1024
    )

    static let all: [PortalProfile] = [rental, uscis, bank, government, email, original]
    static func profile(id: String) -> PortalProfile {
        all.first { $0.id == id } ?? rental
    }
}
