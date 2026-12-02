import XCTest
@testable import AIQuotaBar

final class QuotaConsumptionForecastTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_700_000_000)

    func testFlatLatestIntervalProducesNoImmediateForecast() {
        let samples = [sample(minutes: 0, remaining: 80),
                       sample(minutes: 10, remaining: 80)]

        XCTAssertTrue(forecasts(samples, limit: 1).isEmpty)
    }

    func testOlderConsumptionStillProducesLongerLookbackForecast() throws {
        let samples = [sample(minutes: 0, remaining: 100),
                       sample(minutes: 10, remaining: 80),
                       sample(minutes: 20, remaining: 80)]

        let result = forecasts(samples, limit: 2)
        let forecast = try XCTUnwrap(result.first)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(forecast.lookbackIntervals, 2)
        XCTAssertEqual(forecast.startsAt, samples.last?.timestamp)
        XCTAssertEqual(
            forecast.exhaustsAt.timeIntervalSince(forecast.startsAt),
            4_800,
            accuracy: 0.001)
    }

    func testMultipleLookbacksProduceDifferentForecastSpeeds() {
        let samples = [sample(minutes: 0, remaining: 100),
                       sample(minutes: 10, remaining: 90),
                       sample(minutes: 20, remaining: 60)]

        let result = forecasts(samples, limit: 5)
        XCTAssertEqual(result.map(\.lookbackIntervals), [1, 2])
        XCTAssertGreaterThan(
            result[0].consumptionPerSecond,
            result[1].consumptionPerSecond)
    }

    func testIncreaseStopsForecastBeforeEarlierCycle() {
        let samples = [sample(minutes: 0, remaining: 40),
                       sample(minutes: 10, remaining: 100),
                       sample(minutes: 20, remaining: 80)]

        let result = forecasts(samples, limit: 5)
        XCTAssertEqual(result.map(\.lookbackIntervals), [1])
    }

    func testLookbackIsClampedToFiveIntervals() {
        let samples = (0...7).map {
            sample(minutes: $0 * 10, remaining: 100 - $0 * $0)
        }

        XCTAssertTrue(forecasts(samples, limit: 99).allSatisfy {
            $0.lookbackIntervals <= 5
        })
    }

    func testOldSampleGapStopsForecastFromReachingStalePoints() {
        let samples = [sample(minutes: 0, remaining: 100),
                       sample(minutes: 60, remaining: 80),
                       sample(minutes: 61, remaining: 70)]

        let result = QuotaConsumptionForecaster.forecasts(
            samples: samples,
            isPercentMode: true,
            maximumLookbackIntervals: 5,
            maximumSampleGap: 180)

        XCTAssertEqual(result.map(\.lookbackIntervals), [1])
    }

    func testForecastSegmentClipsAtWindowEndWhenQuotaSurvivesReset() throws {
        let forecast = QuotaConsumptionForecast(
            lookbackIntervals: 1,
            consumptionPerSecond: 1,
            startsAt: base,
            startingRemaining: 100,
            exhaustsAt: base.addingTimeInterval(100))

        let segment = try XCTUnwrap(
            QuotaForecastSegment(forecast: forecast, windowEnd: base.addingTimeInterval(40)))

        XCTAssertEqual(segment.endDate, base.addingTimeInterval(40))
        XCTAssertEqual(segment.remainingAtEnd, 60, accuracy: 0.001)
        XCTAssertFalse(segment.exhaustsInWindow)
    }

    func testForecastSegmentMarksExhaustionAtWindowBoundary() throws {
        let forecast = QuotaConsumptionForecast(
            lookbackIntervals: 1,
            consumptionPerSecond: 2,
            startsAt: base,
            startingRemaining: 80,
            exhaustsAt: base.addingTimeInterval(40))

        let segment = try XCTUnwrap(
            QuotaForecastSegment(forecast: forecast, windowEnd: base.addingTimeInterval(40)))

        XCTAssertEqual(segment.endDate, forecast.exhaustsAt)
        XCTAssertEqual(segment.remainingAtEnd, 0, accuracy: 0.001)
        XCTAssertTrue(segment.exhaustsInWindow)
    }

    func testForecastSegmentRejectsSameTimeDepletionOrReset() {
        let forecast = QuotaConsumptionForecast(
            lookbackIntervals: 1,
            consumptionPerSecond: 1,
            startsAt: base,
            startingRemaining: 0,
            exhaustsAt: base)

        XCTAssertNil(QuotaForecastSegment(forecast: forecast, windowEnd: base.addingTimeInterval(1)))
    }

    func testForecastHitTestChoosesNearestLineAndPreservesTies() {
        let segments = [
            (start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0)),
            (start: CGPoint(x: 0, y: 10), end: CGPoint(x: 100, y: 10)),
            (start: CGPoint(x: 50, y: -10), end: CGPoint(x: 50, y: 10))
        ]

        XCTAssertEqual(
            QuotaForecastSegment.hitTest(
                CGPoint(x: 20, y: 8), segments: segments, tolerance: 3),
            1)
        XCTAssertEqual(
            QuotaForecastSegment.hitTest(
                CGPoint(x: 50, y: 0), segments: segments, tolerance: 0),
            0)
        XCTAssertNil(
            QuotaForecastSegment.hitTest(
                CGPoint(x: 20, y: 20), segments: segments, tolerance: 2))
    }

    func testForecastHitTestIncludesSegmentEndpoints() {
        let segments = [
            (start: CGPoint(x: 4, y: 4), end: CGPoint(x: 10, y: 10))
        ]

        XCTAssertEqual(
            QuotaForecastSegment.hitTest(
                CGPoint(x: 3, y: 4), segments: segments, tolerance: 1),
            0)
        XCTAssertNil(
            QuotaForecastSegment.hitTest(
                CGPoint(x: 2.9, y: 4), segments: segments, tolerance: 1))
    }

    private func sample(minutes: Int, remaining: Int) -> ModelQuotaSample {
        ModelQuotaSample(
            timestamp: base.addingTimeInterval(Double(minutes * 60)),
            remaining: remaining,
            percent: remaining)
    }

    private func forecasts(
        _ samples: [ModelQuotaSample],
        limit: Int
    ) -> [QuotaConsumptionForecast] {
        QuotaConsumptionForecaster.forecasts(
            samples: samples,
            isPercentMode: true,
            maximumLookbackIntervals: limit)
    }
}
