import SwiftUI

extension UsageStore {
    /// One edit to the alert settings, saved and rescheduled at once.
    func updateNotifications(_ change: (inout NotificationSettings) -> Void) {
        var settings = notifications
        change(&settings)
        setNotifications(settings)
    }
}

/// A switch with a title, one quiet line under it, and its own saved setting.
struct NoteToggle: View {
    var store: UsageStore
    var title: String
    var subtitle: String
    var keyPath: WritableKeyPath<NotificationSettings, Bool>

    var body: some View {
        Toggle(isOn: Binding(get: { store.notifications[keyPath: keyPath] },
                             set: { newValue in
                                 store.updateNotifications { $0[keyPath: keyPath] = newValue }
                                 Haptics.tap()
                             })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.accent)
    }
}

/// A time of day, stored as an hour and a minute.
struct NoteTimeRow: View {
    var title: String
    var store: UsageStore
    var hourKey: WritableKeyPath<NotificationSettings, Int>
    var minuteKey: WritableKeyPath<NotificationSettings, Int>

    var body: some View {
        HStack(spacing: Theme.Space.small) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Space.tight)
            DatePicker("", selection: binding, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(Theme.accent)
                .accessibilityLabel(title)
        }
    }

    private var binding: Binding<Date> {
        Binding(get: {
            var parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            parts.hour = store.notifications[keyPath: hourKey]
            parts.minute = store.notifications[keyPath: minuteKey]
            return Calendar.current.date(from: parts) ?? Date()
        }, set: { newDate in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newDate)
            store.updateNotifications { settings in
                settings[keyPath: hourKey] = parts.hour ?? 0
                settings[keyPath: minuteKey] = parts.minute ?? 0
            }
            Haptics.tap()
        })
    }
}

/// A stepper row for the live checks, with the value spelled out.
struct NoteStepperRow: View {
    var title: String
    var value: String
    var store: UsageStore
    var range: ClosedRange<Double>
    var step: Double
    var keyPath: WritableKeyPath<NotificationSettings, Double>

    var body: some View {
        Stepper(value: Binding(get: { store.notifications[keyPath: keyPath] },
                               set: { newValue in
                                   store.updateNotifications { $0[keyPath: keyPath] = newValue }
                                   Haptics.tap()
                               }),
                in: range,
                step: step) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: Theme.Space.tight)
                Text(value)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
            }
        }
    }
}
