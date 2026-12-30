import SwiftUI

@main
struct FireUpRepsApp: App {
    @StateObject private var gym = GymState.shared
    @StateObject private var store = StoreManager()
    @StateObject private var pro = ProData()

    init() {
        UITabBar.appearance().backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1)
    }

    var body: some Scene {
        WindowGroup {
            RootTabs()
                .preferredColorScheme(.dark)
                .tint(.brandAccent)
                .environmentObject(gym)
                .environmentObject(store)
                .environmentObject(pro)
        }
    }
}

struct RootTabs: View {
    @State private var selection = ProcessInfo.processInfo.arguments.contains("--show-settings") ? 1 : 0

    var body: some View {
        TabView(selection: $selection) {
            HomeView()
                .tabItem { Label("Warm-up", systemImage: "flame.fill") }
                .tag(0)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(1)
        }
        .background(Color.black)
    }
}
