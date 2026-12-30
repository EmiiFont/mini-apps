import SwiftUI

/// App-wide palette: dark gym canvas with a warm flame accent.
extension Color {
    static let brandAccent = Color(red: 1.0, green: 0.42, blue: 0.21) // flame orange
    static let brandSurface = Color(red: 0.11, green: 0.11, blue: 0.13)
    static let brandElevated = Color(red: 0.16, green: 0.16, blue: 0.19)
}

extension View {
    func brandCanvas() -> some View {
        self.scrollContentBackground(.hidden)
            .background(Color.black)
    }
}
