import SwiftUI

// MARK: - Today at a glance

/// Today against the usual day, the usual amount by this time, and the prediction.
struct TodayGlanceCard: View {
    var patterns: UsagePatterns

    private var today: TodayPattern { patterns.today }

    private var usualLabel: String {
        let names = Calendar.current.weekdaySymbols
        let index = Calendar.current.component(.weekday, from: today.date) - 1
        let name = names.indices.contains(index) ? names[index] : "day"
        return "Usual \(name)"
    }

    var body: some View {
        Card("Today at a glance") {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.tight) {
                let parts = ByteText.split(today.todayBytes)
                Text(parts.value)
                    .font(Theme.TypeScale.hero(38))
                    .tracking(-0.8)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(parts.unit)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Spacer(minLength: Theme.Space.tight)
            }

            Text("Today so far: \(ByteText.full(today.todayMobileBytes)) mobile, \(ByteText.full(today.todayWifiBytes)) Wi-Fi.")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)

            if let usual = today.usualFullDayBytes {
                MetricRow(title: usualLabel,
                          value: ByteText.full(usual),
                          systemImage: "calendar")
            } else {
                MetricRow(title: usualLabel,
                          value: "still learning",
                          systemImage: "calendar")
            }

            if let byNow = today.usualByNowBytes {
                MetricRow(title: "Usual by this time",
                          value: ByteText.full(byNow),
                          systemImage: "clock")
            }

            if let factor = today.factorByNow {
                MetricRow(title: "Pace by now",
                          value: String(format: "%.1f× usual", factor),
                          systemImage: "speedometer",
                          tint: today.unusualLevel == nil ? Theme.accent : Theme.warning)
            }

            if let predicted = today.predictedBytes {
                MetricRow(title: "Predicted today",
                          value: ByteText.full(predicted),
                          systemImage: "sparkles")
            }

            if let usual = today.usualFullDayBytes, usual > 0 {
                LiquidProgressBar(fraction: Double(today.todayBytes) / Double(usual), height: 10)
                Text("Today against your usual full day. A day like today usually uses \(ByteText.full(usual)).")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if patterns.daysWithData < 2 {
                Text("Patterns start after a few days of data. The count is already running.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Unusual banner

/// Shown on Data and Insights when today runs above the alert threshold.
struct UnusualNotice: View {
    var patterns: UsagePatterns

    var body: some View {
        if patterns.today.isUnusual,
           let usual = patterns.today.usualByNowBytes,
           let factor = patterns.today.factorByNow {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .foregroundStyle(Theme.warning)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Unusual data use today")
                        .font(.subheadline.weight(.semibold))
                    Text("You used \(ByteText.full(patterns.today.todayBytes)) so far, \(String(format: "%.1f×", factor)) your usual \(ByteText.full(usual)) by this time.")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel(cornerRadius: 22, tint: Theme.warning)
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Predictions

struct PredictionsCard: View {
    var patterns: UsagePatterns

    private var weekTotal: UInt64? {
        guard patterns.weekForecast.isEmpty == false else { return nil }
        return patterns.weekForecast.reduce(UInt64(0)) { $0 &+ $1.predictedBytes }
    }

    var body: some View {
        Card("Predictions") {
            if patterns.today.predictedBytes == nil, weekTotal == nil, patterns.monthForecastBytes == nil {
                Text("Predictions need at least one past day with data.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                if let today = patterns.today.predictedBytes {
                    MetricRow(title: "Today",
                              value: ByteText.full(today),
                              systemImage: "sun.max")
                }
                if let weekTotal {
                    MetricRow(title: "Next 7 days",
                              value: ByteText.full(weekTotal),
                              systemImage: "calendar.badge.clock")
                }
                if let month = patterns.monthForecastBytes {
                    MetricRow(title: "This month",
                              value: ByteText.full(month),
                              systemImage: "calendar")
                }

                if let basis = patterns.weekForecast.first?.basis {
                    Text("Today's figure uses \(basis). The week adds the next six days from your weekday averages.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Pattern lines

struct PatternsListCard: View {
    var patterns: UsagePatterns

    var body: some View {
        Card("What GlassData notices") {
            if patterns.leadingLines.isEmpty {
                Text("Your usual days appear here after a few days of data.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(patterns.leadingLines, id: \.self) { line in
                    HStack(alignment: .top, spacing: Theme.Space.tight) {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: 6, height: 6)
                            .padding(.top, 6)
                        Text(line)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }
}

// MARK: - Unusual days

struct UnusualDaysCard: View {
    var patterns: UsagePatterns

    var body: some View {
        Card("Unusual days") {
            if patterns.unusualDays.isEmpty {
                Text("No unusual days in the last 30 days.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(patterns.unusualDays) { day in
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.tight) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(day.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.textPrimary)
                            Text("Usual for that weekday: \(ByteText.full(day.usualBytes))")
                                .font(.caption2)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer(minLength: Theme.Space.tight)
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(ByteText.full(day.bytes))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Theme.textPrimary)
                            Text(String(format: "%.1f× usual", day.factor))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Theme.warning)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Text("A day counts as unusual at 1.5 times your usual for that weekday, with at least 50 MB used. Alerts wait for at least three past days of hourly samples.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Learning status

struct LearningStatusCard: View {
    var patterns: UsagePatterns

    private var weekdaysWithBaseline: Int {
        patterns.weekdays.filter { $0.sampleCount > 0 }.count
    }

    private var weekdaysEstablished: Int {
        patterns.weekdays.filter { $0.confidence == .established }.count
    }

    private var statusLine: String {
        if patterns.daysWithData < 3 {
            return "Still learning. A few more days with data make the weekday pattern stronger."
        }
        if patterns.hourDays < UsagePatterns.unusualMinimumDays {
            return "Weekday patterns are forming. Unusual-use alerts start after three past days with hourly samples."
        }
        return "Patterns are active. The confidence grows as more days are counted."
    }

    var body: some View {
        Card("Learning status") {
            MetricRow(title: "Days with data",
                      value: "\(patterns.daysWithData) · \(patterns.confidence.label)",
                      systemImage: "chart.bar.doc.horizontal")
            MetricRow(title: "Hourly baseline",
                      value: "\(patterns.hourDays) days",
                      systemImage: "clock")
            MetricRow(title: "Weekdays with a baseline",
                      value: "\(weekdaysWithBaseline) of 7",
                      systemImage: "calendar")
            MetricRow(title: "Weekdays established",
                      value: "\(weekdaysEstablished) of 7",
                      systemImage: "checkmark.seal")
            if let month = patterns.currentMonth {
                MetricRow(title: "Month baseline",
                          value: "\(month.sampleCount) past days · \(month.confidence.label)",
                          systemImage: "calendar.circle")
            }

            Text(statusLine)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("A weekday is established at four samples. Unusual-use alerts need at least three past days of hourly samples.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - AI brief card

/// One brief panel: daily or weekly. Shows the cached brief at once, then refreshes once per period.
struct AIBriefCard: View {
    @Environment(UsageStore.self) private var store

    var title: String
    var service: BriefService
    var facts: BriefFacts

    var body: some View {
        Card(title) {
            if service.hasBrief == false {
                if service.isGenerating {
                    HStack(spacing: Theme.Space.tight) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Writing the brief…")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    Text("The brief appears here in a moment.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.tight) {
                    Text(service.headline)
                        .font(Theme.TypeScale.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text(service.summaryText)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                    if service.suggestion.isEmpty == false {
                        HStack(alignment: .top, spacing: Theme.Space.tight) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption)
                                .foregroundStyle(Theme.accent)
                            Text(service.suggestion)
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(Theme.Space.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .chipSurface(cornerRadius: Theme.Radius.control)
                    }
                }
            }

            HStack(alignment: .bottom, spacing: Theme.Space.tight) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(service.note)
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("What the AI sees: \(BriefService.whatAISees)")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: Theme.Space.tight)

                Button {
                    Haptics.tap()
                    Task { await service.generate(facts: facts, allowAI: store.isAIEnabled, force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 30, height: 30)
                        .chipSurface(cornerRadius: 10)
                }
                .buttonStyle(PressableStyle())
                .disabled(service.isGenerating)
                .accessibilityLabel("Write the \(title.lowercased()) again")
            }
        }
        .task(id: store.isAIEnabled) {
            let needs = service.prepare(allowAI: store.isAIEnabled)
            if needs || service.hasBrief == false {
                await service.generate(facts: facts, allowAI: store.isAIEnabled)
            }
        }
    }
}
