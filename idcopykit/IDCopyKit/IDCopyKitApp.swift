import SwiftUI

@main
struct IDCopyKitApp: App {
    @StateObject private var document = ScanDocument()
    @StateObject private var store = StoreManager()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(document)
                .environmentObject(store)
        }
    }
}
