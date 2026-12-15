import AppKit
import XCTest
@testable import AIQuotaBar

@MainActor
final class CodexSleepProtectionCoordinatorTests: XCTestCase {
    func testActiveTurnAcquiresAndStopReleasesAssertions() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()

        fixture.coordinator.receive(event(.userPromptSubmit))
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.assertions.acquireCalls.last, .init(true, true))
        XCTAssertEqual(fixture.coordinator.protectionStatus, .active)
        XCTAssertTrue(
            fixture.coordinator.keepDisplayAwakeEffective)
        XCTAssertTrue(
            fixture.coordinator.preventScreenSaverEffective)

        fixture.coordinator.receive(event(.stop))
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.coordinator.protectionStatus, .idle)
        XCTAssertFalse(
            fixture.coordinator.keepDisplayAwakeEffective)
        XCTAssertFalse(
            fixture.coordinator.preventScreenSaverEffective)
    }

    func testApplicationStopAlwaysReleasesAssertions() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))

        fixture.coordinator.stop()

        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        XCTAssertGreaterThanOrEqual(fixture.assertions.releaseCount, 1)
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
    }

    func testRepeatedActivityKeepsOneAssertionThroughTheTurnAndGrace() throws {
        let fixture = try makeFixture(turnEndGracePeriod: 60)
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))
        fixture.coordinator.receive(event(.postToolUse))
        fixture.coordinator.receiveLocalSnapshot(.empty)
        XCTAssertEqual(fixture.assertions.acquireCalls.count, 1)
        fixture.coordinator.receive(event(.stop))
        let callsDuringGrace = fixture.assertions.acquireCalls.count
        fixture.coordinator.receiveLocalSnapshot(.empty)

        XCTAssertTrue(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.assertions.acquireCalls.count, callsDuringGrace)
    }

    func testManualSessionLockStopsDisplayProtectionButKeepsSystemAwake() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))

        fixture.workspaceCenter.post(
            name: NSWorkspace.sessionDidResignActiveNotification,
            object: nil
        )
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))

        XCTAssertTrue(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.assertions.acquireCalls.last, .init(false, false))
        XCTAssertFalse(
            fixture.coordinator.keepDisplayAwakeEffective)
        XCTAssertFalse(
            fixture.coordinator.preventScreenSaverEffective)
    }

    func testDisablingFeatureImmediatelyReleasesAssertions() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))

        fixture.coordinator.isEnabled = false

        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.coordinator.protectionStatus, .idle)
        XCTAssertFalse(
            fixture.coordinator.keepDisplayAwakeEffective)
        XCTAssertFalse(
            fixture.coordinator.preventScreenSaverEffective)
    }

    func testActivityCountRemainsAuthoritativeWhenProtectionIsOff()
        throws
    {
        let fixture = try makeFixture()
        fixture.coordinator.start()
        fixture.coordinator.isEnabled = false

        fixture.coordinator.receiveLocalSnapshot(
            CodexLocalActivitySnapshot(
                activeSessionIDs: ["thread-1"],
                lastEventAt: Date()))

        XCTAssertEqual(fixture.coordinator.activeTurnCount, 1)
        XCTAssertEqual(fixture.coordinator.protectionStatus, .idle)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        XCTAssertFalse(
            fixture.coordinator.keepDisplayAwakeEffective)
        XCTAssertFalse(
            fixture.coordinator.preventScreenSaverEffective)
    }

    func testLocalSnapshotProtectsTasksWithoutHookEvents() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()

        fixture.coordinator.receiveLocalSnapshot(
            CodexLocalActivitySnapshot(
                activeSessionIDs: ["thread-1", "thread-2"],
                lastEventAt: Date()
            )
        )

        XCTAssertTrue(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 2)
        XCTAssertEqual(fixture.coordinator.protectionStatus, .active)

        fixture.coordinator.receiveLocalSnapshot(.empty)

        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
        XCTAssertEqual(fixture.coordinator.protectionStatus, .idle)
    }

    func testKimiOnlyProtectionIgnoresCodexAndProtectsKimiTurns() throws {
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders([.kimi])
        fixture.coordinator.start()

        fixture.coordinator.receive(event(.userPromptSubmit))
        fixture.coordinator.receiveLocalSnapshot(
            CodexLocalActivitySnapshot(
                activeSessionIDs: ["codex-session"],
                lastEventAt: Date()))
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(
            fixture.coordinator.hookInstallationStatus,
            .notChecked)

        fixture.coordinator.receiveKimiSnapshot(
            KimiLocalActivitySnapshot(
                activeSessionIDs: ["kimi:session"],
                lastEventAt: Date()))
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 1)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .kimi), 1)
        XCTAssertEqual(fixture.coordinator.activeProviders, [.kimi])
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)

        fixture.coordinator.receiveKimiSnapshot(.empty)
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
    }

    func testCombinedProtectionReleasesOnlyAfterBothProvidersFinish() throws {
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders([.codex, .kimi])
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))
        fixture.coordinator.receiveKimiSnapshot(
            KimiLocalActivitySnapshot(
                activeSessionIDs: ["kimi:session"],
                lastEventAt: Date()))

        XCTAssertEqual(fixture.coordinator.activeTurnCount, 2)
        XCTAssertEqual(fixture.coordinator.activeProviders, [.codex, .kimi])
        fixture.coordinator.receive(event(.stop))
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 1)
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)

        fixture.coordinator.receiveKimiSnapshot(.empty)
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
    }

    func testMobileActivitySummaryDeduplicatesHookAndLocalSessions()
        throws
    {
        let now = Date(timeIntervalSince1970: 10_000)
        let fixture = try makeFixture(nowProvider: { now })
        fixture.coordinator.start()
        fixture.coordinator.receive(event(
            .userPromptSubmit,
            sessionID: "shared-session",
            turnID: "turn",
            date: now.addingTimeInterval(-20)))
        fixture.coordinator.receiveLocalSnapshot(
            CodexLocalActivitySnapshot(
                activeSessionIDs: ["shared-session", "local-session"],
                lastEventAt: now.addingTimeInterval(-5)))

        let summary = fixture.coordinator.mobileActivitySummary(now: now)

        XCTAssertEqual(summary.state, .working)
        XCTAssertEqual(summary.activeTaskCount, 2)
        XCTAssertNil(
            summary.oldestStartedAt,
            "A local-only session has no reliable task start time.")
        XCTAssertNil(summary.elapsedSeconds)
    }

    func testMobileActivitySummaryBecomesStaleAndZeroClearsActiveMetadata()
        throws
    {
        let start = Date(timeIntervalSince1970: 20_000)
        let fixture = try makeFixture(nowProvider: { start })
        fixture.coordinator.start()
        fixture.coordinator.receive(event(
            .userPromptSubmit,
            sessionID: "sensitive-session",
            turnID: "sensitive-turn",
            date: start))

        let working = fixture.coordinator.mobileActivitySummary(
            now: start.addingTimeInterval(90))
        XCTAssertEqual(working.state, .working)
        XCTAssertEqual(working.oldestStartedAt, start)
        XCTAssertEqual(working.elapsedSeconds, 90)

        let staleNow = start.addingTimeInterval(
            CodexSleepProtectionCoordinator
                .mobileActivityFreshnessWindow + 1)
        let stale = fixture.coordinator.mobileActivitySummary(now: staleNow)
        XCTAssertEqual(stale.state, .stale)
        XCTAssertEqual(stale.activeTaskCount, 1)
        XCTAssertNil(stale.oldestStartedAt)
        XCTAssertNil(stale.elapsedSeconds)
        XCTAssertTrue(stale.recentEvents.isEmpty)

        fixture.coordinator.receive(event(
            .stop,
            sessionID: "sensitive-session",
            turnID: "sensitive-turn",
            date: staleNow))
        fixture.coordinator.receiveLocalSnapshot(.empty)
        let idle = fixture.coordinator.mobileActivitySummary(now: staleNow)
        XCTAssertEqual(idle.state, .idle)
        XCTAssertEqual(idle.activeTaskCount, 0)
        XCTAssertNil(idle.oldestStartedAt)
        XCTAssertNil(idle.elapsedSeconds)
    }

    func testMobileActivitySummaryBoundsTaskCount() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()
        let now = Date()
        fixture.coordinator.receiveLocalSnapshot(
            CodexLocalActivitySnapshot(
                activeSessionIDs: Set((0..<120).map { "session-\($0)" }),
                lastEventAt: now))

        let summary = fixture.coordinator.mobileActivitySummary(now: now)

        XCTAssertEqual(summary.state, .working)
        XCTAssertEqual(
            summary.activeTaskCount,
            CodexSleepProtectionCoordinator.mobileActivityTaskCountLimit)
        XCTAssertNil(summary.oldestStartedAt)
        XCTAssertNil(summary.elapsedSeconds)
    }

    func testTurnEndGraceKeepsProtectionUntilGraceExpires() throws {
        let fixture = try makeFixture(turnEndGracePeriod: 0.5)
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)

        fixture.coordinator.receive(event(.stop))

        XCTAssertTrue(
            fixture.assertions.isHoldingAssertions,
            "Protection must survive the end of a turn for the grace period.")
        XCTAssertEqual(fixture.coordinator.protectionStatus, .active)
        XCTAssertTrue(fixture.coordinator.keepDisplayAwakeEffective)

        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)

        let graceDeadline = Date().addingTimeInterval(3)
        while fixture.assertions.isHoldingAssertions && Date() < graceDeadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertFalse(
            fixture.assertions.isHoldingAssertions,
            "Protection must be released once the grace period elapses.")
        XCTAssertEqual(fixture.coordinator.protectionStatus, .idle)
    }

    func testNewActivityDuringGraceCancelsPendingRelease() throws {
        let fixture = try makeFixture(turnEndGracePeriod: 0.5)
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))
        fixture.coordinator.receive(event(.stop))
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        fixture.coordinator.receive(event(
            .userPromptSubmit,
            sessionID: "session-2",
            turnID: "turn-2"))

        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        XCTAssertTrue(
            fixture.assertions.isHoldingAssertions,
            "A new turn during the grace period must cancel the pending release.")
        XCTAssertEqual(fixture.coordinator.protectionStatus, .active)
    }

    func testClientSnapshotsProtectGLMAndMiniMaxTasks() throws {
        let now = Date()
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders([.glm, .miniMax])
        fixture.coordinator.start()

        fixture.coordinator.receiveZcodeSnapshot(
            ProviderLocalActivitySnapshot(
                activeSessionIDs: ["glm:zcode:sess-zcode"],
                lastEventAt: now,
                lastEventBySession: ["glm:zcode:sess-zcode": now]))
        fixture.coordinator.receiveMiniMaxSnapshot(
            ProviderLocalActivitySnapshot(
                activeSessionIDs: ["minimax:cli:mvs-1"],
                lastEventAt: now,
                lastEventBySession: ["minimax:cli:mvs-1": now]))

        XCTAssertEqual(fixture.coordinator.activeTurnCount, 2)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .glm), 1)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .miniMax), 1)
        XCTAssertEqual(fixture.coordinator.activeProviders, [.glm, .miniMax])
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)
        XCTAssertEqual(fixture.coordinator.protectionStatus, .active)

        fixture.coordinator.receiveZcodeSnapshot(.empty)
        fixture.coordinator.receiveMiniMaxSnapshot(.empty)
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
    }

    func testClaudeCodeSessionsAreAttributedPerProvider() throws {
        let now = Date()
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders([.glm])
        fixture.coordinator.start()

        fixture.coordinator.receiveClaudeCodeSnapshot(
            ProviderLocalActivitySnapshot(
                activeSessionIDs: [
                    "glm:claude:session-glm",
                    "minimax:claude:session-minimax",
                ],
                lastEventAt: now))

        XCTAssertEqual(fixture.coordinator.activeTurnCount, 1)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .glm), 1)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .miniMax), 0)
        XCTAssertEqual(fixture.coordinator.activeProviders, [.glm])
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)
    }

    func testMobileSummaryLabelsClientTasksAndExpiresThem() throws {
        let now = Date(timeIntervalSince1970: 10_000)
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders([.glm, .miniMax])
        fixture.coordinator.start()
        fixture.coordinator.receiveZcodeSnapshot(
            ProviderLocalActivitySnapshot(
                activeSessionIDs: ["glm:zcode:sess-zcode"],
                lastEventAt: now,
                lastEventBySession: ["glm:zcode:sess-zcode": now]))
        fixture.coordinator.receiveClaudeCodeSnapshot(
            ProviderLocalActivitySnapshot(
                activeSessionIDs: ["minimax:claude:session-1"],
                lastEventAt: now,
                lastEventBySession: ["minimax:claude:session-1": now]))

        let working = fixture.coordinator.mobileActivitySummary(now: now)
        XCTAssertEqual(working.state, .working)
        XCTAssertEqual(working.activeTaskCount, 2)
        let sources = working.tasks.compactMap(\.source).sorted()
        XCTAssertEqual(sources, ["Claude Code", "ZCode"])
        XCTAssertNil(working.oldestStartedAt)

        let staleNow = now.addingTimeInterval(
            CodexSleepProtectionCoordinator.mobileActivityFreshnessWindow + 1)
        let stale = fixture.coordinator.mobileActivitySummary(now: staleNow)
        XCTAssertEqual(stale.state, .stale)
        XCTAssertEqual(stale.activeTaskCount, 2)
        XCTAssertTrue(stale.tasks.allSatisfy { $0.state == .stale })
    }

    func testMobileSummaryLabelsKimiWorkTasks() throws {
        let now = Date()
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders([.kimi])
        fixture.coordinator.start()
        fixture.coordinator.receiveKimiSnapshot(
            KimiLocalActivitySnapshot(
                activeSessionIDs: ["kimi:work:conv-1"],
                lastEventAt: now,
                lastEventBySession: ["kimi:work:conv-1": now]))

        let summary = fixture.coordinator.mobileActivitySummary(now: now)

        XCTAssertEqual(summary.state, .working)
        XCTAssertEqual(summary.tasks.compactMap(\.source), ["Kimi Work"])
        XCTAssertEqual(summary.tasks.first?.modelProvider, "Kimi")
    }

    func testHookTurnPastTTLIsReapedDuringMerge() throws {
        let start = Date()
        var current = start
        let fixture = try makeFixture(nowProvider: { current })
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit, date: start))
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 1)
        XCTAssertTrue(fixture.assertions.isHoldingAssertions)

        // The Stop hook never arrived (kill -9, lost event); the next merge
        // pass past the TTL must reap the ghost turn.
        current = start.addingTimeInterval(
            CodexActivityTracker.defaultTurnTTL + 60)
        fixture.coordinator.receiveKimiSnapshot(.empty)

        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
    }

    func testHookActivityStillUpdatesWithPowerProtectionDisabled() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()
        fixture.coordinator.isEnabled = false
        fixture.coordinator.receive(event(.userPromptSubmit))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 1)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        fixture.coordinator.receive(event(.stop))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 0)
    }

    func testCodexClientRequestsLightActualProviderRingsAndClearOnFailure() throws {
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders(Set(UsageProvider.allCases))
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit))
        fixture.coordinator.receiveLocalSnapshot(.init(
            activeSessionIDs: ["session"], lastEventAt: Date(),
            activeTurns: [.init(sessionID: "session", turnID: "turn"): .init(
                rootSessionID: "session", startedAt: Date(),
                model: "codex/gpt-6", modelProvider: "magpie")]))
        fixture.coordinator.receiveMagpieSnapshot(.init(
            isConfigured: true, isAvailable: true, providerIDs: ["magpie"], requests: [
                .init(id: 1, provider: .miniMax, model: "MiniMax-M3"),
                .init(id: 2, provider: .miniMax, model: "MiniMax-M3"),
                .init(id: 3, provider: .glm, model: "GLM-5.3"),
            ]))
        XCTAssertEqual(fixture.coordinator.ringActivityCounts[.miniMax], 2)
        XCTAssertEqual(fixture.coordinator.ringActivityCounts[.glm], 1)
        XCTAssertNil(fixture.coordinator.ringActivityCounts[.codex])
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 1, "requests are not added to power-protection tasks")
        fixture.coordinator.receiveMagpieSnapshot(.init(
            isConfigured: true, isAvailable: false, providerIDs: ["magpie"], requests: []))
        XCTAssertEqual(fixture.coordinator.ringActivityCounts[.miniMax], 0)
        XCTAssertTrue(fixture.coordinator.modelActivity.gatewayUnavailable)
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 1, "tool gaps or failed reads do not finish the task")
    }

    func testGatewayRingDoesNotRequireThatModelsNativeClientToBeProtected() throws {
        let fixture = try makeFixture()
        fixture.coordinator.setProtectedProviders([.codex])
        fixture.coordinator.start()
        fixture.coordinator.receiveMagpieSnapshot(.init(
            isConfigured: true, isAvailable: true, providerIDs: ["magpie"], requests: [
                .init(id: 1, provider: .kimi, model: "Kimi-K3"),
            ]))
        XCTAssertEqual(fixture.coordinator.ringActivityCounts[.kimi], 1)
        XCTAssertEqual(fixture.coordinator.ringActiveProviders, [.kimi])
        XCTAssertEqual(fixture.coordinator.activeTurnCount, 0)
    }

    func testGatewayFailureRetainsLastKnownAccountWithoutCallingItActive() throws {
        let fixture = try makeFixture()
        fixture.coordinator.start()
        fixture.coordinator.receiveMagpieSnapshot(.init(
            isConfigured: true, isAvailable: true, providerIDs: ["magpie"], requests: [
                .init(id: 1, provider: .codex, model: "gpt-6",
                    accountKey: "a@example.com"),
            ]))
        XCTAssertEqual(
            fixture.coordinator.codexAccountUsage.activeAccounts,
            ["a@example.com"])

        fixture.coordinator.receiveMagpieSnapshot(.init(
            isConfigured: true, isAvailable: false, providerIDs: ["magpie"], requests: []))

        XCTAssertEqual(fixture.coordinator.codexAccountUsage.state, .unavailable)
        XCTAssertEqual(
            fixture.coordinator.codexAccountUsage.activeAccounts,
            ["a@example.com"])
        XCTAssertFalse(fixture.coordinator.codexAccountUsage.isAvailable)

        fixture.coordinator.receiveMagpieSnapshot(.init(
            isConfigured: true, isAvailable: true, providerIDs: ["magpie"], requests: []))
        XCTAssertEqual(fixture.coordinator.codexAccountUsage.state, .idle)
        XCTAssertTrue(fixture.coordinator.codexAccountUsage.busyCounts.isEmpty)
    }

    func testStopOverridesLaggingLocalTurnWithoutHidingNextTurn() throws {
        let now = Date(timeIntervalSince1970: 10_000)
        let fixture = try makeFixture(nowProvider: { now })
        fixture.coordinator.start()
        let key = CodexActivityTracker.TurnKey(sessionID: "session", turnID: "turn")
        let lagging = CodexLocalActivitySnapshot(
            activeSessionIDs: ["session"], lastEventAt: now - 20,
            activeTurns: [key: .init(rootSessionID: "session", startedAt: now - 30)])
        fixture.coordinator.receive(event(.userPromptSubmit, date: now - 30))
        fixture.coordinator.receiveLocalSnapshot(lagging)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 1)
        fixture.coordinator.receive(event(.stop, date: now - 10))
        fixture.coordinator.receiveLocalSnapshot(lagging)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 0)

        let next = CodexActivityTracker.TurnKey(sessionID: "session", turnID: "next")
        fixture.coordinator.receiveLocalSnapshot(.init(
            activeSessionIDs: ["session"], lastEventAt: now,
            activeTurns: [next: .init(rootSessionID: "session", startedAt: now - 5)]))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 1)
    }

    func testLocalTerminalClearsLostHookStopButEmptyReadDoesNot() throws {
        let now = Date(timeIntervalSince1970: 10_000)
        let fixture = try makeFixture(nowProvider: { now })
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit, date: now - 30))
        fixture.coordinator.receiveLocalSnapshot(.empty)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 1)
        fixture.coordinator.receiveLocalSnapshot(.init(
            activeSessionIDs: [], lastEventAt: nil,
            completedTurns: [.init(sessionID: "session", turnID: "turn"): now - 10]))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 0)
        XCTAssertFalse(fixture.assertions.isHoldingAssertions)
        fixture.coordinator.receive(event(.postToolUse, date: now - 5))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 0)
    }

    func testStoppedLocalTurnDoesNotReappearWhenHookTTLPasses() throws {
        var now = Date(timeIntervalSince1970: 10_000)
        let fixture = try makeFixture(nowProvider: { now })
        fixture.coordinator.start()
        let key = CodexActivityTracker.TurnKey(sessionID: "session", turnID: "turn")
        let lagging = CodexLocalActivitySnapshot(
            activeSessionIDs: ["session"], lastEventAt: now - 20,
            activeTurns: [key: .init(rootSessionID: "session", startedAt: now - 30)])
        fixture.coordinator.receiveLocalSnapshot(lagging)
        fixture.coordinator.receive(event(.stop, date: now - 10))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 0)
        now += CodexActivityTracker.defaultTurnTTL + 60
        fixture.coordinator.receiveLocalSnapshot(lagging)
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 0)
    }

    func testHookAndLocalChildNormalizeToOneRootTask() throws {
        let now = Date(timeIntervalSince1970: 10_000)
        let fixture = try makeFixture(nowProvider: { now })
        fixture.coordinator.start()
        fixture.coordinator.receive(event(.userPromptSubmit, sessionID: "root", date: now - 20))
        fixture.coordinator.receive(event(.userPromptSubmit, sessionID: "child", date: now - 10))
        fixture.coordinator.receiveLocalSnapshot(.init(
            activeSessionIDs: ["root"], lastEventAt: now,
            activeTurns: [
                .init(sessionID: "root", turnID: "turn"): .init(rootSessionID: "root", startedAt: now - 20),
                .init(sessionID: "child", turnID: "turn"): .init(rootSessionID: "root", startedAt: now - 10),
            ]))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 1)
        fixture.coordinator.receive(event(.stop, sessionID: "root", date: now - 5))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 1, "child work must remain visible")
        fixture.coordinator.receive(event(.stop, sessionID: "child", date: now))
        XCTAssertEqual(fixture.coordinator.activeTaskCount(for: .codex), 0)
    }

    private func makeFixture(
        turnEndGracePeriod: TimeInterval = 0,
        zcodeActivityProvider: (any ProviderLocalActivityProviding)? = nil,
        miniMaxActivityProvider: (any ProviderLocalActivityProviding)? = nil,
        claudeCodeActivityProvider: (any ProviderLocalActivityProviding)? = nil,
        nowProvider: @escaping () -> Date = Date.init
    ) throws -> (
        coordinator: CodexSleepProtectionCoordinator,
        assertions: FakePowerAssertionController,
        workspaceCenter: NotificationCenter
    ) {
        let suiteName = "CodexSleepProtectionCoordinatorTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(false, forKey: ClosedLidModeManager.enabledKey)
        let assertions = FakePowerAssertionController()
        let workspaceCenter = NotificationCenter()
        let missingHelper = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        let installer = CodexHookInstaller(
            hooksURL: missingHelper.appendingPathComponent("hooks.json"),
            helperURL: missingHelper.appendingPathComponent("AIQuotaBarHook")
        )
        let closedLidManager = ClosedLidModeManager(
            defaults: defaults,
            bundle: .main
        )
        let coordinator = CodexSleepProtectionCoordinator(
            defaults: defaults,
            assertionController: assertions,
            hookInstaller: installer,
            localActivityProvider: nil,
            kimiActivityProvider: nil,
            zcodeActivityProvider: zcodeActivityProvider,
            miniMaxActivityProvider: miniMaxActivityProvider,
            claudeCodeActivityProvider: claudeCodeActivityProvider,
            closedLidModeManager: closedLidManager,
            workspaceNotificationCenter: workspaceCenter,
            turnEndGracePeriod: turnEndGracePeriod,
            nowProvider: nowProvider
        )
        addTeardownBlock {
            await MainActor.run {
                coordinator.stop()
                UserDefaults(suiteName: suiteName)?
                    .removePersistentDomain(forName: suiteName)
            }
        }
        return (coordinator, assertions, workspaceCenter)
    }

    private func event(
        _ name: CodexHookEventName,
        sessionID: String = "session",
        turnID: String? = "turn",
        agentID: String? = nil,
        date: Date = Date()
    ) -> CodexHookEvent {
        CodexHookEvent(
            name: name,
            sessionID: sessionID,
            turnID: turnID,
            agentID: agentID,
            date: date
        )
    }
}

private final class FakePowerAssertionController: PowerAssertionControlling {
    struct Call: Equatable {
        let keepDisplayAwake: Bool
        let declareUserActivity: Bool

        init(_ keepDisplayAwake: Bool, _ declareUserActivity: Bool) {
            self.keepDisplayAwake = keepDisplayAwake
            self.declareUserActivity = declareUserActivity
        }
    }

    var isHoldingAssertions = false
    var acquireCalls: [Call] = []
    var releaseCount = 0

    func acquire(keepDisplayAwake: Bool, declareUserActivity: Bool) throws {
        isHoldingAssertions = true
        acquireCalls.append(.init(keepDisplayAwake, declareUserActivity))
    }

    func update(keepDisplayAwake: Bool, declareUserActivity: Bool) throws {
        try acquire(
            keepDisplayAwake: keepDisplayAwake,
            declareUserActivity: declareUserActivity
        )
    }

    func release() {
        isHoldingAssertions = false
        releaseCount += 1
    }
}
