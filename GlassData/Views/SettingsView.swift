import SwiftUI

struct SettingsView: View {
    @Environment(UsageStore.self) private var store

    @State private var showsPlanEditor = false
    @State private var showsCorrection = false
    @State private var correctionText = ""
    @State private var correctionDate = Date()
    @State private var showsResetConfirm = false
    @State private var showsDiagnostics = false
    @State private var showsNotifications = LaunchOptions.opensNotifications
    @State private var exportFile: ExportFile?

    private var scheduler: NotificationScheduler { .shared }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.gutter) {
                HStack {
                    Text("Settings")
                        .font(Theme.TypeScale.title)
                    Spacer()
                }
                .padding(.top, 6)

                NotificationPermissionCard()

                planCard
                trackingCard
                themeCard
                notificationsCard
                aiCard
                dataCard
                diagnosticsCard
                aboutCard
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .task { await scheduler.refreshAuthorization() }
        .sheet(isPresented: $showsPlanEditor) {
            NavigationStack {
                ScrollView {
                    PlanFormView(mode: .edit)
                        .padding(.horizontal, Theme.Space.screen)
                        .padding(.vertical, Theme.Space.medium)
                }
                .scrollIndicators(.hidden)
                .navigationTitle("Plan")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showsCorrection) {
            correctionSheet
        }
        .sheet(isPresented: $showsDiagnostics) {
            DiagnosticsView()
        }
        .sheet(isPresented: $showsNotifications) {
            NotificationsView()
        }
        .sheet(item: $exportFile) { file in
            ShareSheet(items: [file.url])
        }
        .confirmationDialog("Reset this period?",
                           isPresented: $showsResetConfirm,
                           titleVisibility: .visible) {
            Button("Reset the total", role: .destructive) {
                store.resetPeriod()
                Haptics.warning()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The total goes back to zero and counting starts again from here. Past periods stay in History.")
        }
    }

    // MARK: - Cards

    private var planCard: some View {
        Card("Plan") {
            if let plan = store.plan {
                HStack(alignment: .firstTextBaseline) {
                    Text(plan.capText)
                        .font(Theme.TypeScale.title)
                    Spacer()
                    Text(plan.cycle == .monthly
                         ? "Renews on the \(ordinal(plan.renewalDay))"
                         : "\(plan.fixedDayCount) day periods")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
                if let window = store.summary?.window {
                    Text("Now: \(window.start.formatted(.dateTime.day().month(.abbreviated))) – \(window.end.addingTimeInterval(-1).formatted(.dateTime.day().month(.abbreviated)))")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            SecondaryButton(title: "Edit plan", systemImage: "square.and.pencil") {
                showsPlanEditor = true
            }
        }
    }

    private var trackingCard: some View {
        Card("Tracking") {
            Toggle(isOn: Binding(get: { store.isTrackingEnabled },
                                 set: { newValue in
                                     store.setTracking(newValue)
                                     Haptics.tap()
                                 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Count my data")
                        .font(.subheadline.weight(.medium))
                    Text("Off pauses the count. The total stays where it is.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .tint(Theme.accent)

            Text("The count runs in the app, in the widget and about every fifteen minutes in the background when iOS allows it.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var themeCard: some View {
        Card("Theme") {
            Picker("Theme", selection: Binding(get: { store.appearance },
                                               set: { mode in
                                                   store.setAppearance(mode)
                                                   Haptics.tap()
                                               })) {
                ForEach(Appearance.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text("System follows your iPhone setting. Your choice is saved.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var notificationsCard: some View {
        Card("Notifications") {
            Button {
                Haptics.tap()
                showsNotifications = true
            } label: {
                MetricRow(title: "Alerts and summaries",
                          value: notificationValue,
                          systemImage: "bell.badge")
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(Theme.textPrimary)

            Text("Limit warnings, the forecast, renewal, daily and weekly summaries, quiet hours. All local.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var notificationValue: String {
        let settings = store.notifications
        guard settings.isEnabled else { return "off" }
        guard settings.limitEnabled else { return "on" }
        return "\(settings.thresholds.count) limits"
    }

    private var aiCard: some View {
        Card("Apple Intelligence") {
            Toggle(isOn: Binding(get: { store.isAIEnabled },
                                 set: { newValue in
                                     store.setAIEnabled(newValue)
                                     Haptics.tap()
                                 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("On-device briefs")
                        .font(.subheadline.weight(.medium))
                    Text("Use Apple's on-device model for the daily and weekly briefs. The model runs on this iPhone. No network, no cloud, no API key.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.accent)

            Divider().overlay(Theme.hairline)

            MetricRow(title: "Status",
                      value: AppleBrief.status.label,
                      systemImage: "sparkles",
                      tint: AppleBrief.status.isAvailable ? Theme.accent : Theme.textSecondary)

            Text(AppleBrief.status.detail)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("What the AI sees: \(BriefService.whatAISees)")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var dataCard: some View {
        Card("Data") {
            Button {
                Haptics.tap()
                correctionDate = Date()
                correctionText = ""
                showsCorrection = true
            } label: {
                MetricRow(title: store.anchor == nil ? "Carrier figure" : "Carrier figure in use",
                          value: ByteText.full(store.mobileBytesShown),
                          systemImage: "checkmark.seal")
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(Theme.textPrimary)

            if let anchor = store.anchor {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your figure: \(ByteText.full(anchor.carrierBytes)) on \(anchor.date.formatted(.dateTime.day().month(.abbreviated).hour().minute())). Counted: \(ByteText.full(store.period?.mobileBytes ?? 0)).")
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("The counted data stays untouched. The difference is shown, not added to it.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Use the counted total") {
                        store.clearAnchor()
                        Haptics.tap()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
            }

            Divider().overlay(Theme.hairline)

            Button {
                Haptics.tap()
                exportFile = store.exportCSV().map(ExportFile.init)
            } label: {
                MetricRow(title: "Export as CSV", value: "", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(Theme.textPrimary)

            Divider().overlay(Theme.hairline)

            Button {
                Haptics.tap()
                showsResetConfirm = true
            } label: {
                HStack(spacing: Theme.Space.small) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.danger)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Theme.danger.opacity(0.14)))
                    Text("Reset this period")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.danger)
                    Spacer()
                }
            }
            .buttonStyle(PressableStyle())
        }
    }

    private var diagnosticsCard: some View {
        Card("Diagnostics") {
            Button {
                Haptics.tap()
                showsDiagnostics = true
            } label: {
                MetricRow(title: "Counter diagnostics",
                          value: store.countersReadable ? "reading" : "no counters",
                          systemImage: "waveform.path.ecg")
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(Theme.textPrimary)

            Text("Shows the accuracy of the count, every interface the phone returns, and the raw byte counts.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var aboutCard: some View {
        Card("About") {
            Text("GlassData reads the iPhone's own network interface counters. It needs no account, no VPN, no carrier login and no server.")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("iOS does not expose the carrier's usage figure, and gives apps no background network metering. The count runs while the app is open, in the widget, and in short background tasks when iOS allows. This app counts the whole device: per-app usage on iOS needs a system-wide VPN or a Network Extension, so GlassData does not offer it.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("Version")
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(appVersion)
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    // MARK: - Carrier figure sheet

    private var correctionSheet: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Text("Your carrier's figure")
                .font(.system(.title3, design: .rounded, weight: .semibold))
            Text("Type the mobile data your carrier shows right now, and when you read it. GlassData keeps its own count and shows your figure beside it. Nothing is overwritten.")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.tight) {
                TextField("12.4", text: $correctionText)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("GB")
                    .font(.headline)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(Theme.Space.medium - 2)
            .chipSurface(cornerRadius: Theme.Radius.control)

            DatePicker("When you read it", selection: $correctionDate, displayedComponents: [.date, .hourAndMinute])
                .font(.subheadline)
                .tint(Theme.accent)

            Text("The app has counted \(ByteText.full(store.period?.mobileBytes ?? 0)) for this period.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)

            PrimaryButton(title: "Use this figure", systemImage: "checkmark", isEnabled: parsedCorrection != nil) {
                if let bytes = parsedCorrection {
                    store.setAnchor(carrierBytes: bytes, at: correctionDate)
                    Haptics.success()
                }
                showsCorrection = false
            }

            Button("Cancel") { showsCorrection = false }
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(Theme.Space.large)
        .presentationDetents([.height(480)])
    }

    // MARK: - Helpers

    private var parsedCorrection: UInt64? {
        guard let value = Double(correctionText.replacingOccurrences(of: ",", with: ".")), value >= 0 else {
            return nil
        }
        return UInt64(value * 1_000_000_000)
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func ordinal(_ day: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: day)) ?? "\(day)"
    }
}

// MARK: - Notification permission

/// The true answer from iOS, the reason no pop-up appeared, and one button that does the right
/// next step: ask, open iPhone Settings, or nothing.
struct NotificationPermissionCard: View {
    @Environment(UsageStore.self) private var store
    @State private var isAsking = false

    private var scheduler: NotificationScheduler { .shared }

    var body: some View {
        Card("Notification permission") {
            MetricRow(title: "Status",
                      value: scheduler.permissionState.label,
                      systemImage: statusSymbol,
                      tint: statusTint)

            Text(scheduler.permissionExplanation)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            switch scheduler.permissionAction {
            case .request:
                PrimaryButton(title: "Enable notifications",
                              systemImage: "bell.badge",
                              isEnabled: isAsking == false) {
                    ask()
                }
            case .openSystemSettings:
                SecondaryButton(title: "Open iPhone Settings", systemImage: "gearshape") {
                    Haptics.tap()
                    scheduler.openSystemSettings()
                }
            case .none:
                Text("Notifications are on. The alerts on the next screen are live.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task { await scheduler.refreshAuthorization() }
    }

    private func ask() {
        isAsking = true
        Haptics.tap()
        Task {
            _ = await store.requestNotifications()
            await scheduler.refreshAuthorization()
            isAsking = false
            if scheduler.permissionState.allowsNotifications {
                Haptics.success()
            }
        }
    }

    private var statusSymbol: String {
        switch scheduler.permissionState {
        case .notDetermined: return "questionmark.circle"
        case .denied: return "bell.slash"
        case .authorized: return "bell.badge"
        case .provisional: return "bell"
        }
    }

    private var statusTint: Color {
        switch scheduler.permissionState {
        case .notDetermined: return Theme.textSecondary
        case .denied: return Theme.danger
        case .authorized, .provisional: return Theme.accent
        }
    }
}
