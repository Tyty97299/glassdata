import SwiftUI

struct OnboardingView: View {
    @Environment(UsageStore.self) private var store
    @State private var page = 0
    @State private var showsPlanForm = false

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            symbol: "cellularbars",
            title: "Know what your plan is doing",
            message: "GlassData reads the iPhone's own network counters. Mobile data and Wi-Fi are counted apart, because mobile is the one with a limit."
        ),
        OnboardingPage(
            symbol: "lock.shield",
            title: "Nothing leaves this iPhone",
            message: "No account. No VPN. No carrier login. No server. Your totals live on the device and in the widget, and nowhere else."
        ),
        OnboardingPage(
            symbol: "info.circle",
            title: "Two things iOS will not give",
            message: "The count starts when you install the app, because iOS keeps no history before that. And iOS never shows your carrier's number, so you can type the carrier's figure once to line the total up."
        )
    ]

    var body: some View {
        Group {
            if showsPlanForm {
                planStep
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                intro
            }
        }
    }

    // MARK: - Intro

    private var intro: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    pageView(pages[index])
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            footer
        }
        .padding(.bottom, 8)
    }

    private func pageView(_ item: OnboardingPage) -> some View {
        ScrollView {
            VStack(spacing: 28) {
                OnboardingArt(symbol: item.symbol)
                    .padding(.top, 24)

                VStack(spacing: 12) {
                    Text(item.title)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(item.message)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private var footer: some View {
        VStack(spacing: 18) {
            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? Theme.accent : Color.secondary.opacity(0.3))
                        .frame(width: index == page ? 22 : 7, height: 7)
                }
            }
            .animation(.smooth(duration: 0.3), value: page)
            .accessibilityHidden(true)

            PrimaryButton(title: page == pages.count - 1 ? "Set up my plan" : "Continue",
                          systemImage: nil) {
                if page < pages.count - 1 {
                    withAnimation(.smooth(duration: 0.35)) { page += 1 }
                } else {
                    Haptics.success()
                    withAnimation(.smooth(duration: 0.4)) { showsPlanForm = true }
                }
            }
            .padding(.horizontal, 24)
        }
        .padding(.bottom, 12)
    }

    // MARK: - Plan step

    private var planStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your plan")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("GlassData needs this once. You can change it later in Settings.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 16)

                PlanFormView(mode: .setup)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
    }
}

struct OnboardingPage {
    var symbol: String
    var title: String
    var message: String
}

/// A phone drawn from shapes, with one clear glyph on the screen.
struct OnboardingArt: View {
    var symbol: String

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.accent.opacity(0.16))
                .frame(width: 236, height: 236)
                .blur(radius: 10)

            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(.ultraThinMaterial)
                .frame(width: 158, height: 244)
                .overlay(
                    RoundedRectangle(cornerRadius: 40, style: .continuous)
                        .strokeBorder(.white.opacity(0.4), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.28), radius: 32, x: 0, y: 18)

            Image(systemName: symbol)
                .font(.system(size: 54, weight: .light))
                .foregroundStyle(Theme.primaryGradient)

            VStack {
                Spacer()
                Capsule()
                    .fill(.white.opacity(0.35))
                    .frame(width: 46, height: 5)
                    .offset(y: 100)
            }
        }
        .frame(height: 270)
        .accessibilityHidden(true)
    }
}
