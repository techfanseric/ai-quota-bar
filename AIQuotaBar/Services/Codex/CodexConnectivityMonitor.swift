import Foundation

enum CodexConnectivityState: Equatable, Sendable {
    case unknown
    case reachable
    case unreachable
}

/// Lightweight HTTPS reachability for the two public OpenAI surfaces Codex depends on.
/// Any HTTP response counts as reachable; DNS, connection, and timeout failures do not.
struct CodexConnectivityChecker: Sendable {
    typealias HostProbe = @Sendable (URL) async -> Bool

    static let endpoints = [
        URL(string: "https://chatgpt.com/")!,
        URL(string: "https://openai.com/")!,
    ]

    private let hostProbe: HostProbe

    init(hostProbe: @escaping HostProbe) {
        self.hostProbe = hostProbe
    }

    static func live() -> CodexConnectivityChecker {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.timeoutIntervalForRequest = 3
        configuration.timeoutIntervalForResource = 3
        configuration.waitsForConnectivity = false
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)

        return CodexConnectivityChecker { url in
            var request = URLRequest(
                url: url,
                cachePolicy: .reloadIgnoringLocalAndRemoteCacheData,
                timeoutInterval: 3)
            request.httpMethod = "HEAD"
            request.setValue("AIQuotaBar/Connectivity", forHTTPHeaderField: "User-Agent")

            do {
                let (_, response) = try await session.data(for: request)
                return response is HTTPURLResponse
            } catch {
                return false
            }
        }
    }

    /// The Codex path is considered unavailable only when neither public host responds.
    func check() async -> CodexConnectivityState {
        await withTaskGroup(of: Bool.self, returning: CodexConnectivityState.self) { group in
            for endpoint in Self.endpoints {
                group.addTask {
                    await hostProbe(endpoint)
                }
            }

            for await isReachable in group where isReachable {
                group.cancelAll()
                return .reachable
            }
            return .unreachable
        }
    }
}

@MainActor
@Observable
final class CodexConnectivityMonitor {
    private(set) var state: CodexConnectivityState = .unknown
    private(set) var checkSequence = 0

    private let makeChecker: () -> CodexConnectivityChecker
    private let delayProvider: @Sendable () -> TimeInterval
    private var monitoringTask: Task<CodexConnectivityState, Never>?

    init(
        checker: CodexConnectivityChecker? = nil,
        delayProvider: @escaping @Sendable () -> TimeInterval = {
            jitteredInterval(unitRandom: Double.random(in: 0 ... 1))
        }
    ) {
        self.makeChecker = { checker ?? .live() }
        self.delayProvider = delayProvider
    }

    func start() {
        guard monitoringTask == nil else { return }

        scheduleCheck(using: makeChecker())
    }

    func stop() {
        monitoringTask?.cancel()
        monitoringTask = nil
    }

    /// Replace both the in-flight probe and its connection pool. Keep the
    /// last confirmed state visible until the new route answers.
    @discardableResult
    func recheckNow() -> Task<CodexConnectivityState, Never>? {
        guard let monitoringTask else { return nil }
        monitoringTask.cancel()
        return scheduleCheck(using: makeChecker())
    }

    @discardableResult
    private func scheduleCheck(
        using checker: CodexConnectivityChecker, after delay: TimeInterval = 0
    ) -> Task<CodexConnectivityState, Never> {
        let task = Task { @MainActor [weak self] () -> CodexConnectivityState in
            if delay > 0 {
                try? await Task.sleep(for: .seconds(delay))
            }
            guard !Task.isCancelled, self != nil else { return .unknown }
            let nextState = await checker.check()
            guard !Task.isCancelled, let self else { return .unknown }
            self.state = nextState
            self.checkSequence += 1
            self.scheduleCheck(using: checker, after: max(1, self.delayProvider()))
            return nextState
        }
        monitoringTask = task
        return task
    }

    nonisolated static func jitteredInterval(unitRandom: Double) -> TimeInterval {
        8 + min(1, max(0, unitRandom)) * 4
    }
}
