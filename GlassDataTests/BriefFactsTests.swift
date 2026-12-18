import XCTest
@testable import GlassData

final class BriefFactsTests: XCTestCase {
    private let calendar = testCalendar()

    func testDailyFactsUseOnlyStoredFiguresAndGiveFallback() {
        let now = testDate(2026, 12, 23, 10, calendar: calendar)
        let state = makeTestState(days: [(testDate(2026, 12, 22, calendar: calendar), 1_000_000_000)],
                                  now: now,
                                  calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)
        let window = PeriodWindow(start: testDate(2026, 12, 1, 0, calendar: calendar),
                                  end: testDate(2027, 1, 1, 0, calendar: calendar))
        let summary = PeriodSummary(window: window,
                                    mobileBytes: 9_000_000_000,
                                    wifiBytes: 2_000_000_000,
                                    capBytes: 10_000_000_000,
                                    daysInPeriod: 31,
                                    daysLeft: 9,
                                    daysElapsed: 22,
                                    dailyRate: 409_090_909,
                                    remainingBytes: 1_000_000_000,
                                    fractionUsed: 0.9,
                                    projectedMobileBytes: 12_000_000_000,
                                    capHitDate: testDate(2026, 12, 30, calendar: calendar),
                                    safeDailyBytes: 111_111_111,
                                    todayMobileBytes: 0)

        let facts = BriefFacts.make(kind: .daily, summary: summary, patterns: patterns, now: now, calendar: calendar)
        XCTAssertEqual(facts.kind, .daily)
        XCTAssertTrue(facts.prompt.contains("Today so far"))
        XCTAssertTrue(facts.prompt.contains("Safe mobile amount for each day left"))
        XCTAssertEqual(facts.fallbackHeadline, "Today at a glance")
        XCTAssertTrue(facts.fallbackSummary.contains("Today you used"))
        XCTAssertTrue(facts.fallbackSuggestion.contains("Aim for about"))
        XCTAssertTrue(facts.fallbackSuggestion.contains("a day"))
        // The daily brief keeps only its own facts: no weekly pattern line, no month line.
        XCTAssertFalse(facts.fallbackSummary.contains("On Tuesdays"))
        XCTAssertFalse(facts.fallbackSummary.contains("This month"))
        XCTAssertFalse(facts.prompt.contains("On Tuesdays"))
        XCTAssertFalse(facts.prompt.contains("Last 7 days"))
    }

    func testDailyFactsWithoutSummaryStillFallBack() {
        let now = testDate(2026, 12, 23, 10, calendar: calendar)
        let patterns = UsagePatterns.empty(now: now, calendar: calendar)
        let facts = BriefFacts.make(kind: .daily, summary: nil, patterns: patterns, now: now, calendar: calendar)
        XCTAssertFalse(facts.fallbackSummary.isEmpty)
        XCTAssertFalse(facts.fallbackSuggestion.isEmpty)
        XCTAssertFalse(facts.prompt.isEmpty)
    }

    func testWeeklyFactsFromDemoState() {
        let now = testDate(2026, 12, 23, 10, calendar: calendar)
        let state = DemoData.makeState(now: now, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)
        let summary = state.plan.flatMap { plan in
            state.current.map { UsageMath.summary(period: $0, plan: plan, now: now, calendar: calendar) }
        }
        let facts = BriefFacts.make(kind: .weekly, summary: summary, patterns: patterns, now: now, calendar: calendar)
        XCTAssertEqual(facts.kind, .weekly)
        XCTAssertTrue(facts.prompt.contains("Last 7 days"))
        XCTAssertEqual(facts.fallbackHeadline, "Your week in data")
        XCTAssertTrue(facts.fallbackSummary.contains("7 days"))
        XCTAssertFalse(facts.fallbackSuggestion.isEmpty)
        // The weekly report keeps the pattern and month lines, but not the daily cap aim.
        XCTAssertTrue(facts.fallbackSummary.contains("On Tuesdays"))
        XCTAssertTrue(facts.fallbackSummary.contains("This month"))
        XCTAssertFalse(facts.fallbackSuggestion.contains("Aim for about"))
    }

    func testDailyAndWeeklyFallbacksKeepTheirOwnFacts() {
        let now = testDate(2026, 12, 23, 10, calendar: calendar)
        let state = DemoData.makeState(now: now, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)
        let summary = state.plan.flatMap { plan in
            state.current.map { UsageMath.summary(period: $0, plan: plan, now: now, calendar: calendar) }
        }
        let daily = BriefFacts.make(kind: .daily, summary: summary, patterns: patterns, now: now, calendar: calendar)
        let weekly = BriefFacts.make(kind: .weekly, summary: summary, patterns: patterns, now: now, calendar: calendar)

        XCTAssertTrue(daily.fallbackSummary.contains("Today you used"))
        XCTAssertTrue(daily.fallbackSummary.contains("prediction for today"))
        XCTAssertFalse(daily.fallbackSummary.contains("Over the last 7 days"))
        XCTAssertFalse(daily.fallbackSummary.contains("On Tuesdays"))
        XCTAssertFalse(daily.fallbackSummary.contains("This month"))

        XCTAssertTrue(weekly.fallbackSummary.contains("Over the last 7 days"))
        XCTAssertTrue(weekly.fallbackSummary.contains("busiest day"))
        XCTAssertFalse(weekly.fallbackSummary.contains("Today you used"))
        XCTAssertFalse(weekly.fallbackSuggestion.contains("Aim for about"))
        XCTAssertNotEqual(daily.fallbackSuggestion, weekly.fallbackSuggestion)
    }

    func testNotificationTextsForNewAlerts() {
        let unusual = NotificationText.unusual(todayBytes: 2_000_000_000,
                                               usualBytes: 1_000_000_000,
                                               factor: 2)
        XCTAssertTrue(unusual.0.contains("Unusual"))
        XCTAssertTrue(unusual.1.contains("2×"))
        XCTAssertTrue(unusual.1.contains("usual"))

        let budget = NotificationText.dailyBudget(todayMobile: 1_200_000_000,
                                                  budgetBytes: 1_000_000_000)
        XCTAssertTrue(budget.0.contains("budget"))
        XCTAssertTrue(budget.1.contains("1.2"))
    }

    @MainActor
    func testWhatAISeesNoteIsPresent() {
        XCTAssertFalse(BriefService.whatAISees.isEmpty)
        XCTAssertFalse(AppleBrief.instructions.isEmpty)
        XCTAssertFalse(AppleBrief.status.detail.isEmpty)
    }
}
