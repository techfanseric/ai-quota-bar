import SwiftUI
import XCTest
@testable import AIQuotaBar

/// 离屏渲染左键菜单的 Codex 账号分区（当前账号徽标 / 默认折叠 /
/// 非当前账号最后更新时间），供视觉验收。
/// 运行：swift test --filter LeftMenuCodexAccountRenderTests
@MainActor
final class LeftMenuCodexAccountRenderTests: XCTestCase {
    func testRenderCodexAccountSectionToPNG() throws {
        let usage = CodexLocalUsageModel.shared
        let originalID = usage.currentAccountID
        let originalLabels = usage.accountLabels
        let keys = [LeftClickMenuDisplayPreferences.storageKey, AppLanguage.storageKey,
                    UsageViewModel.pausedProvidersKey]
        let saved = keys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
        let storeURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: storeURL.lastPathComponent))
        defer {
            usage.currentAccountID = originalID
            usage.accountLabels = originalLabels
            saved.forEach { UserDefaults.standard.set($0.1, forKey: $0.0) }
            defaults.removePersistentDomain(forName: storeURL.lastPathComponent)
            try? FileManager.default.removeItem(at: storeURL)
        }
        usage.accountLabels["menu-fixture"] = "current@example.com"
        usage.currentAccountID = "menu-fixture"
        // 收起用量卡，避免 onAppear 刷新本机登录信息，预览只使用模拟账号。
        var prefs = LeftClickMenuDisplayPreferences()
        prefs.codexAccountCollapsed["current@example.com"] = true
        prefs.save()
        UserDefaults.standard.removeObject(forKey: UsageViewModel.pausedProvidersKey)
        func makeViewModel() -> UsageViewModel {
            UsageViewModel(
                providerPresence: { _ in true },
                utilizationStore: ModelUtilizationHistoryStore(directoryURL: storeURL),
                quotaSampleStore: ModelQuotaSampleStore(directoryURL: storeURL),
                watchStore: CodexWatchStore(defaults: defaults))
        }

        let viewModel = makeViewModel()
        viewModel.appLanguage = .english
        let now = Date()
        viewModel.providerUsageData = [
            .codex: UsageData(
                provider: .codex,
                remains: 2,
                total: 2,
                timestamp: now,
                models: [
                    makeModel(
                        account: "current@example.com",
                        name: "Weekly",
                        detail: "Pro 20x · Mix · resets 10/01 20:36",
                        remainingPercent: 84,
                        weeklyRemainingPercent: 84,
                        sampledAt: now.addingTimeInterval(-120),
                        windowStart: now.addingTimeInterval(-5 * 86_400),
                        windowEnd: now.addingTimeInterval(2 * 86_400)),
                    makeModel(
                        account: "a-very-long-codex-account-name@example.com",
                        name: "5h",
                        detail: "Pro · Cloud · resets 10/01 20:36",
                        remainingPercent: 50,
                        weeklyRemainingPercent: nil,
                        sampledAt: now,
                        windowStart: now.addingTimeInterval(-3_600),
                        windowEnd: now.addingTimeInterval(4 * 3_600)),
                    makeModel(
                        account: "on-pace@example.com",
                        name: "5h",
                        detail: "Cloud · resets 10/01 20:36",
                        remainingPercent: 50,
                        weeklyRemainingPercent: nil,
                        sampledAt: now,
                        windowStart: now.addingTimeInterval(-9_000),
                        windowEnd: now.addingTimeInterval(9_000)),
                    makeModel(
                        account: "other@example.com",
                        name: "5h",
                        detail: "Pro · Cloud · resets 09/26 18:00",
                        remainingPercent: 100,
                        weeklyRemainingPercent: nil,
                        sampledAt: now.addingTimeInterval(-2 * 3_600),
                        windowStart: now.addingTimeInterval(-5 * 3_600),
                        windowEnd: now.addingTimeInterval(-30 * 60)),
                    makeModel(
                        account: "other@example.com",
                        name: "Weekly",
                        detail: "Cloud · resets 09/28 09:00",
                        remainingPercent: 79,
                        weeklyRemainingPercent: 79,
                        sampledAt: now.addingTimeInterval(-2 * 3_600),
                        windowStart: now.addingTimeInterval(-5 * 86_400),
                        windowEnd: now.addingTimeInterval(2 * 86_400)),
                    // 跨天快照：右侧摘要必须落成「M/d HH:mm」而不是裸时刻，
                    // 否则读不出这条数据是哪天的。窗口仍在（Weekly），只是
                    // 账号昨天就没再上报 —— 这正是需要日期的形态。
                    makeModel(
                        account: "archive-2026@gmail.com",
                        name: "Weekly",
                        detail: "Cloud · resets 10/08 09:00",
                        remainingPercent: 12,
                        weeklyRemainingPercent: 12,
                        sampledAt: now.addingTimeInterval(-1 * 86_400 - 3_600),
                        windowStart: now.addingTimeInterval(-5 * 86_400),
                        windowEnd: now.addingTimeInterval(2 * 86_400)),
                ],
                subscribeTitle: nil,
                subscribeEndTime: nil),
        ]

        let menu = MenuView(
            viewModel: viewModel,
            presentationSizing: MenuPresentationSizing(maximumScrollableHeight: 1_200),
            onOpenSettings: {},
            onLayoutChange: {})

        // 回归覆盖：非 Codex 供应商（GLM）的分组必须始终渲染模型行，
        // 不受「当前账号展开、其余收起」规则影响。
        let glmNow = Date()
        viewModel.providerUsageData[.glm] = UsageData(
            provider: .glm,
            remains: 2,
            total: 2,
            timestamp: glmNow,
            models: [
                makeGLMModel(
                    account: nil, name: "GLM-4.7", remainingPercent: 61,
                    windowStart: glmNow.addingTimeInterval(-3_600),
                    windowEnd: glmNow.addingTimeInterval(1_800)),
                makeGLMModel(
                    account: nil, name: "GLM-4.7 Weekly", remainingPercent: 88,
                    windowStart: glmNow.addingTimeInterval(-5 * 86_400),
                    windowEnd: glmNow.addingTimeInterval(2 * 86_400)),
            ],
            subscribeTitle: nil,
            subscribeEndTime: nil)

        let outputDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ai-quota-bar-leftmenu-render")
        try FileManager.default.createDirectory(
            at: outputDirectory, withIntermediateDirectories: true)
        try render(
            menu, width: MenuBarPanelLayout.width, height: 1_200,
            name: "leftmenu-default", to: outputDirectory)

        let idleHeight = NSHostingView(rootView: menu).fittingSize.height
        let longName = "a-very-long-codex-account-name@example.com"
        viewModel.codexAccountUsage = MagpieAccountUsage(
            state: .active([longName, "on-pace@example.com"]),
            busyCounts: [longName: 3, "on-pace@example.com": 1],
            unattributedRequests: 0, taskCounts: [longName: 2])
        var activeMenu = menu
        activeMenu.activeTaskCount = { $0 == .codex ? 3 : 0 }
        try render(
            activeMenu, width: MenuBarPanelLayout.width, height: 1_200,
            name: "leftmenu-running", to: outputDirectory)

        XCTAssertEqual(NSHostingView(rootView: activeMenu).fittingSize.height, idleHeight, accuracy: 0.5)
        viewModel.appLanguage = .simplifiedChinese
        try render(
            activeMenu, width: MenuBarPanelLayout.width, height: 690,
            name: "leftmenu-running-zh", to: outputDirectory)
        try render(
            activeMenu, width: MenuBarPanelLayout.width, height: 690,
            name: "leftmenu-running-dark", to: outputDirectory, dark: true)

        let privacySuite = "LeftMenuRenderPrivacy.\(UUID())"
        let privacyDefaults = try XCTUnwrap(UserDefaults(suiteName: privacySuite))
        defer { privacyDefaults.removePersistentDomain(forName: privacySuite) }
        privacyDefaults.set(true, forKey: MenuAccountPrivacy.storageKey)
        try render(
            activeMenu.defaultAppStorage(privacyDefaults),
            width: MenuBarPanelLayout.width, height: 1_200,
            name: "leftmenu-masked", to: outputDirectory)

        // 变体：手动展开含过期云端数据的账号组，验证展开态的快照行布局
        // （行头 + 胶囊条 + 元数据，不退化成只剩周期行）。
        let staleViewModel = makeViewModel()
        staleViewModel.toggleCodexAccountCollapsed("other@example.com", isCurrent: false)
        staleViewModel.providerUsageData = [
            .codex: UsageData(
                provider: .codex,
                remains: 2,
                total: 2,
                timestamp: now,
                models: [
                    makeModel(
                        account: "other@example.com",
                        name: "5h",
                        detail: "Pro · Cloud · resets 09/26 18:00",
                        remainingPercent: 100,
                        weeklyRemainingPercent: nil,
                        sampledAt: now.addingTimeInterval(-3 * 3_600),
                        windowStart: now.addingTimeInterval(-6 * 3_600),
                        windowEnd: now.addingTimeInterval(-60 * 60)),
                    makeModel(
                        account: "other@example.com",
                        name: "Weekly",
                        detail: "Cloud · resets 10/01 20:36",
                        remainingPercent: 84,
                        weeklyRemainingPercent: 84,
                        sampledAt: now.addingTimeInterval(-3 * 3_600),
                        windowStart: now.addingTimeInterval(-5 * 86_400),
                        windowEnd: now.addingTimeInterval(2 * 86_400)),
                ],
                subscribeTitle: nil,
                subscribeEndTime: nil)
        ]
        let staleMenu = MenuView(
            viewModel: staleViewModel,
            presentationSizing: MenuPresentationSizing(maximumScrollableHeight: 1_200),
            onOpenSettings: {},
            onLayoutChange: {})
        try render(
            staleMenu, width: MenuBarPanelLayout.width, height: 900,
            name: "leftmenu-stale-snapshot", to: outputDirectory)
    }

    private func makeGLMModel(
        account: String?,
        name: String,
        remainingPercent: Int,
        windowStart: Date,
        windowEnd: Date
    ) -> ModelUsageData {
        ModelUsageData(
            provider: .glm,
            accountName: account,
            modelName: name,
            currentIntervalTotal: 100,
            currentIntervalUsed: remainingPercent,
            weeklyTotal: 0,
            weeklyUsed: 0,
            remainsTime: Int(windowEnd.timeIntervalSinceNow * 1_000),
            startTime: windowStart,
            endTime: windowEnd,
            weeklyStartTime: nil,
            weeklyEndTime: nil,
            valueSuffix: "%",
            detailText: nil,
            currentIntervalRemainingPercent: remainingPercent,
            weeklyRemainingPercent: nil,
            progressBarPercentOverride: nil,
            progressBarRightText: nil,
            sampledAt: nil)
    }

    private func makeModel(
        account: String,
        name: String,
        detail: String,
        remainingPercent: Int,
        weeklyRemainingPercent: Int?,
        sampledAt: Date?,
        windowStart: Date,
        windowEnd: Date
    ) -> ModelUsageData {
        ModelUsageData(
            provider: .codex,
            accountName: account,
            modelName: name,
            currentIntervalTotal: 100,
            currentIntervalUsed: remainingPercent,
            weeklyTotal: 0,
            weeklyUsed: 0,
            remainsTime: Int(windowEnd.timeIntervalSinceNow * 1_000),
            startTime: windowStart,
            endTime: windowEnd,
            weeklyStartTime: name == "Weekly" ? windowStart : nil,
            weeklyEndTime: name == "Weekly" ? windowEnd : nil,
            valueSuffix: "%",
            detailText: detail,
            currentIntervalRemainingPercent: remainingPercent,
            weeklyRemainingPercent: weeklyRemainingPercent,
            progressBarPercentOverride: nil,
            progressBarRightText: nil,
            sampledAt: sampledAt)
    }

    private func render(
        _ view: some View,
        width: CGFloat,
        height: CGFloat,
        name: String,
        to directory: URL,
        dark: Bool = false
    ) throws {
        let hostingView = NSHostingView(
            rootView: view
                .background(Color(nsColor: .controlBackgroundColor))
                .environment(\.colorScheme, dark ? .dark : .light)
                .frame(width: width, height: height))
        hostingView.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        hostingView.frame = NSRect(origin: .zero, size: NSSize(width: width, height: height))
        hostingView.layoutSubtreeIfNeeded()

        // 在真实窗口里布局一帧，让动态颜色按浅色外观解析。
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: NSSize(width: width, height: height)),
            styleMask: [.borderless],
            backing: .buffered, defer: false)
        window.contentView = hostingView
        window.layoutIfNeeded()

        guard let bitmap = hostingView.bitmapImageRepForCachingDisplay(
            in: hostingView.bounds) else {
            XCTFail("Could not create a view bitmap for \(name).")
            return
        }
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            XCTFail("Could not encode the view bitmap for \(name).")
            return
        }
        let url = directory.appendingPathComponent("\(name).png")
        try png.write(to: url)
        print("[render] \(url.path)")
        window.orderOut(nil)
    }
}
