import SwiftUI
import XCTest
@testable import AIQuotaBar

/// 把「Codex 账号」分区离屏渲染成 PNG，供视觉验收。
/// 运行：swift test --filter CodexAccountSwitchPopoverRenderTests
@MainActor
final class CodexAccountSwitchPopoverRenderTests: XCTestCase {
    func testRenderAccountsSectionStatesToPNG() throws {
        let outputDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ai-quota-bar-accounts-render")
        try FileManager.default.createDirectory(
            at: outputDirectory, withIntermediateDirectories: true)

        // 状态一：当前登录 + 三个备份 + 一条旧备份待导入。
        let normalStore = try makeStore(
            stashEmails: [
                "bob@example.com", "carol@example.com", "dave@example.com",
            ],
            legacy: true)
        try render(
            CodexAccountSwitchPopoverView(
                store: normalStore,
                isCollapsed: false,
                onToggleCollapse: {}),
            name: "accounts-normal",
            to: outputDirectory)

        try render(
            CodexAccountSwitchPopoverView(
                store: normalStore,
                isCollapsed: false,
                onToggleCollapse: {}),
            name: "accounts-masked",
            to: outputDirectory,
            masked: true)

        try """
        model_provider = "magpie"
        [model_providers.magpie]
        base_url = "http://127.0.0.1:3425/v1"
        """.write(
            to: normalStore.authURLForTesting.deletingLastPathComponent().appendingPathComponent("config.toml"),
            atomically: true, encoding: .utf8)
        normalStore.refresh()
        XCTAssertTrue(normalStore.isMagpieAccountSwitchingManaged)
        XCTAssertEqual(normalStore.rememberedAccountCount, 4)
        XCTAssertGreaterThan(ClashPopoverLayout.accountsContentHeight(for: normalStore),
                             ClashPopoverLayout.accountsSectionMinimumHeight)
        // Leave an archived-only identity and a long email that must wrap in
        // the real 296 pt panel. All inputs live in this fixture's temporary home.
        try Self.writeLoginFixture(
            email: "a-deliberately-long-account-name-for-this-menu@example.test",
            accountID: "long-address", to: normalStore.authURLForTesting)
        normalStore.refresh()
        XCTAssertEqual(normalStore.rememberedAccountCount, 5)
        for language in AppLanguage.allCases {
            for collapsed in [false, true] {
                let state = collapsed ? "collapsed" : "expanded"
                try render(
                    CodexAccountSwitchPopoverView(
                        store: normalStore, isCollapsed: collapsed, onToggleCollapse: {},
                        language: language),
                    name: "accounts-magpie-\(language.rawValue)-\(state)",
                    to: outputDirectory)
            }
        }
        try render(
            CodexAccountSwitchPopoverView(store: normalStore, isCollapsed: false, onToggleCollapse: {}),
            name: "accounts-magpie-masked", to: outputDirectory, masked: true)

        // 状态二：切换被守卫挂起（桌面版 + CLI 都在运行，手动模式）。
        let pendingDefaultsSuite = "CodexAccountRenderManual.\(UUID())"
        let pendingDefaults = try XCTUnwrap(UserDefaults(suiteName: pendingDefaultsSuite))
        addTeardownBlock { [pendingDefaultsSuite] in
            UserDefaults().removePersistentDomain(forName: pendingDefaultsSuite)
        }
        let pendingStore = try makeStore(
            stashEmails: ["bob@example.com"],
            legacy: false,
            desktopRunning: true,
            cliRunning: true,
            defaults: pendingDefaults)
        pendingStore.requestSwitch(to: "bob")
        try render(
            CodexAccountSwitchPopoverView(
                store: pendingStore,
                isCollapsed: false,
                onToggleCollapse: {}),
            name: "accounts-pending",
            to: outputDirectory)

        // 状态三：只有桌面版在运行 + 已切自动模式（应用代为正常退出中）。
        let autoDefaultsSuite = "CodexAccountRenderAuto.\(UUID())"
        let autoDefaults = try XCTUnwrap(UserDefaults(suiteName: autoDefaultsSuite))
        addTeardownBlock { [autoDefaultsSuite] in
            UserDefaults().removePersistentDomain(forName: autoDefaultsSuite)
        }
        let autoStore = try makeStore(
            stashEmails: ["bob@example.com"],
            legacy: false,
            desktopRunning: true,
            cliRunning: false,
            defaults: autoDefaults)
        autoStore.exitMode = .automatic
        autoStore.requestSwitch(to: "bob")
        try render(
            CodexAccountSwitchPopoverView(
                store: autoStore,
                isCollapsed: false,
                onToggleCollapse: {}),
            name: "accounts-pending-auto",
            to: outputDirectory)

        // 状态四：登录态被外部工具改写（magpie 这类网关切了账号）。
        let externalStore = try makeStore(
            stashEmails: ["bob@example.com", "carol@example.com"],
            legacy: false)
        try Self.writeLoginFixture(
            email: "someone-else@example.com", accountID: "account-external",
            to: externalStore.authURLForTesting)
        externalStore.refresh()
        try render(
            CodexAccountSwitchPopoverView(
                store: externalStore,
                isCollapsed: false,
                onToggleCollapse: {}),
            name: "accounts-external-change",
            to: outputDirectory)

        try render(
            CodexAccountSwitchPopoverView(
                store: externalStore,
                isCollapsed: false,
                onToggleCollapse: {}),
            name: "accounts-external-change-masked",
            to: outputDirectory,
            masked: true)
    }

    // MARK: - Fixtures

    private func makeStore(
        stashEmails: [String],
        legacy: Bool,
        desktopRunning: Bool = false,
        cliRunning: Bool = false,
        defaults: UserDefaults = .standard
    ) throws -> CodexAuthAccountStore {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("codex-home-\(UUID().uuidString)")
        let accounts = root.appendingPathComponent("accounts", isDirectory: true)
        try FileManager.default.createDirectory(
            at: accounts, withIntermediateDirectories: true)
        addTeardownBlock { [root] in
            try? FileManager.default.removeItem(at: root)
        }
        try Self.writeLoginFixture(
            email: "current@example.test", accountID: "account-current",
            to: root.appendingPathComponent("auth.json"))
        for (index, email) in stashEmails.enumerated() {
            try Self.writeLoginFixture(
                email: email, accountID: "account-\(index)",
                to: accounts.appendingPathComponent(
                    String(email.split(separator: "@").first ?? "user") + ".json"))
        }
        if legacy {
            try Self.writeLoginFixture(
                email: "legacy@example.test", accountID: "account-legacy",
                to: root.appendingPathComponent("auth yzx.json"))
        }
        let desktopFlag = desktopRunning
        let cliFlag = cliRunning
        let store = CodexAuthAccountStore(
            codexHome: root,
            defaults: defaults,
            authMirror: CodexAuthMirror(
                directory: root.appendingPathComponent("auth-mirror", isDirectory: true)),
            companionAppsProvider: { [desktopFlag, cliFlag] in
                (desktopFlag || cliFlag)
                    ? [RunningAppSnapshot(
                        bundleIdentifier: "com.openai.chat",
                        processName: "ChatGPT")]
                    : []
            },
            cliProcessChecker: { cliFlag },
            notify: { _, _ in },
            openCompanionApp: {},
            quotaSnapshotProvider: { _ in
                CodexAccountQuotaSnapshot(
                    shortRemainingPercent: 68,
                    shortResetsAt: Date().addingTimeInterval(3_600),
                    longRemainingPercent: 41,
                    longResetsAt: Date().addingTimeInterval(3 * 86_400),
                    capturedAt: Date().addingTimeInterval(-600))
            })
        store.refresh()
        return store
    }

    private static func writeLoginFixture(
        email: String, accountID: String, to url: URL
    ) throws {
        func encode(_ dictionary: [String: Any]) -> String {
            let data = try! JSONSerialization.data(withJSONObject: dictionary)
            return data.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
        let payload: [String: Any] = [
            "auth_mode": "chatgpt",
            "tokens": [
                "account_id": accountID,
                "id_token": [
                    encode(["alg": "RS256", "typ": "JWT"]),
                    encode(["email": email, "sub": "auth|\(accountID)"]),
                    "fixture-signature",
                ].joined(separator: "."),
            ],
        ]
        try JSONSerialization.data(withJSONObject: payload)
            .write(to: url, options: .atomic)
    }

    // MARK: - 渲染

    private func render(
        _ view: CodexAccountSwitchPopoverView,
        name: String,
        to directory: URL,
        masked: Bool = false
    ) throws {
        let suite = "CodexAccountRenderPrivacy.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(masked, forKey: MenuAccountPrivacy.storageKey)
        let width = ClashPopoverLayout.width
        let height = view.isCollapsed
            ? ClashPopoverLayout.collapsedSectionHeight
            : ClashPopoverLayout.accountsContentHeight(for: view.store)
        let hostingView = NSHostingView(
            rootView: view.defaultAppStorage(defaults).frame(width: width, height: height))
        hostingView.frame = NSRect(origin: .zero, size: NSSize(width: width, height: height))
        hostingView.layoutSubtreeIfNeeded()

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
        try png.write(
            to: directory.appendingPathComponent("\(name).png"))
        print("[render] \(directory.appendingPathComponent("\(name).png")).path")
    }
}
