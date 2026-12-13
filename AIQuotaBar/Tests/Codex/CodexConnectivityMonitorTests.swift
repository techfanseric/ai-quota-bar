import XCTest
@testable import AIQuotaBar

final class CodexConnectivityMonitorTests: XCTestCase {
    func testEitherOpenAIHostKeepsConnectivityReachable() async {
        let reachableHosts = Set(["openai.com"])
        let checker = CodexConnectivityChecker { url in
            reachableHosts.contains(url.host ?? "")
        }

        let state = await checker.check()

        XCTAssertEqual(state, .reachable)
    }

    func testBothOpenAIHostsMustFailBeforeConnectivityIsUnreachable() async {
        let checker = CodexConnectivityChecker { _ in false }

        let state = await checker.check()

        XCTAssertEqual(state, .unreachable)
    }

    @MainActor
    func testLatestRouteWinsEvenWhenCancelledProbeReturnsFailure() async throws {
        let started = expectation(description: "Both old route requests started")
        started.expectedFulfillmentCount = CodexConnectivityChecker.endpoints.count
        let probe = SwitchingProbe(started: started)
        let monitor = CodexConnectivityMonitor(
            checker: CodexConnectivityChecker { _ in await probe.check() },
            delayProvider: { 3600 })
        monitor.start()
        defer { monitor.stop() }
        let old = try XCTUnwrap(monitor.recheckNow())
        await fulfillment(of: [started], timeout: 2)
        await probe.switchRoute()
        let latest = try XCTUnwrap(monitor.recheckNow())
        let result = await latest.value
        let superseded = await old.value
        XCTAssertEqual(result, .reachable)
        XCTAssertEqual(superseded, .unknown)
        XCTAssertEqual(monitor.state, .reachable)
        XCTAssertEqual(monitor.checkSequence, 1)
    }

    @MainActor
    func testRouteChangeDoesNotRestartPausedMonitoring() {
        let monitor = CodexConnectivityMonitor(checker: CodexConnectivityChecker { _ in true })
        monitor.start()
        monitor.stop()
        XCTAssertNil(monitor.recheckNow())
        XCTAssertEqual(monitor.checkSequence, 0)
    }

    func testJitterMapsRandomUnitIntoEightToTwelveSeconds() {
        XCTAssertEqual(CodexConnectivityMonitor.jitteredInterval(unitRandom: -1), 8)
        XCTAssertEqual(CodexConnectivityMonitor.jitteredInterval(unitRandom: 0), 8)
        XCTAssertEqual(CodexConnectivityMonitor.jitteredInterval(unitRandom: 0.5), 10)
        XCTAssertEqual(CodexConnectivityMonitor.jitteredInterval(unitRandom: 1), 12)
        XCTAssertEqual(CodexConnectivityMonitor.jitteredInterval(unitRandom: 2), 12)
    }
}

private actor SwitchingProbe {
    let started: XCTestExpectation
    var switched = false

    init(started: XCTestExpectation) {
        self.started = started
    }

    func switchRoute() {
        switched = true
    }

    func check() async -> Bool {
        if switched { return true }
        started.fulfill()
        try? await Task.sleep(for: .seconds(3))
        return false
    }
}
