import SwiftUI

@main
struct FireUpRepsApp: App {
    @StateObject private var gym = GymState.shared
    @StateObject private var store = StoreManager()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(gym)
                .environmentObject(store)
        }
    }
}
