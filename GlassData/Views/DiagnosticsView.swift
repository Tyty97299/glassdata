import SwiftUI

/// A live look at the raw interface counters. This is how the reader is confirmed on a real phone.
struct DiagnosticsView: View {
    @Environment(UsageStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var snapshot = CounterSnapshot()
    @State private var lastUpdate = Date.distantPast

    private var others: [InterfaceReading] {
        snapshot.interfaces.filter { $0.matters == false }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Space.gutter) {
                    readCard
                    relevantCard
                    othersCard
                    footnote
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.vertical, Theme.Space.medium)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("Diagnostics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await pollForever() }
        }
    }

    // MARK: - Cards

    private var readCard: some View {
        Card("Read") {
            MetricRow(title: "Source",
                      value: snapshot.interfaces.isEmpty ? "none" : snapshot.source.rawValue,
                      systemImage: "antenna.radiowaves.left.and.right")
            MetricRow(title: "Interfaces found",
                      value: "\(snapshot.interfaces.count)",
                      systemImage: "list.bullet")
            MetricRow(title: "Live read",
                      value: lastUpdate == .distantPast ? "waiting" : lastUpdate.formatted(date: .omitted, time: .standard),
                      systemImage: "clock")
            MetricRow(title: "App sample",
                      value: store.lastSampleAt == .distantPast ? "not yet" : store.lastSampleAt.formatted(date: .omitted, time: .standard),
                      systemImage: "arrow.clockwise")

            if snapshot.relevant.isEmpty {
                Text("No en0, en1 or pdp_ip interface came back. The counters cannot move until one appears here.")
                    .font(.caption)
                    .foregroundStyle(Theme.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("Updates once a second while this screen is open.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private var relevantCard: some View {
        Card("Counted interfaces") {
            if snapshot.relevant.isEmpty {
                Text("None found yet.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(snapshot.relevant) { reading in
                    InterfaceRawRow(reading: reading)
                    if reading.id != snapshot.relevant.last?.id {
                        Divider().overlay(Theme.hairline)
                    }
                }
            }

            HStack {
                Text("Mobile total")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(ByteText.full(snapshot.cellularBytes))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
            }
            HStack {
                Text("Wi-Fi total")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(ByteText.full(snapshot.wifiBytes))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
            }

            Text("GlassData adds each increase to your period total. A lower number means the counter restarted; only the new value is added.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var othersCard: some View {
        if others.isEmpty == false {
            Card("Other interfaces") {
                ForEach(others.prefix(16)) { reading in
                    HStack {
                        Text(reading.name)
                            .font(.caption.monospaced())
                        Spacer()
                        Text(reading.total.formatted())
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                if others.count > 16 {
                    Text("+ \(others.count - 16) more")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
    }

    private var footnote: some View {
        Text("These numbers are the phone's own counters since it last started. They are not the carrier's figure.")
            .font(.caption2)
            .foregroundStyle(Theme.textTertiary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Theme.Space.tight)
    }

    // MARK: - Live polling

    private func pollForever() async {
        while Task.isCancelled == false {
            snapshot = NetworkCounters.read()
            lastUpdate = Date()
            try? await Task.sleep(for: .seconds(1))
        }
    }
}

struct InterfaceRawRow: View {
    var reading: InterfaceReading

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: Theme.Space.tight) {
                Text(reading.name)
                    .font(.subheadline.weight(.semibold).monospaced())
                if reading.isWifi {
                    tag("Wi-Fi")
                } else if reading.isCellular {
                    tag("Cellular")
                }
                Spacer(minLength: Theme.Space.hair)
                Text(reading.source.rawValue)
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
            }

            HStack(spacing: Theme.Space.small) {
                rawPair("in", reading.received)
                rawPair("out", reading.sent)
                Spacer(minLength: 0)
                Text(ByteText.full(reading.total))
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reading.name), \(reading.isCellular ? "cellular" : "Wi-Fi"). Received \(reading.received) bytes, sent \(reading.sent) bytes, from \(reading.source.rawValue).")
    }

    private func rawPair(_ label: String, _ value: UInt64) -> some View {
        HStack(spacing: Theme.Space.hair) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
            Text(value.formatted())
                .font(.caption.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.accent.opacity(0.16)))
    }
}
