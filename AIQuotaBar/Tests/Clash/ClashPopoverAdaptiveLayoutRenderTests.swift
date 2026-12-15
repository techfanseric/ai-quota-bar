import SwiftUI
import Vision
import XCTest
@testable import AIQuotaBar

/// 把右键面板整版离屏渲染成 PNG，供高度自适应布局的视觉验收。
/// 覆盖三种屏幕预算：无约束（大屏）、中等屏（1000）、紧凑屏（787），
/// 以及账号分区收起的常态。运行：
/// swift test --filter ClashPopoverAdaptiveLayoutRenderTests
@MainActor
final class ClashPopoverAdaptiveLayoutRenderTests: XCTestCase {
    func testRenderPanelAtDifferentScreenBudgets() throws {
        let outputDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ai-quota-bar-panel-render")
        try FileManager.default.createDirectory(
            at: outputDirectory, withIntermediateDirectories: true)

        let store = try makeStore(stashCount: 8)
        try render(
            store: store,
            name: "panel-unconstrained",
            maximumHeight: nil,
            collapsedSections: [],
            to: outputDirectory)
        try render(
            store: store,
            name: "panel-screen-1000",
            maximumHeight: 1000,
            collapsedSections: [],
            to: outputDirectory)
        try render(
            store: store,
            name: "panel-screen-787",
            maximumHeight: 787,
            collapsedSections: [],
            to: outputDirectory)
        try render(
            store: store,
            name: "panel-accounts-collapsed",
            maximumHeight: nil,
            collapsedSections: [.accounts],
            to: outputDirectory)
    }

    func testExpandedMagpieAccountsOn710PointScreen() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ai-quota-bar-panel-render")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = try makeStore(stashCount: 4)
        let config = store.authURLForTesting.deletingLastPathComponent().appendingPathComponent("config.toml")
        try """
        model_provider = "magpie"
        [model_providers.magpie]
        base_url = "http://127.0.0.1:3425/v1"
        """.write(to: config, atomically: true, encoding: .utf8)
        store.refresh()
        XCTAssertTrue(store.isMagpieAccountSwitchingManaged)
        XCTAssertEqual(store.rememberedAccountCount, 5)

        try render(store: store, name: "panel-magpie-expanded", maximumHeight: 710,
                   collapsedSections: [], to: directory) { host, image in
            XCTAssertEqual(host.bounds.size, CGSize(width: 296, height: 710))
            let panel = try XCTUnwrap(self.firstScrollView(in: host))
            let list = try XCTUnwrap(self.firstScrollView(in: panel))
            let listRect = host.convert(list.bounds, from: list)
            XCTAssertTrue(host.bounds.contains(listRect))
            XCTAssertGreaterThan(listRect.height, 50)

            // Inspect the initially visible pixels and read only the account list.
            let request = VNRecognizeTextRequest()
            request.usesLanguageCorrection = false
            request.minimumTextHeight = 0.005
            let bottom = host.isFlipped ? host.bounds.height - listRect.maxY : listRect.minY
            request.regionOfInterest = CGRect(
                x: listRect.minX / host.bounds.width, y: bottom / host.bounds.height,
                width: listRect.width / host.bounds.width, height: listRect.height / host.bounds.height)
            try VNImageRequestHandler(cgImage: image).perform([request])
            let visibleText = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            XCTAssertTrue(visibleText.contains { $0.contains("current@example.com") })

            for scroll in [list, panel] {
                let document = try XCTUnwrap(scroll.documentView)
                XCTAssertGreaterThan(document.bounds.height, scroll.documentVisibleRect.height)
                XCTAssertEqual(scroll.documentVisibleRect.minY, 0, accuracy: 1)
                document.scroll(NSPoint(x: 0, y: 24))
                XCTAssertGreaterThan(scroll.documentVisibleRect.minY, 0)
            }
        }
    }

    private func firstScrollView(in view: NSView) -> NSScrollView? {
        for child in view.subviews {
            if let scroll = child as? NSScrollView ?? firstScrollView(in: child) { return scroll }
        }
        return nil
    }

    // MARK: - Fixtures

    private func makeDefaults(_ prefix: String) throws -> UserDefaults {
        let suiteName = "\(prefix).\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock { [suiteName] in
            UserDefaults().removePersistentDomain(forName: suiteName)
        }
        return defaults
    }

    private func makeStore(stashCount: Int) throws -> CodexAuthAccountStore {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("codex-home-\(UUID().uuidString)")
        let accounts = root.appendingPathComponent("accounts", isDirectory: true)
        try FileManager.default.createDirectory(
            at: accounts, withIntermediateDirectories: true)
        addTeardownBlock { [root] in
            try? FileManager.default.removeItem(at: root)
        }
        try Self.writeLoginFixture(
            email: "current@example.com", accountID: "account-current",
            to: root.appendingPathComponent("auth.json"))
        for index in 0..<stashCount {
            try Self.writeLoginFixture(
                email: "user\(index)@example.com",
                accountID: "account-stash-\(index)",
                to: accounts.appendingPathComponent("user\(index).json"))
        }
        let store = CodexAuthAccountStore(
            codexHome: root,
            defaults: try makeDefaults("PanelRender.Accounts"),
            authMirror: CodexAuthMirror(
                directory: root.appendingPathComponent("auth-mirror", isDirectory: true)),
            companionAppsProvider: { [] },
            cliProcessChecker: { false },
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
        store: CodexAuthAccountStore,
        name: String,
        maximumHeight: CGFloat?,
        collapsedSections: Set<ClashPanelSection>,
        to directory: URL,
        inspect: (NSView, CGImage) throws -> Void = { _, _ in }
    ) throws {
        let defaults = try makeDefaults("PanelRender.Display")
        defaults.set(false, forKey: MenuAccountPrivacy.storageKey)
        let displayStore = ClashPanelDisplayStore(defaults: defaults)
        for section in ClashPanelSection.allCases {
            displayStore.setCollapsed(collapsedSections.contains(section), section: section)
        }
        if store.isMagpieAccountSwitchingManaged && !collapsedSections.contains(.accounts) {
            displayStore.toggleAccounts(magpieManaged: true)
        }
        displayStore.panelMaximumHeight = maximumHeight

        let history = ClashConnectionHistoryStore(
            directoryURL: store.authURLForTesting.deletingLastPathComponent()
                .appendingPathComponent("clash-history", isDirectory: true))
        let route = ClashRouteViewModel(defaults: defaults)
        let connection = ClashConnectionViewModel(historyStore: history)
        route.language = .simplifiedChinese
        connection.language = route.language
        let dim = StepAwayDimController(
            accessibilityPermissionProvider: { true }, preferences: StepAwayPreferences(defaults: defaults),
            defaults: defaults)
        let hostingView = NSHostingView(
            rootView: ClashPopoverView(
                routeViewModel: route,
                connectionViewModel: connection,
                sleepProtectionCoordinator: CodexSleepProtectionCoordinator(
                    defaults: defaults,
                    localActivityProvider: nil,
                    closedLidModeManager: ClosedLidModeManager(defaults: defaults, isSupported: true)),
                displayStore: displayStore,
                accountStore: store,
                stepAwayDimController: dim).defaultAppStorage(defaults))
        let frame = NSRect(origin: .zero, size: hostingView.fittingSize)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = hostingView
        hostingView.frame = frame
        window.displayIfNeeded()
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
        let fileURL = directory.appendingPathComponent("\(name)-\(Int(frame.height)).png")
        try png.write(to: fileURL)
        print("[render] \(fileURL.path)")
        try withExtendedLifetime(window) {
            try inspect(hostingView, XCTUnwrap(bitmap.cgImage))
        }
    }
}
