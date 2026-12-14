import SwiftUI

struct RootView: View {
    @Environment(UsageStore.self) private var store

    var body: some View {
        ZStack {
            FluidBackground(intensity: store.backgroundIntensity)

            Group {
                if store.isOnboardingComplete == false {
                    OnboardingView()
                } else if store.hasPlan == false {
                    SetupView()
                } else {
                    MainTabView()
                }
            }
            .transition(.opacity)
        }
        .animation(.smooth(duration: 0.35), value: store.isOnboardingComplete)
        .animation(.smooth(duration: 0.35), value: store.hasPlan)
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
