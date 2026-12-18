import XCTest
@testable import GlassData

final class NotificationSettingsTests: XCTestCase {
    private let calendar = testCalendar()

    func testNewFieldsDecodeToDefaults() throws {
        let data = try XCTUnwrap("{}".data(using: .utf8))
        let settings = try JSONDecoder().decode(NotificationSettings.self, from: data)
        XCTAssertTrue(settings.isEnabled)
        XCTAssertTrue(settings.limitEnabled)
        XCTAssertTrue(settings.unusualEnabled)
        XCTAssertEqual(settings.unusualFactor, 2)
        XCTAssertFalse(settings.dailyBudgetEnabled)
        XCTAssertEqual(settings.dailyBudgetMegabytes, 1_000)
    }

    func testNormalizedClampsNewFields() {
        var settings = NotificationSettings()
        settings.unusualFactor = 9
        settings.dailyBudgetMegabytes = 1
        let high = settings.normalized
        XCTAssertEqual(high.unusualFactor, 3)
        XCTAssertEqual(high.dailyBudgetMegabytes, 50)

        settings.unusualFactor = 0.1
        settings.dailyBudgetMegabytes = 999_999
        let low = settings.normalized
        XCTAssertEqual(low.unusualFactor, 1.5)
        XCTAssertEqual(low.dailyBudgetMegabytes, 100_000)
    }

    func testQuietHoursAcrossMidnight() {
        var settings = NotificationSettings()
        settings.quietEnabled = true
        settings.quietStartHour = 22
        settings.quietStartMinute = 0
        settings.quietEndHour = 7
        settings.quietEndMinute = 0

        let late = testDate(2026, 12, 18, 23, calendar: calendar)
        let early = testDate(2026, 12, 18, 6, calendar: calendar)
        let morning = testDate(2026, 12, 18, 7, calendar: calendar)
        let noon = testDate(2026, 12, 18, 12, calendar: calendar)

        XCTAssertTrue(settings.isQuiet(late, calendar: calendar))
        XCTAssertTrue(settings.isQuiet(early, calendar: calendar))
        XCTAssertFalse(settings.isQuiet(morning, calendar: calendar))
        XCTAssertFalse(settings.isQuiet(noon, calendar: calendar))

        let end = settings.quietEnd(after: late, calendar: calendar)
        XCTAssertEqual(end, testDate(2026, 12, 19, 7, calendar: calendar))
    }

    func testMarkFiredDedupesAndPrunesOldEntries() {
        var settings = NotificationSettings()
        let now = testDate(2026, 12, 18, calendar: calendar)
        settings.markFired("unusual.20261218", at: now)
        XCTAssertTrue(settings.hasFired("unusual.20261218"))

        let later = now.addingTimeInterval(70 * 86_400)
        settings.markFired("unusual.20261219", at: later)
        XCTAssertFalse(settings.hasFired("unusual.20261218"))
        XCTAssertTrue(settings.hasFired("unusual.20261219"))
    }

    func testOldTrackerStateLoadsWithNewDefaults() throws {
        let json = """
        {"isOnboardingComplete":true,"plan":null}
        """
        let data = try XCTUnwrap(json.data(using: .utf8))
        let state = try JSONDecoder().decode(TrackerState.self, from: data)
        XCTAssertTrue(state.isOnboardingComplete)
        XCTAssertTrue(state.aiEnabled)
        XCTAssertTrue(state.notifications.unusualEnabled)
        XCTAssertEqual(state.notifications.unusualFactor, 2)
        XCTAssertFalse(state.notifications.dailyBudgetEnabled)
        XCTAssertNil(state.plan)
        XCTAssertTrue(state.hours.isEmpty)
    }

    func testWidgetSnapshotDecodesOldAndNewShape() throws {
        let old = """
        {"hasPlan":true,"capBytes":30000000000,"mobileBytes":12000000000,"wifiBytes":4800000000,"daysLeft":9,"periodEnd":0,"dailyRateBytes":1000,"updatedAt":0}
        """
        let oldData = try XCTUnwrap(old.data(using: .utf8))
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: oldData)
        XCTAssertTrue(decoded.hasPlan)
        XCTAssertNil(decoded.todayBytes)
        XCTAssertNil(decoded.todayUsualBytes)
        XCTAssertNil(decoded.insightLine)

        let new = WidgetSnapshot(hasPlan: true,
                                 capBytes: 30_000_000_000,
                                 mobileBytes: 1_000,
                                 wifiBytes: 0,
                                 daysLeft: 4,
                                 periodEnd: Date(timeIntervalSince1970: 0),
                                 dailyRateBytes: 100,
                                 updatedAt: Date(timeIntervalSince1970: 0),
                                 todayBytes: 500,
                                 todayUsualBytes: 400,
                                 todayPredictedBytes: 450,
                                 insightLine: "Running above your usual pace")
        let round = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(new))
        XCTAssertEqual(round.todayBytes, 500)
        XCTAssertEqual(round.todayUsualBytes, 400)
        XCTAssertEqual(round.todayPredictedBytes, 450)
        XCTAssertEqual(round.insightLine, "Running above your usual pace")
    }
}
