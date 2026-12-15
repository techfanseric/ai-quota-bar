import Foundation

/// The gateway has already applied model restrictions and caps to the latest
/// route's order. Never add accounts from the quota report to this candidate set.
struct MagpieRingForecast: Equatable, Sendable {
    private static let freshness: Range<TimeInterval> = -60..<(30 * 60)
    let observedAt: Date
    let candidates: Set<String>

    init?(route: MagpieModelActivityDetector.Trace.Route) {
        guard let raw = route.time,
              let date = (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(raw))
                ?? (try? Date.ISO8601FormatStyle().parse(raw)) else { return nil }
        let seats = route.order.filter { $0.provider == "codex" && $0.kind == "account" }
        guard seats.first?.routing == "codex-pace/surplus",
              seats.allSatisfy({ $0.routing == "codex-pace/surplus" }) else { return nil }
        let candidates = seats.compactMap { seat -> String? in
            guard seat.rest == nil, seat.barred != true, seat.held != true,
                  (seat.capped ?? 0) == 0, seat.known == true,
                  let key = seat.who?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                  !key.isEmpty else { return nil }
            return key
        }
        guard !candidates.isEmpty else { return nil }
        self.observedAt = date
        self.candidates = Set(candidates)
    }

    func isFresh(at now: Date) -> Bool {
        Self.freshness.contains(now.timeIntervalSince(observedAt))
    }

    func preferred(in accounts: [String: [ModelUsageData]], now: Date) -> Set<String> {
        guard isFresh(at: now) else { return [] }
        let week: TimeInterval = 7 * 24 * 3600
        var scores: [String: Int] = [:]
        for key in candidates {
            guard let rows = accounts[key],
                  let weekly = rows.first(where: { $0.modelName == "Weekly" }),
                  let reset = weekly.endTime,
                  let sampled = weekly.sampledAt,
                  Self.freshness.contains(now.timeIntervalSince(sampled))
            else { return [] }
            if rows.contains(where: { $0.currentIntervalPercentageRemaining <= 0 }) { continue }
            let seconds = reset.timeIntervalSince(now)
            guard seconds > 0, seconds <= week + 60 else { return [] }
            // JS -Math.round(used - elapsed), including its half-point tie rule.
            let used = 100 - weekly.currentIntervalPercentageRemaining
            let elapsed = 100 * (1 - seconds / week)
            scores[key] = -Int(floor(used - elapsed + 0.5))
        }
        // Weighted tie-break counters live inside the middleware process.
        guard let best = scores.values.max() else { return [] }
        return Set(scores.compactMap { $0.value == best ? $0.key : nil })
    }
}
