import SwiftUI
import UserNotifications

/// Every alert, its own switch, the test button and what is waiting in iOS right now.
struct NotificationsView: View {
    @Environment(UsageStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var testMessage = ""

    private var scheduler: NotificationScheduler { .shared }

    private let addable = [10, 20, 25, 30, 40, 50, 60, 70, 75, 80, 85, 90, 95]

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: Theme.Space.gutter) {
                        NotificationPermissionCard()
                        masterCard
                        limitCard
                        if store.notifications.isEnabled {
                            NotificationOptionCards(store: store)
                            scheduleCard.id("bottom")
                        }
                    }
                    .padding(.horizontal, Theme.Space.screen)
                    .padding(.vertical, Theme.Space.medium)
                }
                .scrollIndicators(.hidden)
                .task {
                    await scheduler.refreshAuthorization()
                    await store.refreshNotifications()
                    // Screenshot runs can open the sheet at the Patterns card or at the bottom.
                    if let target = LaunchOptions.notificationsScrollTarget {
                        try? await Task.sleep(for: .milliseconds(500))
                        proxy.scrollTo(target == "patterns" ? "patterns" : "bottom",
                                       anchor: target == "patterns" ? .top : .bottom)
                    }
                }
            }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var masterCard: some View {
        Card("Alerts") {
            Toggle(isOn: Binding(get: { store.notifications.isEnabled },
                                 set: { newValue in
                                     store.updateNotifications { $0.isEnabled = newValue }
                                     Haptics.tap()
                                     if newValue {
                                         Task { _ = await store.requestNotifications() }
                                     }
                                 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Allow alerts")
                        .font(.subheadline.weight(.medium))
                    Text("All local. No account, no server, and nothing is sent anywhere.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.accent)
        }
    }

    // MARK: - Limits

    private var limitCard: some View {
        Card("Data limit") {
            NoteToggle(store: store,
                       title: "Limit warnings",
                       subtitle: "A warning at each percentage of the cap. Each one fires once per period.",
                       keyPath: \.limitEnabled)

            if store.notifications.limitEnabled {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: Theme.Space.tight)],
                          alignment: .leading,
                          spacing: Theme.Space.tight) {
                    ForEach(store.notifications.thresholds, id: \.self) { value in
                        thresholdChip(value)
                    }
                }

                Menu {
                    if remainingPercentages.isEmpty {
                        Text("All added")
                    } else {
                        ForEach(remainingPercentages, id: \.self) { value in
                            Button("\(value)%") { addThreshold(value) }
                        }
                    }
                } label: {
                    HStack(spacing: Theme.Space.hair + 2) {
                        Image(systemName: "plus.circle.fill")
                        Text("Add a percentage")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }

                Text("The 100% warning is the only one that still sounds in quiet hours.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func thresholdChip(_ value: Int) -> some View {
        HStack(spacing: 5) {
            Text("\(value)%")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            Button {
                removeThreshold(value)
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(value) percent")
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .chipSurface(cornerRadius: Theme.Radius.control)
    }

    private var remainingPercentages: [Int] {
        addable.filter { store.notifications.thresholds.contains($0) == false }
    }

    private func addThreshold(_ value: Int) {
        store.updateNotifications { settings in
            if settings.thresholds.contains(value) == false {
                settings.thresholds.append(value)
            }
        }
        Haptics.tap()
    }

    private func removeThreshold(_ value: Int) {
        store.updateNotifications { settings in
            settings.thresholds.removeAll { $0 == value }
        }
        Haptics.tap()
    }

    // MARK: - Test and schedule

    private var scheduleCard: some View {
        Card("Test and schedule") {
            PrimaryButton(title: "Send a test notification", systemImage: "bell.badge") {
                store.sendTestNotification()
                testMessage = scheduler.isAllowed
                    ? "Sent. It appears in a moment."
                    : "Allow notifications first, then try again."
            }

            if testMessage.isEmpty == false {
                Text(testMessage)
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
            }

            Divider().overlay(Theme.hairline)

            if scheduler.scheduled.isEmpty {
                Text("Nothing is scheduled yet.")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(scheduler.scheduled) { note in
                    HStack(alignment: .top, spacing: Theme.Space.small) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(note.body)
                                .font(.caption2)
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: Theme.Space.tight)
                        Text(when(note.fireDate))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Text("These wait on this iPhone. iOS shows them even when GlassData is closed.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func when(_ date: Date?) -> String {
        guard let date else { return "—" }
        if Calendar.current.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
    }
}
