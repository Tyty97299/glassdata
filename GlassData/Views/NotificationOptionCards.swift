import SwiftUI

/// Forecast, renewal, summaries, live checks and quiet hours, each with its own switch.
struct NotificationOptionCards: View {
    var store: UsageStore

    var body: some View {
        VStack(spacing: Theme.Space.gutter) {
            forecastCard
            renewalCard
            summariesCard
            liveCard
            patternsCard
            quietCard
        }
    }

    // MARK: Forecast

    private var forecastCard: some View {
        Card("Forecast") {
            NoteToggle(store: store,
                       title: "Projected to go over",
                       subtitle: "One warning per period, when the pace reaches your cap before the renewal day.",
                       keyPath: \.overageEnabled)
        }
    }

    // MARK: Renewal

    private var renewalCard: some View {
        Card("Renewal") {
            NoteToggle(store: store,
                       title: "Renewal reminder",
                       subtitle: "On the renewal day, with what the period used.",
                       keyPath: \.renewalEnabled)
            if store.notifications.renewalEnabled {
                NoteTimeRow(title: "Reminder time",
                            store: store,
                            hourKey: \.renewalHour,
                            minuteKey: \.renewalMinute)
            }

            Divider().overlay(Theme.hairline)

            NoteToggle(store: store,
                       title: "New period started",
                       subtitle: "A short note after the total resets.",
                       keyPath: \.newPeriodEnabled)
        }
    }

    // MARK: Summaries

    private var summariesCard: some View {
        Card("Summaries") {
            NoteToggle(store: store,
                       title: "Daily summary",
                       subtitle: "Today's total, the mobile and Wi-Fi split, and the days left.",
                       keyPath: \.dailyEnabled)
            if store.notifications.dailyEnabled {
                NoteTimeRow(title: "Daily time",
                            store: store,
                            hourKey: \.dailyHour,
                            minuteKey: \.dailyMinute)
            }

            Divider().overlay(Theme.hairline)

            NoteToggle(store: store,
                       title: "Weekly summary",
                       subtitle: "The week against the week before, in percent.",
                       keyPath: \.weeklyEnabled)
            if store.notifications.weeklyEnabled {
                weekdayRow
                NoteTimeRow(title: "Weekly time",
                            store: store,
                            hourKey: \.weeklyHour,
                            minuteKey: \.weeklyMinute)
            }
        }
    }

    private var weekdayRow: some View {
        HStack(spacing: Theme.Space.small) {
            Text("Day")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Space.tight)
            Picker("Day", selection: weekdayBinding) {
                ForEach(1...7, id: \.self) { index in
                    Text(weekdayName(index)).tag(index)
                }
            }
            .pickerStyle(.menu)
            .tint(Theme.accent)
        }
    }

    private var weekdayBinding: Binding<Int> {
        Binding(get: { store.notifications.weeklyWeekday },
                set: { value in
                    store.updateNotifications { $0.weeklyWeekday = value }
                    Haptics.tap()
                })
    }

    private func weekdayName(_ index: Int) -> String {
        let symbols = Calendar.current.weekdaySymbols
        guard symbols.indices.contains(index - 1) else { return "Day \(index)" }
        return symbols[index - 1]
    }

    // MARK: Live checks

    private var liveCard: some View {
        Card("Live checks") {
            NoteToggle(store: store,
                       title: "Fast download",
                       subtitle: "Warns while the app is open and the rate passes your mark. Off by default.",
                       keyPath: \.spikeEnabled)
            if store.notifications.spikeEnabled {
                NoteStepperRow(title: "Rate",
                               value: ByteText.speed(store.notifications.spikeMegabytesPerSecond * 1_000_000),
                               store: store,
                               range: 0.5...50,
                               step: 0.5,
                               keyPath: \.spikeMegabytesPerSecond)
            }

            Divider().overlay(Theme.hairline)

            NoteToggle(store: store,
                       title: "Almost out of data",
                       subtitle: "Warns when the safe amount for each day left drops below your mark.",
                       keyPath: \.lowDailyEnabled)
            if store.notifications.lowDailyEnabled {
                NoteStepperRow(title: "Each day",
                               value: ByteText.full(UInt64(store.notifications.lowDailyMegabytes * 1_000_000)),
                               store: store,
                               range: 20...2_000,
                               step: 20,
                               keyPath: \.lowDailyMegabytes)
            }
        }
    }

    // MARK: Patterns and daily budget

    private var patternsCard: some View {
        Card("Patterns") {
            NoteToggle(store: store,
                       title: "Unusual use today",
                       subtitle: "Warns when today reaches your chosen multiple of the usual amount by this time. Needs at least 3 past days with hourly samples.",
                       keyPath: \.unusualEnabled)
            if store.notifications.unusualEnabled {
                NoteStepperRow(title: "Warn at",
                               value: String(format: "%.1f× usual", store.notifications.unusualFactor),
                               store: store,
                               range: 1.5...3,
                               step: 0.5,
                               keyPath: \.unusualFactor)
                Text("For example, 2× works when today is double the usual amount by this hour. One alert per day, outside quiet hours.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider().overlay(Theme.hairline)

            NoteToggle(store: store,
                       title: "Daily mobile budget",
                       subtitle: "A soft reminder when today's mobile data reaches your own daily mark. Off by default.",
                       keyPath: \.dailyBudgetEnabled)
            if store.notifications.dailyBudgetEnabled {
                NoteStepperRow(title: "Each day",
                               value: ByteText.full(UInt64(store.notifications.dailyBudgetMegabytes * 1_000_000)),
                               store: store,
                               range: 100...20_000,
                               step: 100,
                               keyPath: \.dailyBudgetMegabytes)
                Text("One reminder per day, outside quiet hours. It counts mobile data only.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .id("patterns")
    }

    // MARK: Quiet hours

    private var quietCard: some View {
        Card("Quiet hours") {
            NoteToggle(store: store,
                       title: "Quiet hours",
                       subtitle: "Nothing sounds in this window, except the 100% cap warning.",
                       keyPath: \.quietEnabled)
            if store.notifications.quietEnabled {
                NoteTimeRow(title: "Start",
                            store: store,
                            hourKey: \.quietStartHour,
                            minuteKey: \.quietStartMinute)
                NoteTimeRow(title: "End",
                            store: store,
                            hourKey: \.quietEndHour,
                            minuteKey: \.quietEndMinute)
                Text("A summary that would land inside the window is skipped that time.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
