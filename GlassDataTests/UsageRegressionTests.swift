import XCTest
@testable import GlassData

final class UsageRegressionTests: XCTestCase {
    private let calendar = testCalendar()

    func testSummaryForecastAndSafeDaily() {
        let start = testDate(2026, 12, 1, 0, calendar: calendar)
        let end = testDate(2027, 1, 1, 0, calendar: calendar)
        let now = testDate(2026, 12, 11, 0, calendar: calendar) // day 11 of 31
        var period = UsagePeriod(start: start, end: end)
        period.mobileBytes = 5_000_000_000
        period.wifiBytes = 1_000_000_000
        period.dayUsage = [
            DayUsage(date: testDate(2026, 12, 1, 0, calendar: calendar), mobileBytes: 2_000_000_000),
            DayUsage(date: testDate(2026, 12, 10, 0, calendar: calendar), mobileBytes: 2_000_000_000),
            DayUsage(date: testDate(2026, 12, 11, 0, calendar: calendar), mobileBytes: 1_000_000_000)
        ]
        let plan = Plan(cycle: .monthly, capGigabytes: 10, renewalDay: 1, fixedDayCount: 30, startDate: start)
        let summary = UsageMath.summary(period: period, plan: plan, now: now, calendar: calendar)

        XCTAssertEqual(summary.mobileBytes, 5_000_000_000)
        XCTAssertEqual(summary.wifiBytes, 1_000_000_000)
        XCTAssertEqual(summary.capBytes, 10_000_000_000)
        XCTAssertEqual(summary.daysLeft, 21)
        XCTAssertEqual(summary.remainingBytes, 5_000_000_000)
        XCTAssertEqual(summary.fractionUsed ?? 0, 0.5, accuracy: 0.001)
        XCTAssertGreaterThan(summary.projectedMobileBytes, 5_000_000_000)
        XCTAssertEqual(summary.todayMobileBytes, 1_000_000_000)
        XCTAssertEqual(summary.safeDailyBytes, 5_000_000_000 / 21)
        XCTAssertFalse(summary.isOverCap)
    }

    func testSummaryOverCap() {
        let start = testDate(2026, 12, 1, 0, calendar: calendar)
        let end = testDate(2027, 1, 1, 0, calendar: calendar)
        let now = testDate(2026, 12, 20, 0, calendar: calendar)
        var period = UsagePeriod(start: start, end: end)
        period.mobileBytes = 11_000_000_000
        let plan = Plan(cycle: .monthly, capGigabytes: 10, renewalDay: 1, fixedDayCount: 30, startDate: start)
        let summary = UsageMath.summary(period: period, plan: plan, now: now, calendar: calendar)
        XCTAssertTrue(summary.isOverCap)
        XCTAssertEqual(summary.remainingBytes, 0)
        XCTAssertEqual(summary.fractionUsed ?? 0, 1, accuracy: 0.001)
        XCTAssertEqual(summary.dailyRate, Double(11_000_000_000) / 19, accuracy: 1)
    }

    func testUsageEngineKeepsThirtyFiveDaysOfHours() {
        let now = testDate(2026, 12, 23, 12, calendar: calendar)
        let startDate = calendar.date(byAdding: .day, value: -10, to: now) ?? now
        let plan = Plan(cycle: .fixedDays, capGigabytes: 50, renewalDay: 1, fixedDayCount: 30, startDate: startDate)
        let window = PeriodCalculator.window(for: plan, at: now, calendar: calendar)
        var state = TrackerState(plan: plan, current: UsagePeriod(start: window.start, end: window.end))
        let oldHour = now.addingTimeInterval(-40 * 86_400)
        let keptHour = now.addingTimeInterval(-34 * 86_400)
        state.hours = [HourSample(hour: oldHour, mobile: 10, wifi: 0),
                       HourSample(hour: keptHour, mobile: 20, wifi: 0)]
        let sampler = SamplerSample(at: now,
                                    previous: now.addingTimeInterval(-1),
                                    accepted: true,
                                    mobileReceived: 500,
                                    mobileSent: 500,
                                    wifiReceived: 0,
                                    wifiSent: 0,
                                    interfacesSeen: ["pdp_ip0"])
        let outcome = UsageEngine.sample(state: &state, sampler: sampler, at: now, calendar: calendar)

        XCTAssertEqual(outcome.addedMobile, 1_000)
        XCTAssertFalse(state.hours.contains { $0.hour == oldHour })
        XCTAssertTrue(state.hours.contains { $0.hour == keptHour })
        XCTAssertTrue(state.hours.count <= 1_000)
        XCTAssertEqual(state.current?.mobileBytes, 1_000)
        XCTAssertEqual(state.lifetimeMobile, 1_000)
        XCTAssertEqual(state.current?.dayUsage.count, 1)
    }

    func testDemoStateBuildsUsablePatterns() {
        let now = testDate(2026, 12, 23, 10, calendar: calendar)
        let state = DemoData.makeState(now: now, calendar: calendar)
        XCTAssertTrue(state.isOnboardingComplete)
        XCTAssertNotNil(state.plan)
        XCTAssertNotNil(state.current)
        XCTAssertGreaterThanOrEqual(state.history.count, 12)
        XCTAssertEqual(state.hours.isEmpty, false)
        let patterns = UsagePatterns.analyze(state: state, now: now, calendar: calendar)
        XCTAssertGreaterThanOrEqual(patterns.daysWithData, 30)
        XCTAssertEqual(patterns.confidence, .established)
        XCTAssertGreaterThanOrEqual(patterns.hourDays, 30)
        XCTAssertNotNil(patterns.today.predictedBytes)
        XCTAssertFalse(patterns.unusualDays.isEmpty)
        XCTAssertFalse(patterns.weekForecast.isEmpty)
        XCTAssertNotNil(patterns.monthForecastBytes)
    }

    func testLaunchOptionsReadScreenshotArguments() {
        // No arguments are passed in the test host, so the defaults must be safe.
        XCTAssertFalse(LaunchOptions.initialTabIndex < 0)
        XCTAssertTrue((0...4).contains(LaunchOptions.initialTabIndex))
    }
}
