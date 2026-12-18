import XCTest
@testable import GlassData

final class UsagePatternsTests: XCTestCase {
    private let calendar = testCalendar()
    private let gigabyte: UInt64 = 1_000_000_000

    func testEmptyStateIsSafe() {
        let now = testDate(2026, 12, 23, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: TrackerState(), now: now, calendar: calendar)
        XCTAssertEqual(patterns.weekdays.count, 7)
        XCTAssertEqual(patterns.hours.count, 24)
        XCTAssertEqual(patterns.daysWithData, 0)
        XCTAssertEqual(patterns.confidence, .learning)
        XCTAssertNil(patterns.today.predictedBytes)
        XCTAssertFalse(patterns.today.isUnusual)
        XCTAssertTrue(patterns.weekForecast.isEmpty)
    }

    func testWeekdayBaselineAndConfidence() {
        // Tuesdays: Dec 1, 8, 15 and 22 of 2026. Wednesdays: Dec 2 and 9.
        let days: [(Date, UInt64)] = [
            (testDate(2026, 12, 1, calendar: calendar), gigabyte),
            (testDate(2026, 12, 2, calendar: calendar), 500_000_000),
            (testDate(2026, 12, 8, calendar: calendar), gigabyte),
            (testDate(2026, 12, 9, calendar: calendar), 500_000_000),
            (testDate(2026, 12, 15, calendar: calendar), gigabyte),
            (testDate(2026, 12, 22, calendar: calendar), gigabyte)
        ]
        let now = testDate(2026, 12, 23, calendar: calendar)
        let state = makeTestState(days: days, now: now, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)

        let tuesday = patterns.weekdays[2]
        XCTAssertEqual(tuesday.weekday, 3)
        XCTAssertEqual(tuesday.sampleCount, 4)
        XCTAssertEqual(tuesday.confidence, .established)
        XCTAssertEqual(tuesday.meanUInt64, gigabyte)
        XCTAssertFalse(tuesday.isWeekend)

        let wednesday = patterns.weekdays[3]
        XCTAssertEqual(wednesday.sampleCount, 2)
        XCTAssertEqual(wednesday.confidence, .early)

        let monday = patterns.weekdays[1]
        XCTAssertEqual(monday.sampleCount, 0)
        XCTAssertEqual(monday.confidence, .learning)

        XCTAssertEqual(patterns.daysWithData, 6)
        XCTAssertEqual(patterns.confidence, .early)
        XCTAssertNotNil(patterns.weekdayAverage)
        XCTAssertNil(patterns.weekendAverage)
        XCTAssertTrue(patterns.leadingLines.contains { $0.contains("Tuesdays") })
    }

    func testPredictionUsesWeekdayBaseline() {
        // Four Tuesdays, then a Tuesday as today. No older baseline, so the trend is neutral.
        let days: [(Date, UInt64)] = [
            (testDate(2026, 12, 1, calendar: calendar), gigabyte),
            (testDate(2026, 12, 8, calendar: calendar), gigabyte),
            (testDate(2026, 12, 15, calendar: calendar), gigabyte),
            (testDate(2026, 12, 22, calendar: calendar), gigabyte)
        ]
        let now = testDate(2026, 12, 29, calendar: calendar)
        let state = makeTestState(days: days, now: now, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)

        XCTAssertEqual(patterns.today.weekdaySamples, 4)
        XCTAssertEqual(patterns.today.usualFullDayBytes, gigabyte)
        XCTAssertEqual(patterns.today.predictedBytes, gigabyte)
        XCTAssertEqual(patterns.weekForecast.count, 7)
        XCTAssertTrue(patterns.weekForecast.first?.basis.contains("Tuesday") ?? false)
        XCTAssertNotNil(patterns.monthForecastBytes)
    }

    func testUnusualByNowNeedsThreeDaysAndThreshold() {
        var hours: [(Date, UInt64)] = []
        let pastDays = [testDate(2026, 12, 20, calendar: calendar),
                        testDate(2026, 12, 21, calendar: calendar),
                        testDate(2026, 12, 22, calendar: calendar)]
        for day in pastDays {
            let start = calendar.startOfDay(for: day)
            for hour in 0...10 {
                if let date = calendar.date(byAdding: .hour, value: hour, to: start) {
                    hours.append((date, 100_000_000)) // 1.1 GB by 10:00
                }
            }
        }
        let now = testDate(2026, 12, 23, 10, calendar: calendar)
        let today = testDate(2026, 12, 23, calendar: calendar)
        let state = makeTestState(days: [(today, 2_500_000_000)],
                                  hours: hours,
                                  now: now,
                                  calendar: calendar)

        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar, unusualFactor: 2.0)
        XCTAssertEqual(patterns.hourDays, 3)
        XCTAssertEqual(patterns.today.usualByNowBytes, 1_100_000_000)
        XCTAssertEqual(patterns.today.factorByNow ?? 0, 2.5, accuracy: 0.3)
        XCTAssertEqual(patterns.today.unusualLevel, 2)
        XCTAssertTrue(patterns.today.isUnusual)

        let strict = UsagePatterns.analyze(state: state, now: now, calendar: calendar, unusualFactor: 3.0)
        XCTAssertFalse(strict.today.isUnusual)
        XCTAssertEqual(strict.today.unusualLevel, 2)
    }

    func testUnusualNeedsMoreBaselineDays() {
        var hours: [(Date, UInt64)] = []
        for day in [testDate(2026, 12, 21, calendar: calendar),
                    testDate(2026, 12, 22, calendar: calendar)] {
            let start = calendar.startOfDay(for: day)
            for hour in 0...10 {
                if let date = calendar.date(byAdding: .hour, value: hour, to: start) {
                    hours.append((date, 100_000_000))
                }
            }
        }
        let now = testDate(2026, 12, 23, 10, calendar: calendar)
        let state = makeTestState(days: [(testDate(2026, 12, 23, calendar: calendar), 5_000_000_000)],
                                  hours: hours,
                                  now: now,
                                  calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)
        XCTAssertEqual(patterns.hourDays, 2)
        XCTAssertNil(patterns.today.factorByNow)
        XCTAssertFalse(patterns.today.isUnusual)
    }

    func testUnusualDaysUseEarlierSameWeekdays() {
        // Fridays: Dec 4, 11 and 18 at 1 GB, then Dec 25 at 2.5 GB.
        let days: [(Date, UInt64)] = [
            (testDate(2026, 12, 4, calendar: calendar), gigabyte),
            (testDate(2026, 12, 11, calendar: calendar), gigabyte),
            (testDate(2026, 12, 18, calendar: calendar), gigabyte),
            (testDate(2026, 12, 25, calendar: calendar), 2_500_000_000)
        ]
        let now = testDate(2026, 12, 30, calendar: calendar)
        let state = makeTestState(days: days, now: now, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)

        XCTAssertEqual(patterns.unusualDays.count, 1)
        let day = patterns.unusualDays.first
        XCTAssertEqual(day?.bytes, 2_500_000_000)
        XCTAssertEqual(day?.usualBytes, gigabyte)
        XCTAssertEqual(day?.factor ?? 0, 2.5, accuracy: 0.01)
    }

    func testMonthInsightSaysStillLearningWithNoPastMonth() {
        let days: [(Date, UInt64)] = [
            (testDate(2026, 12, 1, calendar: calendar), gigabyte),
            (testDate(2026, 12, 2, calendar: calendar), gigabyte)
        ]
        let now = testDate(2026, 12, 3, calendar: calendar)
        let state = makeTestState(days: days, now: now, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)

        let month = patterns.currentMonth
        XCTAssertNotNil(month)
        XCTAssertEqual(month?.month, 12)
        XCTAssertEqual(month?.sampleCount, 0)
        XCTAssertEqual(month?.confidence, .learning)
        XCTAssertNil(month?.usualBytes)
        XCTAssertTrue(month?.summary.contains("still learning") ?? false)
    }

    func testCurrentMonthComparisonFromPastSameMonth() {
        // Five December days in 2025, then two December days in 2026 at double the amount.
        var days: [(Date, UInt64)] = []
        for day in 1...5 {
            days.append((testDate(2025, 12, day, calendar: calendar), gigabyte))
        }
        for day in 1...2 {
            days.append((testDate(2026, 12, day, calendar: calendar), 2 * gigabyte))
        }
        let now = testDate(2026, 12, 3, calendar: calendar)
        let state = makeTestState(days: days, now: now, calendar: calendar)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)

        let month = patterns.currentMonth
        XCTAssertEqual(month?.sampleCount, 5)
        XCTAssertEqual(month?.usualBytes, gigabyte)
        XCTAssertEqual(month?.currentAverageBytes, 2 * gigabyte)
        XCTAssertEqual(month?.changeVsUsual ?? 0, 1.0, accuracy: 0.001)
        XCTAssertTrue(month?.summary.contains("higher") ?? false)
        XCTAssertEqual(month?.confidence, .established)
    }
}
