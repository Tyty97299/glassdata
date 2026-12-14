import SwiftUI

struct PlanFormView: View {
    enum Mode {
        case setup
        case edit
    }

    var mode: Mode = .setup
    var onFinish: (() -> Void)?

    @Environment(UsageStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var cycle: Plan.Cycle = .monthly
    @State private var isUnlimited = false
    @State private var capText = "20"
    @State private var renewalDay = 1
    @State private var fixedDays = 30
    @State private var carrierText = ""

    private var parsedCap: Double? {
        Double(capText.replacingOccurrences(of: ",", with: "."))
    }

    private var canSave: Bool {
        isUnlimited || (parsedCap ?? 0) > 0
    }

    var body: some View {
        VStack(spacing: 16) {
            Card("Plan type") {
                Picker("Plan type", selection: $cycle) {
                    Text("Monthly").tag(Plan.Cycle.monthly)
                    Text("Travel eSIM").tag(Plan.Cycle.fixedDays)
                }
                .pickerStyle(.segmented)
                .onChange(of: cycle) { _, _ in Haptics.tap() }

                Text(cycle == .monthly
                     ? "A normal phone plan that renews on a day of the month."
                     : "A short eSIM that runs for a set number of days.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            capCard

            if cycle == .monthly {
                Card("Renewal day") {
                    HStack {
                        Text("Renews on the")
                            .font(.subheadline)
                        Spacer()
                        Picker("Renewal day", selection: $renewalDay) {
                            ForEach(1...31, id: \.self) { day in
                                Text(dayLabel(day)).tag(day)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.accent)
                    }
                    Text("Short months use their last day. Your period runs from this day to the day before the next one.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Card("eSIM length") {
                    Stepper(value: $fixedDays, in: 1...365) {
                        Text("\(fixedDays) days per period")
                            .font(.subheadline.weight(.semibold))
                    }
                    Text("Counting starts the day you save this. Each block of \(fixedDays) days is one period.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Card("Already used some? (optional)") {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    TextField("0", text: $carrierText)
                        .keyboardType(.decimalPad)
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                    Text("GB")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .chipSurface(cornerRadius: 14)

                Text("Type the figure your carrier shows right now. GlassData uses it once, to line its total up. iOS cannot read that number by itself.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            PrimaryButton(title: mode == .setup ? "Start counting" : "Save plan",
                          systemImage: "checkmark",
                          isEnabled: canSave) {
                save()
            }
            .padding(.top, 4)

            if mode == .edit {
                Button("Cancel") { dismiss() }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text("All features are free. No ads, no account, no subscription.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
        }
        .onAppear(perform: loadExisting)
    }

    // MARK: - Cap

    private var capCard: some View {
        Card("Data cap") {
            HStack(alignment: .center, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    TextField("20", text: $capText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 70, maxWidth: 170, alignment: .leading)
                        .disabled(isUnlimited)
                        .opacity(isUnlimited ? 0.3 : 1)
                        .accessibilityLabel("Data cap in gigabytes")
                    Text("GB")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .opacity(isUnlimited ? 0.3 : 1)
                }

                Spacer(minLength: 0)

                Toggle("Unlimited", isOn: $isUnlimited)
                    .labelsHidden()
                    .tint(Theme.accent)
                    .onChange(of: isUnlimited) { _, _ in Haptics.tap() }
            }

            HStack(spacing: 8) {
                ForEach([5.0, 10.0, 20.0, 50.0], id: \.self) { value in
                    Button {
                        isUnlimited = false
                        capText = String(Int(value))
                        Haptics.tap()
                    } label: {
                        Text("\(Int(value))")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .chipSurface(cornerRadius: 11)
                    }
                    .buttonStyle(PressableStyle())
                }

                Button {
                    isUnlimited = true
                    Haptics.tap()
                } label: {
                    Text("∞")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .chipSurface(cornerRadius: 11)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Unlimited data")
            }

            Text(isUnlimited
                 ? "Unlimited plans get analytics instead of a cap warning."
                 : "Use the same unit your carrier uses. 1 GB here is 1,000 MB, as carriers count it.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Actions

    private func loadExisting() {
        guard let plan = store.plan else { return }
        cycle = plan.cycle
        isUnlimited = plan.isUnlimited
        if let cap = plan.capGigabytes {
            capText = ByteText.decimal(cap, places: cap < 10 ? 1 : 0)
        }
        renewalDay = plan.renewalDay
        fixedDays = plan.fixedDayCount
    }

    private func save() {
        let startDate = (cycle == .fixedDays && store.plan?.cycle != .fixedDays)
            ? Date()
            : (store.plan?.startDate ?? Date())

        let plan = Plan(cycle: cycle,
                        capGigabytes: isUnlimited ? nil : parsedCap,
                        renewalDay: renewalDay,
                        fixedDayCount: fixedDays,
                        startDate: startDate)

        var carrierBytes: UInt64?
        if let carrier = Double(carrierText.replacingOccurrences(of: ",", with: ".")), carrier > 0 {
            carrierBytes = UInt64(carrier * 1_000_000_000)
        }

        store.savePlan(plan, carrierUsageBytes: carrierBytes)
        if mode == .setup {
            store.completeOnboarding()
        }
        Haptics.success()

        if let onFinish {
            onFinish()
        } else if mode == .edit {
            dismiss()
        }
    }

    private func dayLabel(_ day: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: day)) ?? "\(day)"
    }
}
