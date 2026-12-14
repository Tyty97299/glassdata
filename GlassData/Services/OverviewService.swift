import Foundation
import Observation

struct OverviewCache: Codable, Sendable {
    var day: Date
    var text: String
    var usedAI: Bool
    var generatedAt: Date
}

/// Writes, caches and hands out the overview. One per day, shown at once, refreshed on demand.
@MainActor
@Observable
final class OverviewService {
    static let shared = OverviewService()

    private(set) var text = ""
    private(set) var usedAI = false
    private(set) var isGenerating = false
    private(set) var aiAvailable = false

    private let storageKey = "glassdata.overview.v1"
    private let defaults = WidgetSnapshot.sharedDefaults

    var note: String {
        usedAI
            ? "Written on this iPhone with Apple Intelligence."
            : "On-device AI is off — showing a summary instead."
    }

    /// Reads the cached overview of today, if there is one.
    func prepare() {
        aiAvailable = AppleOverview.isAvailable
        guard text.isEmpty else { return }
        guard let data = defaults.data(forKey: storageKey),
              let cache = try? JSONDecoder().decode(OverviewCache.self, from: data),
              Calendar.current.isDateInToday(cache.day) else { return }
        text = cache.text
        usedAI = cache.usedAI
    }

    /// Uses today's cached text unless a refresh is asked for. Falls back to the template.
    func generate(facts: OverviewFacts, force: Bool = false) async {
        aiAvailable = AppleOverview.isAvailable
        if force == false, text.isEmpty == false { return }
        guard isGenerating == false else { return }

        isGenerating = true
        defer { isGenerating = false }

        var result: (String, Bool)?
        if aiAvailable, #available(iOS 26.0, *) {
            result = await AppleOverview.generate(facts: facts)
        }

        let output = result ?? (facts.template, false)
        text = output.0
        usedAI = output.1
        save(text: output.0, usedAI: output.1)
    }

    private func save(text: String, usedAI: Bool) {
        let cache = OverviewCache(day: Calendar.current.startOfDay(for: Date()),
                                  text: text,
                                  usedAI: usedAI,
                                  generatedAt: Date())
        guard let data = try? JSONEncoder().encode(cache) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
