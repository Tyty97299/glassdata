import SwiftUI

// MARK: - Hero

/// The remaining data, as big as the screen allows.
struct HeroCard: View {
    var summary: PeriodSummary
    var thresholds: [Int]
    var isLive: Bool

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 60

    private var heroParts: (value: String, unit: String) {
        if let remaining = summary.remainingBytes {
            return ByteText.split(remaining)
        }
        return ByteText.split(summary.mobileBytes)
    }

    private var subtitle: String {
        if let cap = summary.capBytes {
            let days = summary.daysLeft == 1 ? "1 day" : "\(summary.daysLeft) days"
            return "of \(ByteText.full(cap)) · \(days) left"
        }
        let elapsed = max(1, Int(summary.daysElapsed.rounded(.up)))
        return "\(elapsed) days into this period"
    }

    private var accessibilityText: String {
        if let remaining = summary.remainingBytes, let cap = summary.capBytes {
            let percent = Int(((summary.fractionUsed ?? 0) * 100).rounded())
            return "\(ByteText.full(remaining)) left of \(ByteText.full(cap)). \(percent) percent used. \(summary.daysLeft) days left."
        }
        return "\(ByteText.full(summary.mobileBytes)) of mobile data used this period. \(summary.daysLeft) days left."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            HStack(spacing: Theme.Space.tight) {
                Text(summary.isUnlimited ? "Mobile data used" : "Mobile data left")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1.1)
                    .foregroundStyle(Theme.textTertiary)

                Spacer(minLength: Theme.Space.tight)

                if let fraction = summary.fractionUsed {
                    Text(ByteText.percent(fraction))
                        .font(Theme.TypeScale.figure(.caption))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.accent.opacity(0.16)))
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.tight) {
                    Text(heroParts.value)
                        .font(Theme.TypeScale.hero(heroSize))
                        .tracking(-1.5)
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.4)
                        .lineLimit(1)
                    Text(heroParts.unit)
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
                .background(alignment: .leading) {
                    Ellipse()
                        .fill(Theme.accent.opacity(0.22))
                        .frame(width: 230, height: 110)
                        .blur(radius: 48)
                        .offset(x: -16)
                }

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }

            LiquidProgressBar(fraction: summary.fractionUsed ?? 0,
                              thresholds: summary.isUnlimited ? [] : thresholds)

            HStack(spacing: Theme.Space.tight) {
                StatChip(value: "\(summary.daysLeft)", unit: "days", label: "Left")
                StatChip(value: ByteText.split(summary.mobileBytes).value,
                         unit: ByteText.split(summary.mobileBytes).unit,
                         label: "Used")
                StatChip(value: ByteText.split(summary.todayMobileBytes).value,
                         unit: ByteText.split(summary.todayMobileBytes).unit,
                         label: "Today")
            }
        }
        .padding(Theme.Space.card + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: Theme.Radius.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

// MARK: - Mobile and Wi-Fi

struct SplitCard: View {
    var summary: PeriodSummary

    private var total: UInt64 { max(1, summary.mobileBytes &+ summary.wifiBytes) }

    var body: some View {
        Card("Mobile and Wi-Fi") {
            row(title: "Mobile",
                bytes: summary.mobileBytes,
                tint: Theme.accent,
                symbol: "antenna.radiowaves.left.and.right")
            row(title: "Wi-Fi",
                bytes: summary.wifiBytes,
                tint: Theme.accentDeep,
                symbol: "wifi")
            Text("Both directions, read from the iPhone's own interface counters.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private func row(title: String, bytes: UInt64, tint: Color, symbol: String) -> some View {
        VStack(spacing: 7) {
            HStack(spacing: Theme.Space.small) {
                Image(systemName: symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(tint.opacity(0.14)))
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text(ByteText.full(bytes))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText())
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.chipFill)
                    Capsule()
                        .fill(LinearGradient(colors: [tint, tint.opacity(0.5)],
                                             startPoint: .leading,
                                             endPoint: .trailing))
                        .frame(width: max(4, proxy.size.width * CGFloat(Double(bytes) / Double(total))))
                }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Forecast

struct ForecastCard: View {
    var summary: PeriodSummary
    var period: UsagePeriod?
    var now: Date

    private var chartPoints: (actual: [RunningPoint], projection: [RunningPoint]) {
        guard let period else { return ([], []) }
        let actual = period.cumulativeMobile(until: now)
        guard let last = actual.last else { return (actual, []) }
        let end = RunningPoint(date: summary.window.end, total: summary.projectedMobileBytes)
        return (actual, [last, end])
    }

    private var capHitText: String {
        if summary.isOverCap { return "Reached" }
        guard let date = summary.capHitDate else { return "Not this period" }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }

    var body: some View {
        Card("Forecast") {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.tight) {
                let parts = ByteText.split(summary.projectedMobileBytes)
                Text(parts.value)
                    .font(Theme.TypeScale.hero(38))
                    .tracking(-0.8)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("\(parts.unit) by period end")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
            }

            ProjectionChart(actual: chartPoints.actual, projection: chartPoints.projection)
                .padding(.vertical, 2)

            VStack(spacing: Theme.Space.small) {
                MetricRow(title: "Cap reached", value: capHitText, systemImage: "calendar")
                MetricRow(title: "Safe for each day left",
                          value: summary.safeDailyBytes.map(ByteText.full) ?? "—",
                          systemImage: "speedometer")
                MetricRow(title: "Daily pace",
                          value: ByteText.full(UInt64(max(0, summary.dailyRate))),
                          systemImage: "chart.line.uptrend.xyaxis")
            }

            Text("Based on the pace since \(summary.window.start.formatted(.dateTime.day().month(.abbreviated))).")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
    }
}

// MARK: - Unlimited analytics

struct AnalyticsCard: View {
    var analytics: PeriodAnalytics
    var summary: PeriodSummary

    private var splitText: String {
        let total = Double(summary.mobileBytes &+ summary.wifiBytes)
        guard total > 0 else { return "No data yet" }
        let share = Double(summary.mobileBytes) / total
        return "\(Int((share * 100).rounded()))% mobile"
    }

    private var comparisonText: String {
        guard let change = analytics.changeFromPrevious else { return "—" }
        let amount = change.formatted(.percent.precision(.fractionLength(0)))
        return (change >= 0 ? "+" : "−") + amount
    }

    var body: some View {
        Card("At your pace") {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.tight) {
                let parts = ByteText.split(UInt64(max(0, analytics.dailyAverage)))
                Text(parts.value)
                    .font(Theme.TypeScale.hero(38))
                    .tracking(-0.8)
                    .contentTransition(.numericText())
                Text("\(parts.unit) a day on average")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                      spacing: Theme.Space.small) {
                AnalyticsTile(value: analytics.busiestDay?.date.formatted(.dateTime.weekday(.abbreviated)) ?? "—",
                              label: "Busiest day")
                AnalyticsTile(value: analytics.busiestHour.map { "\($0):00" } ?? "—",
                              label: "Busiest hour")
                AnalyticsTile(value: ByteText.full(UInt64(max(0, analytics.weekdayAverage))),
                              label: "Weekday avg")
                AnalyticsTile(value: ByteText.full(UInt64(max(0, analytics.weekendAverage))),
                              label: "Weekend avg")
                AnalyticsTile(value: "\(analytics.streakDays)", label: "Day streak")
                AnalyticsTile(value: comparisonText, label: "vs last period")
            }

            HStack {
                Text("Mobile and Wi-Fi split")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(splitText)
                    .font(.caption.weight(.semibold))
            }
        }
    }
}

struct AnalyticsTile: View {
    var value: String
    var label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(Theme.TypeScale.figure(.headline))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.small)
        .chipSurface(cornerRadius: Theme.Radius.control)
        .accessibilityElement(children: .combine)
    }
}
