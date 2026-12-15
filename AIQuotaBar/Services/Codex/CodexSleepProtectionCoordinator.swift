import AppKit
import Foundation
import OSLog

enum CodexSleepProtectionStatus: Equatable {
    case idle
    case active
    case failed(String)
}

enum CodexActivitySummaryState: String, Equatable {
    case idle
    case working
    case stale
    case unavailable
}

struct CodexActivitySummary: Equatable {
    let state: CodexActivitySummaryState
    let activeTaskCount: Int
    let oldestStartedAt: Date?
    let elapsedSeconds: TimeInterval?
    let lastActivityAt: Date?
    let phase: CodexSafeActivityPhase
    let toolCategory: CodexSafeToolCategory?
    let toolStatus: CodexSafeToolStatus?
    let progressLines: [String]
    let recentEvents: [CodexSafeActivityEvent]
    let tasks: [CodexActivityTask]
}

struct CodexActivityTask: Equatable {
    let state: CodexActivitySummaryState
    let title: String?
    let projectName: String?
    let gitBranch: String?
    let source: String?
    let model: String?
    let modelProvider: String?
    let reasoningEffort: String?
    let sandboxPolicy: String?
    let approvalMode: String?
    let tokensUsed: Int64?
    let activeSubtaskCount: Int
    let subtaskNames: [String]
    let createdAt: Date?
    let startedAt: Date?
    let elapsedSeconds: TimeInterval?
    let lastActivityAt: Date?
    let cliVersion: String?
    let phase: CodexSafeActivityPhase
    let toolCategory: CodexSafeToolCategory?
    let toolStatus: CodexSafeToolStatus?
    let progressLines: [String]
    let recentEvents: [CodexSafeActivityEvent]
}

@MainActor
@Observable
final class CodexSleepProtectionCoordinator {
    static let enabledKey = "codexSleepProtectionEnabled"
    static let keepDisplayAwakeKey = "codexSleepProtectionKeepDisplayAwake"
    static let preventScreenSaverKey = "codexSleepProtectionPreventScreenSaver"
    static let mobileActivityFreshnessWindow: TimeInterval = 10 * 60
    static let mobileActivityRecentEventLimit = 5
    static let mobileActivityTaskCountLimit = 99

    /// Session-ID prefixes owned by passive client detectors. Any merged
    /// session ID carrying one of these prefixes has no turn lifecycle of
    /// its own, only a last-event freshness signal.
    static let clientSessionPrefixes: Set<String> = [
        "kimi:", "glm:zcode:", "glm:claude:", "minimax:cli:", "minimax:claude:",
        "minimax:bg:",
    ]
    /// How long power assertions and the closed-lid lease are kept after the
    /// last active turn ends. Bridges gaps between turns and activity
    /// detection dropouts so protection does not flap mid-task.
    nonisolated static let defaultTurnEndGracePeriod: TimeInterval = 5 * 60

    var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Self.enabledKey)
            applyCurrentState()
        }
    }

    var keepDisplayAwake: Bool {
        didSet {
            defaults.set(keepDisplayAwake, forKey: Self.keepDisplayAwakeKey)
            applyCurrentState()
        }
    }

    var preventScreenSaver: Bool {
        didSet {
            defaults.set(preventScreenSaver, forKey: Self.preventScreenSaverKey)
            applyCurrentState()
        }
    }

    private(set) var activeTurnCount = 0
    private(set) var activeTaskCounts: [UsageProvider: Int] = [:]
    private(set) var modelActivity = ProviderModelActivity()
    private(set) var ringActivityCounts: [UsageProvider: Int] = [:]
    /// Codex 账号此刻的归属状态（哪个账号正在被用）。
    ///
    /// 与 `ringActivityCounts` 正交：后者按**模型族**计数，决定流光画在
    /// 哪个供应商上。前者按账号计数，给各个 Codex 环提供独立的活动状态。
    private(set) var codexAccountUsage = MagpieAccountUsage.idle
    private(set) var protectedProviders: Set<UsageProvider> = [.codex]
    private(set) var protectionStatus: CodexSleepProtectionStatus = .idle
    private(set) var hookInstallationStatus: CodexHookInstallationStatus = .notChecked
    private(set) var lastEventAt: Date?
    let closedLidModeManager: ClosedLidModeManager

    private let defaults: UserDefaults
    private let magpieActivityProvider: (any MagpieModelActivityProviding)?
    private var magpieActivitySnapshot = MagpieModelActivitySnapshot.disabled
    @ObservationIgnored private var magpieActivityTask: Task<Void, Never>?
    private var readsCodexActivity: Bool {
        !protectedProviders.isEmpty || magpieActivityProvider != nil
    }
    private let logger = Logger(
        subsystem: "com.techfanseric.aiquotabar",
        category: "CodexActivity"
    )
    private let assertionController: PowerAssertionControlling
    private let hookInstaller: CodexHookInstaller
    private let localActivityProvider: (
        any CodexLocalActivityProviding
    )?
    private let kimiActivityProvider: (
        any KimiLocalActivityProviding
    )?
    private let zcodeActivityProvider: (
        any ProviderLocalActivityProviding
    )?
    private let miniMaxActivityProvider: (
        any ProviderLocalActivityProviding
    )?
    private let claudeCodeActivityProvider: (
        any ProviderLocalActivityProviding
    )?
    private let workspaceNotificationCenter: NotificationCenter
    private let nowProvider: () -> Date
    private var activityTracker = CodexActivityTracker()
    private var localActivitySnapshot = CodexLocalActivitySnapshot.empty
    private var kimiActivitySnapshot = KimiLocalActivitySnapshot.empty
    private var zcodeActivitySnapshot = ProviderLocalActivitySnapshot.empty
    private var miniMaxActivitySnapshot = ProviderLocalActivitySnapshot.empty
    private var claudeCodeActivitySnapshot = ProviderLocalActivitySnapshot.empty
    /// Last logged active-task count per detector source. Polls run every two
    /// seconds, so logging every pass would write hundreds of thousands of
    /// identical lines into the persistent unified log each day; only count
    /// transitions are noteworthy.
    private var lastLoggedActiveCounts: [String: Int] = [:]
    private var workspaceObserverTokens: [NSObjectProtocol] = []
    private var isSessionActive = true
    private var hasStarted = false
    private let turnEndGracePeriod: TimeInterval
    @ObservationIgnored private var lastActiveTurnEndedAt: Date?
    @ObservationIgnored private var turnEndGraceTimer: Timer?

    /// True while a turn is running or the post-turn grace period has not
    /// elapsed yet. Protection decisions use this instead of the raw turn
    /// count so assertions do not flap between consecutive turns.
    private var hasProtectionNeed: Bool {
        activeTurnCount > 0 || isWithinTurnEndGrace
    }

    private var isWithinTurnEndGrace: Bool {
        guard turnEndGracePeriod > 0,
              let endedAt = lastActiveTurnEndedAt else { return false }
        return Date().timeIntervalSince(endedAt) < turnEndGracePeriod
    }

    var keepDisplayAwakeEffective: Bool {
        guard case .active = protectionStatus else { return false }
        return hasStarted
            && isEnabled
            && hasProtectionNeed
            && keepDisplayAwake
            && isSessionActive
    }

    var preventScreenSaverEffective: Bool {
        keepDisplayAwakeEffective && preventScreenSaver
    }

    @ObservationIgnored private var hookListener: CodexHookListener?
    @ObservationIgnored private var localActivityTask: Task<Void, Never>?
    @ObservationIgnored private var kimiActivityTask: Task<Void, Never>?
    @ObservationIgnored private var clientActivityTask: Task<Void, Never>?

    init(
        defaults: UserDefaults = .standard,
        assertionController: PowerAssertionControlling = PowerAssertionController(),
        hookInstaller: CodexHookInstaller = CodexHookInstaller(),
        localActivityProvider: (
            any CodexLocalActivityProviding
        )? = CodexLocalActivityDetector(),
        kimiActivityProvider: (
            any KimiLocalActivityProviding
        )? = KimiLocalActivityDetector(),
        zcodeActivityProvider: (
            any ProviderLocalActivityProviding
        )? = ZcodeActivityDetector(),
        miniMaxActivityProvider: (
            any ProviderLocalActivityProviding
        )? = MiniMaxActivityDetector(),
        claudeCodeActivityProvider: (
            any ProviderLocalActivityProviding
        )? = ClaudeCodeActivityDetector(),
        magpieActivityProvider: (any MagpieModelActivityProviding)? = nil,
        closedLidModeManager: ClosedLidModeManager? = nil,
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        turnEndGracePeriod: TimeInterval = CodexSleepProtectionCoordinator.defaultTurnEndGracePeriod,
        nowProvider: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.assertionController = assertionController
        self.hookInstaller = hookInstaller
        self.localActivityProvider = localActivityProvider
        self.kimiActivityProvider = kimiActivityProvider
        self.zcodeActivityProvider = zcodeActivityProvider
        self.miniMaxActivityProvider = miniMaxActivityProvider
        self.claudeCodeActivityProvider = claudeCodeActivityProvider
        self.magpieActivityProvider = magpieActivityProvider
        self.closedLidModeManager = closedLidModeManager ?? ClosedLidModeManager(
            defaults: defaults
        )
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.turnEndGracePeriod = turnEndGracePeriod
        self.nowProvider = nowProvider
        isEnabled = Self.bool(
            defaults: defaults,
            key: Self.enabledKey,
            defaultValue: true
        )
        keepDisplayAwake = Self.bool(
            defaults: defaults,
            key: Self.keepDisplayAwakeKey,
            defaultValue: true
        )
        preventScreenSaver = Self.bool(
            defaults: defaults,
            key: Self.preventScreenSaverKey,
            defaultValue: true
        )
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        configureCodexHookListener()
        if readsCodexActivity,
           let detector = localActivityProvider
            as? CodexLocalActivityDetector {
            receiveLocalSnapshot(
                detector.detectSnapshot(now: Date())
            )
        }
        if protectedProviders.contains(.kimi),
           let detector = kimiActivityProvider
            as? KimiLocalActivityDetector {
            receiveKimiSnapshot(detector.detectSnapshot())
        }
        if protectedProviders.contains(.glm),
           let detector = zcodeActivityProvider as? ZcodeActivityDetector {
            receiveZcodeSnapshot(detector.detectSnapshot(now: Date()))
        }
        if protectedProviders.contains(.miniMax),
           let detector = miniMaxActivityProvider
            as? MiniMaxActivityDetector {
            receiveMiniMaxSnapshot(detector.detectSnapshot(now: Date()))
        }
        if protectedProviders.contains(.glm)
            || protectedProviders.contains(.miniMax),
           let detector = claudeCodeActivityProvider
            as? ClaudeCodeActivityDetector {
            receiveClaudeCodeSnapshot(detector.detectSnapshot(now: Date()))
        }
        startLocalActivityMonitoring()
        startMagpieActivityMonitoring()
        startKimiActivityMonitoring()
        startClientActivityMonitoring()
        installWorkspaceObservers()
        closedLidModeManager.start()

        if isEnabled, protectedProviders.contains(.codex) {
            hookInstallationStatus = hookInstaller.install()
        }
        applyCurrentState()
    }

    func stop() {
        guard hasStarted else {
            assertionController.release()
            return
        }

        hasStarted = false
        localActivityTask?.cancel()
        localActivityTask = nil
        kimiActivityTask?.cancel()
        kimiActivityTask = nil
        clientActivityTask?.cancel()
        clientActivityTask = nil
        magpieActivityTask?.cancel()
        magpieActivityTask = nil
        hookListener?.stop()
        hookListener = nil
        for token in workspaceObserverTokens {
            workspaceNotificationCenter.removeObserver(token)
        }
        workspaceObserverTokens.removeAll()
        activityTracker.reset()
        localActivitySnapshot = .empty
        kimiActivitySnapshot = .empty
        zcodeActivitySnapshot = .empty
        miniMaxActivitySnapshot = .empty
        claudeCodeActivitySnapshot = .empty
        activeTurnCount = 0
        activeTaskCounts = [:]
        ringActivityCounts = [:]
        codexAccountUsage = .idle
        modelActivity = ProviderModelActivity()
        magpieActivitySnapshot = .disabled
        lastEventAt = nil
        lastActiveTurnEndedAt = nil
        turnEndGraceTimer?.invalidate()
        turnEndGraceTimer = nil
        assertionController.release()
        closedLidModeManager.stop()
        protectionStatus = .idle
    }

    func retryHookInstallation() {
        guard isEnabled, protectedProviders.contains(.codex) else { return }
        hookInstallationStatus = hookInstaller.install()
    }

    func setProtectedProviders(_ providers: Set<UsageProvider>) {
        let supported = providers.intersection(Set(UsageProvider.allCases))
        guard supported != protectedProviders else { return }
        protectedProviders = supported
        if hasStarted {
            configureCodexHookListener()
            if isEnabled, supported.contains(.codex),
               hookInstallationStatus == .notChecked {
                hookInstallationStatus = hookInstaller.install()
            }
        }
        refreshMergedActivity()
    }

    func activeTaskCount(for provider: UsageProvider) -> Int {
        activeTaskCounts[provider] ?? 0
    }

    var activeProviders: Set<UsageProvider> {
        Set(activeTaskCounts.compactMap { provider, count in
            count > 0 ? provider : nil
        })
    }

    func receive(_ event: CodexHookEvent) {
        guard hasStarted,
              readsCodexActivity else { return }
        activityTracker.receive(event)
        logger.notice(
            "Received Codex hook event \(event.name.rawValue, privacy: .public)"
        )
        refreshMergedActivity()
    }

    func receiveMagpieSnapshot(_ snapshot: MagpieModelActivitySnapshot) {
        guard hasStarted else { return }
        magpieActivitySnapshot = snapshot
        refreshMergedActivity()
    }

    /// Logs an active-task count only when it changed since the previous
    /// poll for the same source.
    private func logActiveCountIfChanged(source: String, count: Int) {
        guard lastLoggedActiveCounts[source] != count else { return }
        lastLoggedActiveCounts[source] = count
        logger.notice(
            "Local \(source, privacy: .public) detector found \(count) active tasks"
        )
    }

    func receiveLocalSnapshot(_ snapshot: CodexLocalActivitySnapshot) {
        guard hasStarted else { return }
        localActivitySnapshot = snapshot
        activityTracker.reconcileCompletedTurns(snapshot.completedTurns)
        logActiveCountIfChanged(
            source: "Codex", count: snapshot.activeSessionIDs.count)
        refreshMergedActivity()
    }

    func receiveKimiSnapshot(_ snapshot: KimiLocalActivitySnapshot) {
        guard hasStarted else { return }
        kimiActivitySnapshot = snapshot
        logActiveCountIfChanged(
            source: "Kimi", count: snapshot.activeSessionIDs.count)
        refreshMergedActivity()
    }

    func receiveZcodeSnapshot(_ snapshot: ProviderLocalActivitySnapshot) {
        guard hasStarted else { return }
        zcodeActivitySnapshot = snapshot
        logActiveCountIfChanged(
            source: "ZCode", count: snapshot.activeSessionIDs.count)
        refreshMergedActivity()
    }

    func receiveMiniMaxSnapshot(_ snapshot: ProviderLocalActivitySnapshot) {
        guard hasStarted else { return }
        miniMaxActivitySnapshot = snapshot
        logActiveCountIfChanged(
            source: "MiniMax", count: snapshot.activeSessionIDs.count)
        refreshMergedActivity()
    }

    func receiveClaudeCodeSnapshot(_ snapshot: ProviderLocalActivitySnapshot) {
        guard hasStarted else { return }
        claudeCodeActivitySnapshot = snapshot
        logActiveCountIfChanged(
            source: "Claude Code", count: snapshot.activeSessionIDs.count)
        refreshMergedActivity()
    }

    /// A content-free activity view suitable for a read-only LAN client.
    /// Session, turn, and agent identifiers are used only inside the activity
    /// trackers and are discarded before this value is constructed.
    func mobileActivitySummary(now: Date = Date()) -> CodexActivitySummary {
        let activeSessionIDs = mergedActiveSessionIDs
        let boundedCount = min(
            Self.mobileActivityTaskCountLimit,
            max(0, activeSessionIDs.count)
        )
        let recentEvents = mergedRecentEvents(now: now)
        let tasks = mergedActivityTasks(
            activeSessionIDs: activeSessionIDs,
            now: now)

        guard !activeSessionIDs.isEmpty else {
            return CodexActivitySummary(
                state: hasReliableActivitySource ? .idle : .unavailable,
                activeTaskCount: 0,
                oldestStartedAt: nil,
                elapsedSeconds: nil,
                lastActivityAt: lastEventAt,
                phase: .unknown,
                toolCategory: nil,
                toolStatus: nil,
                progressLines: [],
                recentEvents: recentEvents,
                tasks: [])
        }

        let isFresh = lastEventAt.map {
            now.timeIntervalSince($0)
                <= Self.mobileActivityFreshnessWindow
        } ?? false
        guard isFresh else {
            return CodexActivitySummary(
                state: .stale,
                activeTaskCount: boundedCount,
                oldestStartedAt: nil,
                elapsedSeconds: nil,
                lastActivityAt: lastEventAt,
                phase: .unknown,
                toolCategory: nil,
                toolStatus: nil,
                progressLines: [],
                recentEvents: recentEvents,
                tasks: tasks)
        }

        let oldestStartedAt = reliableMergedOldestStartedAt(
            for: activeSessionIDs)
        let semantic = latestMergedSemantic(
            activeSessionIDs: activeSessionIDs,
            now: now)
        return CodexActivitySummary(
            state: .working,
            activeTaskCount: boundedCount,
            oldestStartedAt: oldestStartedAt,
            elapsedSeconds: oldestStartedAt.map {
                max(0, now.timeIntervalSince($0))
            },
            lastActivityAt: lastEventAt,
            phase: semantic?.phase ?? .unknown,
            toolCategory: semantic?.toolCategory,
            toolStatus: semantic?.toolStatus,
            progressLines: mergedProgressLines(
                activeSessionIDs: activeSessionIDs,
                now: now),
            recentEvents: recentEvents,
            tasks: tasks)
    }

    private func mergedActivityTasks(
        activeSessionIDs: Set<String>,
        now: Date
    ) -> [CodexActivityTask] {
        let cutoff = now.addingTimeInterval(
            -Self.mobileActivityFreshnessWindow)
        return activeSessionIDs.map { sessionID in
            if let clientTask = clientActivityTask(
                sessionID: sessionID,
                now: now,
                cutoff: cutoff) {
                return clientTask
            }
            let local = localActivitySnapshot.sessionActivities[sessionID]
            let hookStart = activityTracker.reliableOldestStartedAt(
                for: [sessionID])
            let startedAt = local?.startedAt ?? hookStart
            let lastActivityAt = [
                local?.lastEventAt,
                activityTracker.lastEventAt(for: sessionID),
            ]
            .compactMap { $0 }
            .max()
            let isFresh = lastActivityAt.map {
                $0 >= cutoff && $0 <= now
            } ?? false
            var semanticCandidates = [CodexSafeActivitySemantic]()
            if let semantic = local?.semantic {
                semanticCandidates.append(semantic)
            }
            if let semantic = activityTracker.latestSemantic(for: [sessionID]) {
                semanticCandidates.append(semantic)
            }
            let semantic = semanticCandidates
                .filter { isFresh && $0.at >= cutoff && $0.at <= now }
                .max { $0.at < $1.at }
            let progressLines = Array((local?.progressLines ?? [])
                .filter { isFresh && $0.at >= cutoff && $0.at <= now }
                .sorted { $0.at > $1.at }
                .prefix(2)
                .map(\.text)
                .reversed())
            let taskEvents = Array((local?.recentEvents ?? [])
                .filter { $0.at >= cutoff && $0.at <= now }
                .sorted { $0.at < $1.at }
                .suffix(Self.mobileActivityRecentEventLimit))
            return CodexActivityTask(
                state: isFresh ? .working : .stale,
                title: local?.title,
                projectName: local?.projectName,
                gitBranch: local?.gitBranch,
                source: local?.source,
                model: local?.model,
                modelProvider: local?.modelProvider,
                reasoningEffort: local?.reasoningEffort,
                sandboxPolicy: local?.sandboxPolicy,
                approvalMode: local?.approvalMode,
                tokensUsed: local?.tokensUsed,
                activeSubtaskCount: max(
                    local?.activeSubtaskCount ?? 0,
                    activityTracker.activeSubagentCount(for: sessionID)),
                subtaskNames: local?.subtaskNames ?? [],
                createdAt: local?.createdAt,
                startedAt: startedAt,
                elapsedSeconds: isFresh ? startedAt.map {
                    max(0, now.timeIntervalSince($0))
                } : nil,
                lastActivityAt: lastActivityAt,
                cliVersion: local?.cliVersion,
                phase: semantic?.phase ?? .unknown,
                toolCategory: semantic?.toolCategory,
                toolStatus: semantic?.toolStatus,
                progressLines: progressLines,
                recentEvents: taskEvents)
        }
        .sorted {
            let left = $0.startedAt ?? $0.lastActivityAt ?? .distantFuture
            let right = $1.startedAt ?? $1.lastActivityAt ?? .distantFuture
            if left != right { return left < right }
            return ($0.title ?? "") < ($1.title ?? "")
        }
    }

    /// Builds the content-free task view for passive client detectors
    /// (Kimi CLI, Kimi Work, ZCode, MiniMax CLI, Claude Code). These clients
    /// expose no per-task metadata beyond the lifecycle/freshness signal, so
    /// tasks flip to stale once their source goes quiet.
    private func clientActivityTask(
        sessionID: String,
        now: Date,
        cutoff: Date
    ) -> CodexActivityTask? {
        let source: String
        let modelProvider: String
        let lastActivityAt: Date?
        if sessionID.hasPrefix("kimi:cli:") {
            source = "Kimi CLI"
            modelProvider = "Kimi"
            lastActivityAt = kimiActivitySnapshot
                .lastEventBySession[sessionID]
                ?? kimiActivitySnapshot.lastEventAt
        } else if sessionID.hasPrefix("kimi:work:") {
            source = "Kimi Work"
            modelProvider = "Kimi"
            lastActivityAt = kimiActivitySnapshot
                .lastEventBySession[sessionID]
                ?? kimiActivitySnapshot.lastEventAt
        } else if sessionID.hasPrefix("kimi:desktop:") {
            source = "Kimi Desktop"
            modelProvider = "Kimi"
            lastActivityAt = kimiActivitySnapshot
                .lastEventBySession[sessionID]
                ?? kimiActivitySnapshot.lastEventAt
        } else if sessionID.hasPrefix("kimi:") {
            source = "Kimi Code"
            modelProvider = "Kimi"
            lastActivityAt = kimiActivitySnapshot.lastEventAt
        } else if sessionID.hasPrefix("glm:zcode:") {
            source = "ZCode"
            modelProvider = "GLM"
            lastActivityAt = zcodeActivitySnapshot.lastEventBySession[sessionID]
                ?? zcodeActivitySnapshot.lastEventAt
        } else if sessionID.hasPrefix("minimax:cli:") {
            source = "MiniMax CLI"
            modelProvider = "MiniMax"
            lastActivityAt = miniMaxActivitySnapshot
                .lastEventBySession[sessionID]
                ?? miniMaxActivitySnapshot.lastEventAt
        } else if sessionID.hasPrefix("minimax:bg:") {
            source = "MiniMax Code"
            modelProvider = "MiniMax"
            lastActivityAt = miniMaxActivitySnapshot
                .lastEventBySession[sessionID]
                ?? miniMaxActivitySnapshot.lastEventAt
        } else if sessionID.hasPrefix("glm:claude:") {
            source = "Claude Code"
            modelProvider = "GLM"
            lastActivityAt = claudeCodeActivitySnapshot
                .lastEventBySession[sessionID]
        } else if sessionID.hasPrefix("minimax:claude:") {
            source = "Claude Code"
            modelProvider = "MiniMax"
            lastActivityAt = claudeCodeActivitySnapshot
                .lastEventBySession[sessionID]
        } else {
            return nil
        }
        let isFresh = lastActivityAt.map {
            $0 >= cutoff && $0 <= now
        } ?? false
        return CodexActivityTask(
            state: isFresh ? .working : .stale,
            title: nil,
            projectName: nil,
            gitBranch: nil,
            source: source,
            model: nil,
            modelProvider: modelProvider,
            reasoningEffort: nil,
            sandboxPolicy: nil,
            approvalMode: nil,
            tokensUsed: nil,
            activeSubtaskCount: 0,
            subtaskNames: [],
            createdAt: nil,
            startedAt: nil,
            elapsedSeconds: nil,
            lastActivityAt: lastActivityAt,
            cliVersion: nil,
            phase: .unknown,
            toolCategory: nil,
            toolStatus: nil,
            progressLines: [],
            recentEvents: [])
    }

    private func reliableMergedOldestStartedAt(
        for activeSessionIDs: Set<String>
    ) -> Date? {
        var starts: [Date] = []
        for sessionID in activeSessionIDs {
            // Client-detected sessions have no reliable per-task start time.
            guard !Self.clientSessionPrefixes.contains(where: {
                sessionID.hasPrefix($0)
            }) else { return nil }
            if let localStart = localActivitySnapshot
                .sessionActivities[sessionID]?.startedAt {
                starts.append(localStart)
                continue
            }
            guard let hookStart = activityTracker
                .reliableOldestStartedAt(for: [sessionID]) else {
                return nil
            }
            starts.append(hookStart)
        }
        return starts.min()
    }

    private func latestMergedSemantic(
        activeSessionIDs: Set<String>,
        now: Date
    ) -> CodexSafeActivitySemantic? {
        let cutoff = now.addingTimeInterval(
            -Self.mobileActivityFreshnessWindow)
        var candidates = activeSessionIDs.compactMap {
            localActivitySnapshot.sessionActivities[$0]?.semantic
        }
        if let hookSemantic = activityTracker.latestSemantic(
            for: activeSessionIDs) {
            candidates.append(hookSemantic)
        }
        return candidates
            .filter { $0.at >= cutoff && $0.at <= now }
            .max { $0.at < $1.at }
    }

    private func mergedProgressLines(
        activeSessionIDs: Set<String>,
        now: Date
    ) -> [String] {
        let cutoff = now.addingTimeInterval(
            -Self.mobileActivityFreshnessWindow)
        let lines: [CodexSafeProgressLine] = activeSessionIDs.flatMap {
            localActivitySnapshot.sessionActivities[$0]?.progressLines ?? []
        }
        var seen = Set<String>()
        return Array(lines
            .filter { $0.at >= cutoff && $0.at <= now }
            .sorted { $0.at > $1.at }
            .filter { seen.insert($0.text).inserted }
            .prefix(2)
            .map(\.text)
            .reversed())
    }

    private func mergedRecentEvents(
        now: Date
    ) -> [CodexSafeActivityEvent] {
        var events = activityTracker.recentEvents(
            now: now,
            maximumAge: Self.mobileActivityFreshnessWindow,
            maximumCount: 32)
        events.append(contentsOf: localActivitySnapshot.sessionActivities
            .values.flatMap(\.recentEvents))
        let cutoff = now.addingTimeInterval(
            -Self.mobileActivityFreshnessWindow)
        var seen = Set<String>()
        let unique = events
            .filter { $0.at >= cutoff && $0.at <= now }
            .sorted { $0.at < $1.at }
            .filter {
                let key = "\($0.kind.rawValue):\($0.at.timeIntervalSince1970)"
                return seen.insert(key).inserted
            }
        return Array(unique.suffix(Self.mobileActivityRecentEventLimit))
    }

    private func refreshMergedActivity() {
        let wasWorking = activeTurnCount > 0
        // Hook-tracked turns have no heartbeat of their own; reap the ones
        // whose Stop event never arrived (kill -9, lost hook) so they cannot
        // pin the ring in "working" forever.
        if activityTracker.pruneStaleTurns(
            now: nowProvider(),
            retainingTerminalsFor: Set(localActivitySnapshot.activeTurns.keys)) {
            logger.notice("Pruned Codex hook turns idle past their TTL")
        }
        let codexCount = protectedProviders.contains(.codex)
            ? mergedCodexActiveSessionIDs.count
            : 0
        let kimiCount = protectedProviders.contains(.kimi)
            ? kimiActivitySnapshot.activeSessionIDs.count
            : 0
        let glmCount = protectedProviders.contains(.glm)
            ? glmActiveSessionIDs.count
            : 0
        let miniMaxCount = protectedProviders.contains(.miniMax)
            ? miniMaxActiveSessionIDs.count
            : 0
        activeTaskCounts = [
            .codex: codexCount,
            .kimi: kimiCount,
            .glm: glmCount,
            .miniMax: miniMaxCount,
        ]
        activeTurnCount = codexCount + kimiCount + glmCount + miniMaxCount
        lastEventAt = [
            protectedProviders.contains(.codex)
                ? activityTracker.lastEventAt
                : nil,
            protectedProviders.contains(.codex)
                ? localActivitySnapshot.lastEventAt
                : nil,
            protectedProviders.contains(.kimi)
                ? kimiActivitySnapshot.lastEventAt
                : nil,
            protectedProviders.contains(.glm)
                ? zcodeActivitySnapshot.lastEventAt
                : nil,
            protectedProviders.contains(.miniMax)
                ? miniMaxActivitySnapshot.lastEventAt
                : nil,
            protectedProviders.contains(.glm)
                || protectedProviders.contains(.miniMax)
                ? claudeCodeActivitySnapshot.lastEventAt
                : nil,
        ]
        .compactMap { $0 }
        .max()
        refreshModelActivity()
        // Only entering or leaving the working state needs IOKit work.
        // The assertion controller renews user activity on its own timer.
        // The grace timer, preference changes and session lock reconcile directly.
        if wasWorking != (activeTurnCount > 0) {
            applyCurrentState()
        } else if case .failed = protectionStatus {
            applyCurrentState()
        }
    }

    private func refreshModelActivity() {
        let live = localActivitySnapshot.activeTurns.filter {
            !activityTracker.hasFinished($0.key, startedAt: $0.value.startedAt)
        }
        modelActivity = ProviderModelActivity.codex(
            turns: live, gateway: magpieActivitySnapshot)
        let rootBySession = Dictionary(
            live.map { ($0.key.sessionID, $0.value.rootSessionID) },
            uniquingKeysWith: { first, _ in first })
        let resolvedAccountUsage = MagpieAccountUsageResolver.resolve(
            magpieActivitySnapshot, rootBySession: rootBySession)
        if resolvedAccountUsage.state != .unavailable {
            codexAccountUsage = resolvedAccountUsage
        } else if codexAccountUsage.state != .unavailable {
            // 一次读失败不能把"正在用"解释成"空闲"。保留最后一次可信
            // 归属（及其 busy 计数），只把可用性改成 unavailable；tooltip
            // 会明确告诉用户这是旧值，而不是此刻的新观测。
            codexAccountUsage = MagpieAccountUsage(
                state: .unavailable,
                busyCounts: codexAccountUsage.busyCounts,
                unattributedRequests: codexAccountUsage.unattributedRequests)
        }
        // Passive detectors already belong to a provider. Codex-client
        // activity instead follows each model, never its application's name.
        var counts = modelActivity.counts
        counts[.kimi, default: 0] += kimiActivitySnapshot.activeSessionIDs.count
        counts[.glm, default: 0] += glmActiveSessionIDs.count
        counts[.miniMax, default: 0] += miniMaxActiveSessionIDs.count
        // Ring visibility is controlled by menu-bar selection, not by the
        // presence of a native client/credential for task power protection.
        ringActivityCounts = counts
    }

    var ringActiveProviders: Set<UsageProvider> {
        Set(ringActivityCounts.filter { $0.value > 0 }.keys)
    }

    private var glmActiveSessionIDs: Set<String> {
        var result = zcodeActivitySnapshot.activeSessionIDs
        result.formUnion(claudeCodeActivitySnapshot.activeSessionIDs.filter {
            $0.hasPrefix("\(UsageProvider.glm.rawValue):claude:")
        })
        return result
    }

    private var miniMaxActiveSessionIDs: Set<String> {
        var result = miniMaxActivitySnapshot.activeSessionIDs
        result.formUnion(claudeCodeActivitySnapshot.activeSessionIDs.filter {
            $0.hasPrefix("\(UsageProvider.miniMax.rawValue):claude:")
        })
        return result
    }

    private var mergedActiveSessionIDs: Set<String> {
        var result = protectedProviders.contains(.codex)
            ? mergedCodexActiveSessionIDs
            : []
        if protectedProviders.contains(.kimi) {
            result.formUnion(kimiActivitySnapshot.activeSessionIDs)
        }
        if protectedProviders.contains(.glm) {
            result.formUnion(glmActiveSessionIDs)
        }
        if protectedProviders.contains(.miniMax) {
            result.formUnion(miniMaxActiveSessionIDs)
        }
        return result
    }

    private var mergedCodexActiveSessionIDs: Set<String> {
        let local = localActivitySnapshot
        // Older/custom detectors without per-turn metadata keep their
        // session-level fallback. Never infer completion from an empty read.
        let representedRoots = Set(local.activeTurns.values.map(\.rootSessionID))
        var result = local.activeSessionIDs.subtracting(representedRoots)
        for (key, turn) in local.activeTurns where !activityTracker.hasFinished(key, startedAt: turn.startedAt) {
            result.insert(turn.rootSessionID)
        }
        for key in activityTracker.activeTurnKeys {
            result.insert(local.activeTurns[key]?.rootSessionID ?? key.sessionID)
        }
        return result
    }

    private var hasReliableActivitySource: Bool {
        guard hasStarted else { return false }
        let hasCodexSource = protectedProviders.contains(.codex)
            && (localActivityProvider != nil
                || hookInstallationStatus == .installed
                || activityTracker.lastEventAt != nil)
        let hasKimiSource = protectedProviders.contains(.kimi)
            && kimiActivityProvider != nil
        let hasGLMSource = protectedProviders.contains(.glm)
            && (zcodeActivityProvider != nil
                || claudeCodeActivityProvider != nil)
        let hasMiniMaxSource = protectedProviders.contains(.miniMax)
            && (miniMaxActivityProvider != nil
                || claudeCodeActivityProvider != nil)
        return hasCodexSource || hasKimiSource || hasGLMSource
            || hasMiniMaxSource
    }

    private func applyCurrentState() {
        let isWorking = activeTurnCount > 0
        if isWorking {
            lastActiveTurnEndedAt = nil
            turnEndGraceTimer?.invalidate()
            turnEndGraceTimer = nil
        } else if assertionController.isHoldingAssertions,
                  lastActiveTurnEndedAt == nil {
            // The last turn just ended: keep protecting for a grace period
            // so gaps between turns or activity-detection dropouts do not
            // let the machine sleep mid-task.
            lastActiveTurnEndedAt = Date()
            scheduleTurnEndGraceTimer()
        }
        let keepsProtecting = hasProtectionNeed
        closedLidModeManager.setTaskActive(
            hasStarted && isEnabled && keepsProtecting
        )
        guard hasStarted, isEnabled, keepsProtecting else {
            lastActiveTurnEndedAt = nil
            turnEndGraceTimer?.invalidate()
            turnEndGraceTimer = nil
            assertionController.release()
            protectionStatus = .idle
            return
        }

        do {
            let shouldProtectDisplay = keepDisplayAwake && isSessionActive
            try assertionController.acquire(
                keepDisplayAwake: shouldProtectDisplay,
                declareUserActivity: shouldProtectDisplay && preventScreenSaver
            )
            protectionStatus = .active
        } catch {
            logger.error(
                "Could not acquire Codex power assertions: \(error.localizedDescription, privacy: .public)"
            )
            assertionController.release()
            protectionStatus = .failed(error.localizedDescription)
        }
    }

    private func scheduleTurnEndGraceTimer() {
        guard turnEndGracePeriod > 0 else { return }
        turnEndGraceTimer?.invalidate()
        scheduleTurnEndGraceTimer(after: turnEndGracePeriod)
    }

    /// Arms the timer that ends the post-turn grace period.
    ///
    /// The timer is deliberately given no tolerance: a timer that fires
    /// early would leave the grace window open, and the callback would then
    /// keep the protection without re-arming itself, so the machine could
    /// never sleep again. Scheduling the remaining time instead makes an
    /// early fire harmless, because the callback simply arms a shorter
    /// timer.
    private func scheduleTurnEndGraceTimer(after interval: TimeInterval) {
        guard turnEndGracePeriod > 0 else { return }
        turnEndGraceTimer?.invalidate()
        let timer = Timer(
            timeInterval: max(0.01, interval),
            repeats: false
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.applyCurrentState()
                // The grace window is still open, so the timer has to be
                // re-armed for the remaining time.
                if let endedAt = self.lastActiveTurnEndedAt,
                   self.isWithinTurnEndGrace {
                    let remaining = self.turnEndGracePeriod
                        - Date().timeIntervalSince(endedAt)
                    self.scheduleTurnEndGraceTimer(after: remaining)
                }
            }
        }
        timer.tolerance = 0
        RunLoop.main.add(timer, forMode: .common)
        turnEndGraceTimer = timer
    }

    private func startLocalActivityMonitoring() {
        guard let localActivityProvider else { return }
        localActivityTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let shouldRead = self.readsCodexActivity
                let snapshot = shouldRead
                    ? await localActivityProvider.snapshot()
                    : .empty
                guard !Task.isCancelled else { return }
                self.receiveLocalSnapshot(snapshot)
                do {
                    try await Task.sleep(
                        nanoseconds: 2_000_000_000
                    )
                } catch {
                    return
                }
            }
        }
    }

    private func startKimiActivityMonitoring() {
        guard let kimiActivityProvider else { return }
        kimiActivityTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let shouldRead = self.protectedProviders.contains(.kimi)
                let snapshot = shouldRead
                    ? await kimiActivityProvider.snapshot()
                    : .empty
                guard !Task.isCancelled else { return }
                self.receiveKimiSnapshot(snapshot)
                do {
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                } catch {
                    return
                }
            }
        }
    }

    /// Polls the passive client detectors (ZCode, MiniMax CLI, Claude Code).
    /// One task sequences all three; each detector performs its work off the
    /// main actor and every read is gated on the current protected set.
    private func startClientActivityMonitoring() {
        guard zcodeActivityProvider != nil
            || miniMaxActivityProvider != nil
            || claudeCodeActivityProvider != nil else { return }
        clientActivityTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.pollClientActivitySnapshots()
                guard !Task.isCancelled else { return }
                do {
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                } catch {
                    return
                }
            }
        }
    }

    private func pollClientActivitySnapshots() async {
        let readsZcode = protectedProviders.contains(.glm)
        let readsMiniMax = protectedProviders.contains(.miniMax)
        let readsClaude = readsZcode || readsMiniMax
        async let zcodeSnapshot = readsZcode
            ? (zcodeActivityProvider?.snapshot() ?? .empty)
            : .empty
        async let miniMaxSnapshot = readsMiniMax
            ? (miniMaxActivityProvider?.snapshot() ?? .empty)
            : .empty
        async let claudeCodeSnapshot = readsClaude
            ? (claudeCodeActivityProvider?.snapshot() ?? .empty)
            : .empty
        let snapshots = await (zcodeSnapshot, miniMaxSnapshot, claudeCodeSnapshot)
        guard !Task.isCancelled, hasStarted else { return }
        zcodeActivitySnapshot = snapshots.0
        miniMaxActivitySnapshot = snapshots.1
        claudeCodeActivitySnapshot = snapshots.2
        logActiveCountIfChanged(source: "ZCode", count: snapshots.0.activeSessionIDs.count)
        logActiveCountIfChanged(source: "MiniMax", count: snapshots.1.activeSessionIDs.count)
        logActiveCountIfChanged(source: "Claude Code", count: snapshots.2.activeSessionIDs.count)
        refreshMergedActivity()
    }

    private func configureCodexHookListener() {
        let shouldListen = readsCodexActivity
        if shouldListen, hookListener == nil {
            let listener = CodexHookListener { [weak self] event in
                self?.receive(event)
            }
            hookListener = listener
            listener.start()
        } else if !shouldListen {
            hookListener?.stop()
            hookListener = nil
            activityTracker.reset()
            localActivitySnapshot = .empty
        }
    }

    private func startMagpieActivityMonitoring() {
        guard let magpieActivityProvider else { return }
        magpieActivityTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let snapshot = await magpieActivityProvider.snapshot()
                guard !Task.isCancelled else { return }
                self.receiveMagpieSnapshot(snapshot)
                do { try await Task.sleep(nanoseconds: 2_000_000_000) }
                catch { return }
            }
        }
    }

    private func installWorkspaceObservers() {
        let resignToken = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.sessionDidResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isSessionActive = false
                self?.applyCurrentState()
            }
        }
        workspaceObserverTokens.append(resignToken)

        let becomeToken = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isSessionActive = true
                self?.applyCurrentState()
            }
        }
        workspaceObserverTokens.append(becomeToken)
    }

    private static func bool(
        defaults: UserDefaults,
        key: String,
        defaultValue: Bool
    ) -> Bool {
        guard defaults.object(forKey: key) != nil else { return defaultValue }
        return defaults.bool(forKey: key)
    }

    deinit {
        assertionController.release()
    }
}
