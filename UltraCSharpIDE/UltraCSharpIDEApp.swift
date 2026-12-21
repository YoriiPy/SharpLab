import SwiftUI

@main
struct UltraCSharpIDEApp: App {
    @StateObject private var store = ProjectStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .preferredColorScheme(store.settings.darkTheme ? .dark : .light)
        }
    }
}
