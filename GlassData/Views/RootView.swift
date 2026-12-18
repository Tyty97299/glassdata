import SwiftUI

struct RootView: View {
    @Environment(UsageStore.self) private var store
    @Environment(\.scenePhase) private var phase

    @State private var tab = LaunchOptions.initialTabIndex
    @State private var showsPermissionPrompt = false
    @State private var hasAsked = false

    private var scheduler: NotificationScheduler { .shared }

    var body: some View {
        ZStack {
            FluidBackground(intensity: store.backgroundIntensity)

            Group {
                if let size = LaunchOptions.widgetPreviewSize {
                    WidgetPreviewScreen(size: size)
                } else if store.isOnboardingComplete == false {
                    OnboardingView()
                } else if store.hasPlan == false {
                    SetupView()
                } else {
                    MainTabView(selection: $tab)
                }
            }
            .transition(.opacity)
        }
        .animation(.smooth(duration: 0.35), value: store.isOnboardingComplete)
        .animation(.smooth(duration: 0.35), value: store.hasPlan)
        .task(id: phase) {
            // Screenshot runs and unit tests must never wait on the system permission pop-up.
            guard LaunchOptions.isDemo == false, LaunchOptions.isRunningTests == false else { return }
            // The system pop-up can only appear from a screen that is on. Ask here, once.
            guard phase == .active else { return }
            await scheduler.refreshAuthorization()
            guard scheduler.permissionState == .notDetermined, scheduler.hasAsked == false else { return }
            _ = await store.requestNotifications()
        }
        .onChange(of: store.isOnboardingComplete) { _, done in
            // Only when iOS still has no answer, so the pop-up is never asked for twice.
            if done, hasAsked == false, scheduler.permissionState == .notDetermined {
                hasAsked = true
                showsPermissionPrompt = true
            }
        }
        .onChange(of: scheduler.openTick) { _, _ in
            // A tapped alert opens the Statistics tab. A missing plan shows the setup screen instead.
            tab = 1
        }
        .sheet(isPresented: $showsPermissionPrompt) {
            permissionPrompt
        }
    }

    private var permissionPrompt: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(Theme.primaryGradient)

            Text(scheduler.permissionState == .denied ? "Alerts are blocked" : "Turn on alerts?")
                .font(Theme.TypeScale.title)

            Text("GlassData can warn you at 50, 80, 90 and 100 percent of your cap, tell you when the pace will go over, and send a daily summary at 20:00. Everything stays on this iPhone.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            switch scheduler.permissionAction {
            case .request:
                PrimaryButton(title: "Turn on notifications", systemImage: "bell") {
                    Task { _ = await store.requestNotifications() }
                    showsPermissionPrompt = false
                }
            case .openSystemSettings:
                PrimaryButton(title: "Open iPhone Settings", systemImage: "gearshape") {
                    scheduler.openSystemSettings()
                    showsPermissionPrompt = false
                }
            case .none:
                EmptyView()
            }

            Button("Not now") { showsPermissionPrompt = false }
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(Theme.Space.large)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
    }
}

/// Shown if onboarding finished without a plan.
struct SetupView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your plan")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Two minutes, then the counting starts.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)

                PlanFormView(mode: .setup)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
    }
}
