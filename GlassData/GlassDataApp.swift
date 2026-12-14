import SwiftUI

@main
struct GlassDataApp: App {
    @State private var store = UsageStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // The background tasks must be registered before the app finishes starting.
        BackgroundWork.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Theme.accent)
                .preferredColorScheme(store.appearance.colorScheme)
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
