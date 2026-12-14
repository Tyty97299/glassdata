import SwiftUI

struct SettingsView: View {
    @Environment(UsageStore.self) private var store

    @State private var showsPlanEditor = false
    @State private var showsCorrection = false
    @State private var correctionText = ""
    @State private var showsResetConfirm = false
    @State private var showsDiagnostics = false
    @State private var exportFile: ExportFile?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Text("Settings")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Spacer()
                }
                .padding(.top, 6)

                planCard
                trackingCard
                alertsCard
                dataCard
                diagnosticsCard
                aboutCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $showsPlanEditor) {
            NavigationStack {
                ScrollView {
                    PlanFormView(mode: .edit)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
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
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Spacer()
                    Text(plan.cycle == .monthly
                         ? "Renews on the \(ordinal(plan.renewalDay))"
                         : "\(plan.fixedDayCount) day periods")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let window = store.summary?.window {
                    Text("Now: \(window.start.formatted(.dateTime.day().month(.abbreviated))) – \(window.end.addingTimeInterval(-1).formatted(.dateTime.day().month(.abbreviated)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
                        .foregroundStyle(.secondary)
                }
            }
            .tint(Theme.accent)
        }
    }

    private var alertsCard: some View {
        Card("Alerts") {
            Toggle(isOn: Binding(get: { store.alertsEnabled },
                                 set: { newValue in
                                     store.setAlerts(newValue)
                                     Haptics.tap()
                                 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tell me before the cap")
                        .font(.subheadline.weight(.medium))
                    Text("Local notifications only. Nothing is sent to a server.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(Theme.accent)

            HStack(spacing: 8) {
                ForEach([50, 80, 90, 100], id: \.self) { value in
                    let isOn = store.alertThresholds.contains(value)
                    Button {
                        toggleThreshold(value)
                    } label: {
                        Text("\(value)%")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isOn ? Theme.onAccent : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background {
                                if isOn {
                                    Capsule().fill(Theme.primaryGradient)
                                } else {
                                    Capsule().fill(.white.opacity(0.08))
                                }
                            }
                            .overlay(Capsule().strokeBorder(.white.opacity(isOn ? 0.4 : 0.12), lineWidth: 0.7))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(store.alertsEnabled == false)
                    .opacity(store.alertsEnabled ? 1 : 0.4)
                    .accessibilityLabel("Alert at \(value) percent")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }

            Text("A renewal reminder is also set for the last day of each period.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private var dataCard: some View {
        Card("Data") {
            Button {
                Haptics.tap()
                showsCorrection = true
            } label: {
                MetricRow(title: "Correct the total by hand",
                          value: store.summary.map { ByteText.full($0.mobileBytes) } ?? "—",
                          systemImage: "slider.horizontal.3")
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(.primary)

            Divider().overlay(.white.opacity(0.1))

            Button {
                Haptics.tap()
                exportFile = store.exportCSV().map(ExportFile.init)
            } label: {
                MetricRow(title: "Export as CSV", value: "", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(.primary)

            Divider().overlay(.white.opacity(0.1))

            Button {
                Haptics.tap()
                showsResetConfirm = true
            } label: {
                HStack(spacing: 12) {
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
            .foregroundStyle(.primary)

            Text("Shows every interface the phone returns, which API supplied it, and the raw byte counts.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var aboutCard: some View {
        Card("About") {
            Text("GlassData reads the iPhone's own network interface counters. It needs no account, no VPN, no carrier login and no server.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("iOS does not expose the carrier's usage figure, and gives apps no background network metering. The count runs while the app is open and when it comes back to the foreground. Correct it against your carrier once, and the total follows your plan from there.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("Version")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(appVersion)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Correction sheet

    private var correctionSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Set the mobile total")
                .font(.system(.title3, design: .rounded, weight: .semibold))
            Text("Type the figure your carrier shows for this period. This replaces the total. Counting continues from here.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                TextField("12.4", text: $correctionText)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("GB")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .chipSurface(cornerRadius: 16)

            PrimaryButton(title: "Set total", systemImage: "checkmark", isEnabled: parsedCorrection != nil) {
                if let bytes = parsedCorrection {
                    store.correctMobileTotal(to: bytes)
                    Haptics.success()
                }
                showsCorrection = false
            }

            Button("Cancel") { showsCorrection = false }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(24)
        .presentationDetents([.height(380)])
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

    private func toggleThreshold(_ value: Int) {
        var thresholds = store.alertThresholds
        if let index = thresholds.firstIndex(of: value) {
            thresholds.remove(at: index)
        } else {
            thresholds.append(value)
        }
        store.setThresholds(thresholds)
        Haptics.tap()
    }

    private func ordinal(_ day: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: day)) ?? "\(day)"
    }
}
