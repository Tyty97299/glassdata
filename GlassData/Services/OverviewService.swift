import Foundation
import Observation

struct BriefCache: Codable, Sendable {
    var periodStart: Date
    var headline: String
    var summary: String
    var suggestion: String
    var usedAI: Bool
    var attemptedAI: Bool = false
    var generatedAt: Date
}

/// Writes, caches and hands out the on-device briefs. One daily cache and one weekly cache.
/// The model never supplies figures: it only rephrases the `BriefFacts` prompt.
@MainActor
@Observable
final class BriefService {
    static let daily = BriefService(storageKey: "glassdata.ai.daily.v2", scope: .day)
    static let weekly = BriefService(storageKey: "glassdata.ai.weekly.v1", scope: .week)

    /// The daily brief keeps its old name, so the Statistics card and the Insights tab share it.
    static var shared: BriefService { daily }

    enum Scope: Sendable {
        case day
        case week
    }

    private(set) var headline = ""
    private(set) var summaryText = ""
    private(set) var suggestion = ""
    private(set) var usedAI = false
    private(set) var isGenerating = false
    private(set) var aiAvailable = false
    private(set) var status: AppleAIStatus = .unsupportedOS

    /// Kept for callers that only want the summary text.
    var text: String { summaryText }
    var hasBrief: Bool { summaryText.isEmpty == false }

    private let storageKey: String
    private let scope: Scope
    private let defaults = WidgetSnapshot.sharedDefaults
    private var allowAI = true
    private var lastAttemptedAI = false

    init(storageKey: String, scope: Scope) {
        self.storageKey = storageKey
        self.scope = scope
    }

    var note: String {
        if usedAI {
            return "Written on this iPhone with Apple Intelligence."
        }
        if allowAI == false {
            return "On-device AI is off in Settings — showing a plain summary instead."
        }
        if aiAvailable == false {
            return "Apple Intelligence is not ready — showing a plain summary instead."
        }
        return "On-device AI is off — showing a plain summary instead."
    }

    /// What the model gets, in plain words for Settings and Insights.
    static let whatAISees = "Only the totals and pattern figures that GlassData already counted on this iPhone. No app history, no network, no account."

    /// Reads the cached brief for this day or week. Returns true when a brief should be written.
    @discardableResult
    func prepare(allowAI: Bool = true, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        self.allowAI = allowAI
        refreshStatus()
        let start = periodStart(for: now, calendar: calendar)
        guard let data = defaults.data(forKey: storageKey),
              let cache = try? JSONDecoder().decode(BriefCache.self, from: data),
              calendar.isDate(cache.periodStart, inSameDayAs: start) else {
            clearText()
            return true
        }
        headline = cache.headline
        summaryText = cache.summary
        suggestion = cache.suggestion
        usedAI = cache.usedAI
        lastAttemptedAI = cache.attemptedAI
        if allowAI == false, cache.usedAI {
            clearText()
            return true
        }
        if allowAI, aiAvailable, cache.usedAI == false, cache.attemptedAI == false {
            return true
        }
        return false
    }

    /// Writes the brief, or uses the deterministic fallback when AI is off or fails.
    func generate(facts: BriefFacts,
                  allowAI: Bool = true,
                  force: Bool = false,
                  now: Date = Date(),
                  calendar: Calendar = .current) async {
        self.allowAI = allowAI
        refreshStatus()
        if force == false, hasBrief {
            if allowAI == false {
                if usedAI == false { return }
            } else if usedAI || lastAttemptedAI {
                return
            }
        }
        guard isGenerating == false else { return }

        isGenerating = true
        defer { isGenerating = false }

        var draft = facts.fallback
        var wroteWithAI = false
        var attempted = false
        if allowAI, aiAvailable {
            attempted = true
            if let ai = await AppleBrief.generate(prompt: facts.prompt) {
                draft = BriefDraft(headline: ai.headline.isEmpty ? facts.fallbackHeadline : ai.headline,
                                   summary: ai.summary.isEmpty ? facts.fallbackSummary : ai.summary,
                                   suggestion: ai.suggestion.isEmpty ? facts.fallbackSuggestion : ai.suggestion)
                wroteWithAI = true
            }
        }

        headline = draft.headline
        summaryText = draft.summary
        suggestion = draft.suggestion
        usedAI = wroteWithAI
        lastAttemptedAI = attempted
        save(draft: draft, usedAI: wroteWithAI, attemptedAI: attempted, now: now, calendar: calendar)
    }

    /// Clears the visible brief and its saved copy.
    func clear() {
        clearText()
        defaults.removeObject(forKey: storageKey)
    }

    /// Clears both the daily and weekly caches. Called when the owner clears all data.
    static func clearCaches() {
        daily.clear()
        weekly.clear()
    }

    // MARK: - Internals

    private func refreshStatus() {
        status = AppleBrief.status
        aiAvailable = status == .available
    }

    private func clearText() {
        headline = ""
        summaryText = ""
        suggestion = ""
        usedAI = false
        lastAttemptedAI = false
    }

    private func periodStart(for date: Date, calendar: Calendar) -> Date {
        switch scope {
        case .day:
            return calendar.startOfDay(for: date)
        case .week:
            return calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        }
    }

    private func save(draft: BriefDraft,
                      usedAI: Bool,
                      attemptedAI: Bool,
                      now: Date,
                      calendar: Calendar) {
        let cache = BriefCache(periodStart: periodStart(for: now, calendar: calendar),
                               headline: draft.headline,
                               summary: draft.summary,
                               suggestion: draft.suggestion,
                               usedAI: usedAI,
                               attemptedAI: attemptedAI,
                               generatedAt: now)
        guard let data = try? JSONEncoder().encode(cache) else { return }
        defaults.set(data, forKey: storageKey)
    }
}

/// The daily service keeps its old name.
typealias OverviewService = BriefService
