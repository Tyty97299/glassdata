import SwiftUI

@main
struct GlassDataApp: App {
    @State private var store = UsageStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Theme.accent)
                .task { store.start() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                store.resume()
            case .background, .inactive:
                store.suspend()
            @unknown default:
                store.suspend()
            }
        }
    }
}
