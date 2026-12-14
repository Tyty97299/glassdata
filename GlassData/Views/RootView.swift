import SwiftUI

struct RootView: View {
    @Environment(UsageStore.self) private var store

    @State private var tab = 0
    @State private var showsPermissionPrompt = false
    @State private var hasAsked = false

    private var scheduler: NotificationScheduler { .shared }

    var body: some View {
        ZStack {
            FluidBackground(intensity: store.backgroundIntensity)

            Group {
                if store.isOnboardingComplete == false {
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
        .onChange(of: store.isOnboardingComplete) { _, done in
            // The right moment: onboarding is done and the plan is set.
            if done, hasAsked == false {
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

            Text("Turn on alerts?")
                .font(Theme.TypeScale.title)

            Text("GlassData can warn you at 50, 80, 90 and 100 percent of your cap, tell you when the pace will go over, and send a daily summary at 20:00. Everything stays on this iPhone.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            PrimaryButton(title: "Turn on notifications", systemImage: "bell") {
                Task {
                    _ = await NotificationScheduler.shared.requestAuthorization()
                    await store.refreshNotifications()
                }
                showsPermissionPrompt = false
            }

            Button("Not now") { showsPermissionPrompt = false }
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(Theme.Space.large)
        .presentationDetents([.height(360)])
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
