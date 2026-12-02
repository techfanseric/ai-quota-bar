import Foundation
import CoreGraphics

struct QuotaConsumptionForecast: Equatable {
    let lookbackIntervals: Int
    let consumptionPerSecond: Double
    let startsAt: Date
    let startingRemaining: Double
    let exhaustsAt: Date
}

/// A forecast clipped to the portion of the current quota window visible in the chart.
///
/// The chart uses this value for both drawing and hit testing so that a forecast
/// which continues past the reset boundary still has a single, consistent endpoint.
struct QuotaForecastSegment: Equatable {
    let forecast: QuotaConsumptionForecast
    let endDate: Date
    let remainingAtEnd: Double
    let exhaustsInWindow: Bool

    init?(forecast: QuotaConsumptionForecast, windowEnd: Date) {
        guard windowEnd > forecast.startsAt,
              forecast.exhaustsAt > forecast.startsAt,
              forecast.consumptionPerSecond.isFinite,
              forecast.consumptionPerSecond > 0,
              forecast.startingRemaining.isFinite,
              forecast.startingRemaining > 0 else {
            return nil
        }

        self.forecast = forecast
        self.endDate = min(forecast.exhaustsAt, windowEnd)
        self.remainingAtEnd = max(
            0,
            forecast.startingRemaining
                - forecast.consumptionPerSecond * endDate.timeIntervalSince(forecast.startsAt))
        self.exhaustsInWindow = forecast.exhaustsAt <= windowEnd
    }

    /// Returns the closest segment within `tolerance` points of `location`.
    ///
    /// The input order is preserved for equal-distance segments, which keeps
    /// hover selection stable when multiple forecast lines overlap.
    static func hitTest(
        _ location: CGPoint,
        segments: [(start: CGPoint, end: CGPoint)],
        tolerance: CGFloat
    ) -> Int? {
        guard tolerance.isFinite, tolerance >= 0 else { return nil }

        let toleranceSquared = tolerance * tolerance
        var closestIndex: Int?
        var closestDistanceSquared = toleranceSquared

        for (index, segment) in segments.enumerated() {
            let distanceSquared = squaredDistance(
                from: location,
                to: segment.start,
                and: segment.end)
            guard distanceSquared <= toleranceSquared else { continue }
            if closestIndex == nil || distanceSquared < closestDistanceSquared {
                closestIndex = index
                closestDistanceSquared = distanceSquared
            }
        }

        return closestIndex
    }

    private static func squaredDistance(
        from point: CGPoint,
        to start: CGPoint,
        and end: CGPoint
    ) -> CGFloat {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else {
            let x = point.x - start.x
            let y = point.y - start.y
            return x * x + y * y
        }

        let projection = ((point.x - start.x) * dx + (point.y - start.y) * dy) / lengthSquared
        let t = min(max(projection, 0), 1)
        let closestX = start.x + t * dx
        let closestY = start.y + t * dy
        let x = point.x - closestX
        let y = point.y - closestY
        return x * x + y * y
    }
}

enum QuotaConsumptionForecaster {
    static func forecasts(
        samples: [ModelQuotaSample],
        isPercentMode: Bool,
        maximumLookbackIntervals: Int,
        maximumSampleGap: TimeInterval? = nil
    ) -> [QuotaConsumptionForecast] {
        let limit = min(max(maximumLookbackIntervals, 1), 5)
        let sorted = samples
            .compactMap { sample -> (date: Date, remaining: Double)? in
                let remaining: Double
                if isPercentMode {
                    guard let percent = sample.percent else { return nil }
                    remaining = Double(percent)
                } else {
                    remaining = Double(sample.remaining)
                }
                guard remaining.isFinite, remaining >= 0 else { return nil }
                return (sample.timestamp, remaining)
            }
            .sorted { $0.date < $1.date }

        let recent = Array(sorted.suffix(limit + 1))
        guard recent.count >= 2,
              let latest = recent.last,
              latest.remaining > 0 else {
            return []
        }

        var result: [QuotaConsumptionForecast] = []
        let maximumAvailable = recent.count - 1

        for lookback in 1...maximumAvailable {
            let older = recent[recent.count - 1 - lookback]
            let newer = recent[recent.count - lookback]

            if let maximumSampleGap,
               newer.date.timeIntervalSince(older.date) > maximumSampleGap {
                break
            }

            // An increase marks a refill, reset, or correction. Never project
            // through it into an earlier consumption run.
            if newer.remaining > older.remaining {
                break
            }

            let elapsed = latest.date.timeIntervalSince(older.date)
            let consumed = older.remaining - latest.remaining
            guard elapsed > 0, consumed > 0 else { continue }

            let rate = consumed / elapsed
            guard rate.isFinite, rate > 0 else { continue }

            // Several lookbacks can describe effectively the same slope. A
            // single line is clearer than repeatedly darkening that path.
            let isDuplicate = result.contains { existing in
                abs(existing.consumptionPerSecond - rate)
                    / max(existing.consumptionPerSecond, rate) < 0.01
            }
            guard !isDuplicate else { continue }

            result.append(QuotaConsumptionForecast(
                lookbackIntervals: lookback,
                consumptionPerSecond: rate,
                startsAt: latest.date,
                startingRemaining: latest.remaining,
                exhaustsAt: latest.date.addingTimeInterval(
                    latest.remaining / rate)))
        }

        return result
    }

    static func maximumSampleGap(refreshInterval: Int) -> TimeInterval {
        max(Double(refreshInterval) * 3, 180)
    }
}
