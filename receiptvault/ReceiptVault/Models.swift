import Foundation

enum VaultCategory: String, Codable, CaseIterable {
    case returns = "Return window"
    case warranty = "Warranty"

    var label: String { rawValue }

    var icon: String {
        switch self {
        case .returns: return "arrow.uturn.left.circle.fill"
        case .warranty: return "checkmark.shield.fill"
        }
    }

    var presets: [WindowPreset] {
        switch self {
        case .returns:
            return [
                WindowPreset(label: "14 days", days: 14),
                WindowPreset(label: "30 days", days: 30),
                WindowPreset(label: "60 days", days: 60),
                WindowPreset(label: "90 days", days: 90),
            ]
        case .warranty:
            return [
                WindowPreset(label: "6 months", days: 183),
                WindowPreset(label: "1 year", days: 365),
                WindowPreset(label: "2 years", days: 730),
            ]
        }
    }
}

struct WindowPreset: Equatable, Identifiable {
    let label: String
    let days: Int
    var id: String { "\(label)-\(days)" }
}

enum VaultFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case urgent = "Expiring ≤ 7d"
    case returns = "Returns"
    case warranty = "Warranties"
    case expired = "Expired"

    var id: String { rawValue }
}

struct VaultItem: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var merchant: String
    var category: VaultCategory
    var purchaseDate: Date
    var windowDays: Int
    var notes: String
    /// Filenames inside Application Support/ReceiptVault/Photos/
    var photoFilenames: [String]
    var remindBeforeDays: Int // 0 = off

    var expiryDate: Date {
        Calendar.current.date(byAdding: .day, value: windowDays, to: Calendar.current.startOfDay(for: purchaseDate))!
    }

    /// Whole days remaining until deadline (0 on deadline day, negative after).
    func daysRemaining(asOf today: Date = Date()) -> Int {
        let start = Calendar.current.startOfDay(for: today)
        let end = Calendar.current.startOfDay(for: expiryDate)
        return Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0
    }

    enum Urgency {
        case expired, soon, active
    }

    var urgency: Urgency {
        let d = daysRemaining()
        if d < 0 { return .expired }
        if d <= 7 { return .soon }
        return .active
    }

    /// 0…1 progress through the window, for a visual progress bar.
    var elapsedFraction: Double {
        guard windowDays > 0 else { return 1 }
        let elapsed = Double(-(daysRemaining() - windowDays))
        return min(1, max(0, elapsed / Double(windowDays)))
    }

    static func == (lhs: VaultItem, rhs: VaultItem) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.merchant == rhs.merchant
            && lhs.category == rhs.category && lhs.windowDays == rhs.windowDays
            && lhs.purchaseDate == rhs.purchaseDate && lhs.photoFilenames == rhs.photoFilenames
            && lhs.remindBeforeDays == rhs.remindBeforeDays && lhs.notes == rhs.notes
    }
}
