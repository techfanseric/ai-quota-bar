import AppKit
import SwiftUI

/// Only visible inputs invalidate raster frames. Tooltip/reset text does not.
struct CompactStatusRenderState: Equatable {
    let snapshots: [MenuBarSnapshot]
    let connectivity: CodexConnectivityState
    let pace: MenuBarPaceDisplayMode
    let taskWaveLayout: MenuBarTaskWaveLayout
    let selfTesting: Bool
    let tasks: [UsageProvider: Int]
    let padding: Double
    let spacing: Double
    let appearance: String
    let scale: CGFloat
    let height: CGFloat
    let reduceMotion: Bool
    let placeholderStyle: MenuBarPlaceholderStyle
    var isDimmingActive: Bool = false

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.snapshots.count == rhs.snapshots.count
            && zip(lhs.snapshots, rhs.snapshots).allSatisfy { a, b in
                a.provider == b.provider && a.ringPercent == b.ringPercent
                    && paceRasterKey(a.paceDeltaPercent, mode: lhs.pace)
                        == paceRasterKey(b.paceDeltaPercent, mode: rhs.pace)
                    && a.state == b.state
                    && a.isLowQuota == b.isLowQuota
                    && a.isAccountActive == b.isAccountActive
                    && a.isPredictedAccount == b.isPredictedAccount
                    && (a.state != .placeholder || a.placeholderProviderCount == b.placeholderProviderCount)
                    && MenuBarTaskEnergyMotion.waveCount(activeTaskCount: a.waveActivity(lhs.tasks))
                        == MenuBarTaskEnergyMotion.waveCount(activeTaskCount: b.waveActivity(rhs.tasks))
                    // The inner disc is drawn from the trend when one exists, so a
                    // new sample has to invalidate the raster even though ring and
                    // pace are both unchanged. Without this the curve would freeze
                    // on the first snapshot that cleared the minimum point count.
                    && a.ringTrend == b.ringTrend
            }
            && lhs.connectivity == rhs.connectivity && lhs.pace == rhs.pace
            && lhs.taskWaveLayout == rhs.taskWaveLayout
            && lhs.selfTesting == rhs.selfTesting
            && lhs.padding == rhs.padding && lhs.spacing == rhs.spacing
            && lhs.appearance == rhs.appearance && lhs.scale == rhs.scale
            && lhs.height == rhs.height && lhs.reduceMotion == rhs.reduceMotion
            && lhs.placeholderStyle == rhs.placeholderStyle
            && lhs.isDimmingActive == rhs.isDimmingActive
    }
    private struct PaceRasterKey: Equatable {
        let direction: MenuBarPaceDirection
        let fill: Int
        let activeBorder: Bool
    }

    private static func paceRasterKey(_ delta: Double?, mode: MenuBarPaceDisplayMode) -> PaceRasterKey {
        let glyph = MenuBarPaceGlyph(deltaPercent: delta, mode: mode)
        // At 3x this is less than 0.004 pixel in the inner disc. Time-based
        // floating-point drift must not rebuild every animation frame while
        // no visible pixel has changed. Semantic thresholds remain exact.
        return PaceRasterKey(direction: glyph.direction,
            fill: glyph.fillFraction.isFinite ? Int((glyph.fillFraction * 8192).rounded()) : 0,
            activeBorder: glyph.showsActiveBorder)
    }

}

/// 状态栏显示：两行 NSTextField 直接 addSubview 到 NSStatusBarButton。
///
/// 第一行：剩余百分比（如 "60%"）
/// 第二行：重置时间（如 "2h"）
///
/// 不用 button.image + NSImage(SVG) 那条路，brand icon 渲染对 template image / dark mode
/// / 光栅化的边角太多；用 stats 项目的 addSubview 模式更稳。
@MainActor
final class StatusBarController {
    let viewModel = UsageViewModel()
    let sleepProtectionCoordinator = CodexSleepProtectionCoordinator(
        magpieActivityProvider: MagpieModelActivityDetector())
    private var statusItem: NSStatusItem?
    private var hoveredRingIndex: Int?
    private var usagePanel: MenuBarPanel?
    private var usagePanelPlacement: MenuBarPanelPlacement?
    private var isUsageMenuOpen = false
    private var hostingView: NSHostingView<MenuView>?
    private let menuPresentationSizing = MenuPresentationSizing(
        maximumScrollableHeight:
            MenuBarPanelLayout.maximumScrollableHeight(
                visibleHeight: MenuBarPanelLayout.fallbackVisibleHeight))
    private var maximumMenuHeight = MenuBarPanelLayout.maximumHeight(
        visibleHeight: MenuBarPanelLayout.fallbackVisibleHeight)

    private let statusView = StatusBarContentView()
    private let connectivityMonitor = CodexConnectivityMonitor()
    private lazy var clashRouteViewModel = ClashRouteViewModel(
        onManualRouteChange: { [weak self] in
            self?.connectivityMonitor.recheckNow()
        })
    private let clashConnectionViewModel = ClashConnectionViewModel()
    private(set) lazy var mobileDashboardService =
        MobileDashboardService(
            snapshotProvider: {
                [unowned self] masksAccountNames,
                    lastRouteTestedAt,
                    selectedModelKeys,
                    sharesTaskProgressText in
                MobileDashboardSnapshotBuilder.make(
                    usageViewModel: self.viewModel,
                    connectivityMonitor: self.connectivityMonitor,
                    protectionCoordinator:
                        self.sleepProtectionCoordinator,
                    routeViewModel: self.clashRouteViewModel,
                    connectionViewModel:
                        self.clashConnectionViewModel,
                    masksAccountNames:
                        masksAccountNames,
                    selectedModelKeys:
                        selectedModelKeys,
                    lastRouteTestedAt:
                        lastRouteTestedAt,
                    sharesTaskProgressText:
                        sharesTaskProgressText)
            },
            onViewerActivityChanged: { [weak self] isActive in
                guard let self else { return }
                if isActive {
                    self.clashConnectionViewModel
                        .beginLiveUpdates(
                            owner:
                                MobileDashboardService
                                    .liveUpdateOwner)
                } else {
                    self.clashConnectionViewModel
                        .endLiveUpdates(
                            owner:
                                MobileDashboardService
                                    .liveUpdateOwner)
                }
            },
            refreshRoute: { [weak self] in
                guard let self else { return }
                self.clashRouteViewModel.language =
                    self.viewModel.appLanguage
                await self.clashRouteViewModel.refresh()
            },
            testRoutes: { [weak self] in
                guard let self else { return }
                self.clashRouteViewModel.language =
                    self.viewModel.appLanguage
                await self.clashRouteViewModel.testRoutes()
            })
    private let clashPanelDisplayStore = ClashPanelDisplayStore()
    private let codexAuthAccountStore = CodexAuthAccountStore.shared
    let stepAwayDimController = StepAwayDimController.shared
    private var clashRoutePopoverController: ClashRoutePopoverController?
    private let lightweightMode = LightweightModeController.shared
    private let initialStatusItemLength: CGFloat = 110
    private var screenObserverTokens: [NSObjectProtocol] = []
    private var accessibilityDisplayObserver: NSObjectProtocol?
    private var consecutiveUnreachableChecks = 0
    private var hasHandledCurrentOutage = false
    private var recoveryTask: Task<Void, Never>?
    private var compactImageAnimationTask: Task<Void, Never>?
    private var resetAlertTimer: Timer?
    private var resetAlertBright = true
    private var resetAlertActive = false
    private var resetAlertRenderState: CodexResetAlertRenderState?
    private var resetAlertImages: [NSImage] = []
    private var resetAlertQuotaState: CompactStatusRenderState?

    private var compactAppearanceObservation: NSKeyValueObservation?
    /// Long-pressing the status item with the right button triggers the
    /// step-away dim directly; a quick right-click still opens the panel.
    private static let stepAwayHoldThreshold: TimeInterval = 0.6
    private var rightHoldTimer: Timer?
    private var rightHoldTriggeredStepAway = false
    private var rightButtonMonitor: Any?
    private var compactRenderState: CompactStatusRenderState?
    private var appearanceUpdateScheduled = false
    private let compactAnimationEpoch = ProcessInfo.processInfo.systemUptime

    init() {
        sleepProtectionCoordinator.setProtectedProviders(
            viewModel.taskProtectionProviders)
        setupStatusItem()
        setupMenu()
        sleepProtectionCoordinator.start()
        stepAwayDimController.recoverPendingRestore()
        viewModel.appPresenceMonitor.start()
        clashConnectionViewModel.startBackgroundMonitoring()
        connectivityMonitor.start()
        updateClashWorkGating()
        viewModel.flushPendingCloudSyncQueue()
        mobileDashboardService.startIfEnabled()
        // 凭据守护：监听 ~/.codex，auth.json 一被改写就把当前账号的凭据
        // 留一份到 ~/.codex 之外。外部工具（magpie 这类网关）换走登录态时，
        // 那个账号的凭据不会跟着消失。
        codexAuthAccountStore.startAuthWatching()
        // 关注通道在启动时先走一遍：发布本机勾选的账号，并解析已关注的地址。
        // 否则关注行要空到下一次用量刷新才出现。
        Task { @MainActor [weak self] in
            await self?.viewModel.refreshCodexWatch()
        }
        // 名单变化后要立刻反映到界面上：勾选/取消勾选要重新发布（取消要
        // 立刻从云端删掉，不能等下一轮），关注列表变化则要重新解析一次。
        // 发布走的是整体替换语义，所以这里直接重跑一次关注通道就够了。
        CodexWatchStore.shared.onChange = { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                await self.viewModel.refreshCodexWatch()
            }
        }
        synchronizeMobileDashboardModelSelection()
        observeMobileDashboardModelSelection()
        observeCredentialVaultDidLoad()
    }

    /// 「跟随运行中的应用」下，连接监控区与后台工作跟随 Codex 运行状态：
    /// 未运行 → 自动收起 + 暂停连接后台轮询与连通性探测；运行或跟随关闭
    /// → 展开 + 恢复。路由区始终由 OpenAI 连通性状态控制。
    private func updateClashWorkGating() {
        let codexRunning = viewModel.appPresenceMonitor.isRunning(.codex)
        let followEnabled = viewModel.followRunningApps

        clashPanelDisplayStore.alignWithCodexPresence(
            isRunning: codexRunning,
            followRunningAppsEnabled: followEnabled)
        clashConnectionViewModel.setBackgroundMonitoringAllowed(
            !followEnabled || codexRunning)

        if followEnabled && !codexRunning {
            connectivityMonitor.stop()
        } else {
            connectivityMonitor.start()
        }
    }

    /// The vault now loads asynchronously after launch; if it answered
    /// differently from the persisted configured-providers cache (first run
    /// on a new account, credential revoked elsewhere), refresh immediately.
    private func observeCredentialVaultDidLoad() {
        NotificationCenter.default.addObserver(
            forName: .credentialVaultDidLoad,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                await self.viewModel.refresh(showIconSelfTest: false)
            }
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: initialStatusItemLength)

        if let button = statusItem?.button {
            // Compact mode displays a raster image. The ring views are detached,
            // so only the native button can receive pointer events.
            button.addTrackingArea(NSTrackingArea(rect: .zero,
                options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited, .mouseMoved],
                owner: self, userInfo: nil))
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "Left-click for usage. Right-click for task protection, OpenAI routes, and connections. Hold right-click to step away (dim all screens)."
            statusView.translatesAutoresizingMaskIntoConstraints = true
            statusView.frame = NSRect(x: 0, y: 0, width: initialStatusItemLength, height: 22)
            statusView.autoresizingMask = [.width, .height]
            button.addSubview(statusView)
            // Keep the status button free of custom subviews in compact mode.
            // Even an empty appearance-tracking view selects AppKit's expensive
            // full-hierarchy replica snapshot path on every animated frame.
            compactAppearanceObservation = button.observe(\.effectiveAppearance) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.scheduleAppearanceUpdate() }
            }
            updateStatusItem()
            installActiveScreenObservers(button: button)
            installStepAwayHoldMonitor(button: button)
            accessibilityDisplayObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
            ) { [weak self] _ in Task { @MainActor in self?.scheduleAppearanceUpdate() } }
        }

        observeProperties(viewModel) { viewModel in
            _ = viewModel.statusBarText
            _ = viewModel.menuBarSnapshot
            _ = viewModel.menuBarRingDisplayMode
            _ = viewModel.menuBarSnapshots
            _ = viewModel.menuBarAppearance
            _ = viewModel.menuBarPaceDisplayMode
            _ = viewModel.menuBarTaskWaveLayout
            _ = viewModel.menuBarCompactHorizontalPadding
            _ = viewModel.menuBarCompactRingSpacing
            _ = viewModel.isMenuBarSelfTesting
            _ = viewModel.menuBarPlaceholderStyle
        } onChange: { [weak self] in
            self?.updateStatusItem()
        }

        observeProperties(CodexResetAlertStore.shared) { store in
            _ = store.displayEntries
        } onChange: { [weak self] in
            self?.updateStatusItem()
            self?.updateMenuLayout()
        }

        observeProperties(stepAwayDimController) { controller in
            _ = controller.isActive
            _ = controller.smartRestoreEnabled
        } onChange: { [weak self] in
            self?.updateStatusItem()
        }

        observeProperties(connectivityMonitor) { monitor in
            _ = monitor.state
            _ = monitor.checkSequence
        } onChange: { [weak self] in
            self?.handleConnectivityCheck()
        }

        observeProperties(sleepProtectionCoordinator) { coordinator in
            _ = coordinator.ringActivityCounts
            _ = coordinator.modelActivity
            _ = coordinator.codexAccountUsage
        } onChange: { [weak self] in
            guard let self else { return }
            // 更新各账号的请求数和调度预测后再绘制。
            self.viewModel.codexAccountUsage = self.sleepProtectionCoordinator.codexAccountUsage
            self.updateStatusItem()
        }

        // 应用启动 / 退出只影响菜单栏过滤和右键连接监控。
        observeProperties(viewModel.appPresenceMonitor) { monitor in
            _ = monitor.runningProviders
        } onChange: { [weak self] in
            guard let self else { return }
            self.viewModel.handleAppPresenceChanged()
            self.updateClashWorkGating()
        }

        observeProperties(viewModel) { viewModel in
            _ = viewModel.followRunningApps
        } onChange: { [weak self] in
            self?.updateClashWorkGating()
        }

        observeProperties(viewModel) { viewModel in
            _ = viewModel.providerUsageSections
        } onChange: { [weak self] in
            guard let self else { return }
            self.synchronizeMobileDashboardModelSelection()
            self.sleepProtectionCoordinator.setProtectedProviders(
                self.viewModel.taskProtectionProviders)
        }
    }

    private func synchronizeMobileDashboardModelSelection() {
        mobileDashboardService.initializeModelSelectionIfNeeded(
            candidates:
                viewModel.providerUsageSections.flatMap(\.models))
        viewModel.setMobileDashboardSelectedModelKeys(
            mobileDashboardService.selectedModelKeys)
    }

    private func observeMobileDashboardModelSelection() {
        observeProperties(mobileDashboardService) { service in
            _ = service.selectedModelKeys
        } onChange: { [weak self] in
            guard let self else { return }
            self.viewModel.setMobileDashboardSelectedModelKeys(
                self.mobileDashboardService.selectedModelKeys)
        }
    }

    private func setupMenu() {
        // The menu's SwiftUI tree is made on demand. Ring-only operation
        // must not create hidden charts or a control panel at startup.
        observeMenuLayoutChanges()
    }

    private func ensureUsagePanel() {
        guard usagePanel == nil else { return }
        let panel = MenuBarPanel()
        usagePanel = panel
        let menuView = MenuView(
            viewModel: viewModel,
            presentationSizing: menuPresentationSizing,
            activeTaskCount: sleepProtectionCoordinator.activeTaskCount(for:),
            onOpenSettings: { [weak self] in
                self?.dismissMenu()
                self?.openSettings()
            },
            onLayoutChange: { [weak self] in
                self?.updateMenuLayout()
            },
            onViewResetSource: { [weak self] url in
                self?.dismissMenu()
                DispatchQueue.main.async { NSWorkspace.shared.open(url) }
            }
        )

        let hostingView = NSHostingView(rootView: menuView)
        hostingView.autoresizingMask = [.width, .height]
        self.hostingView = hostingView

        // Keep a single panel/window alive while SwiftUI updates its contents.
        // NSMenu's tracking/re-layout can close and recreate the custom item.
        let surface = NSVisualEffectView()
        surface.material = .menu
        surface.blendingMode = .behindWindow
        surface.state = .active
        surface.maskImage = MenuBarPanelLayout.makeMaterialMask()
        surface.wantsLayer = true
        surface.layer?.cornerRadius = MenuBarPanelLayout.cornerRadius
        surface.layer?.masksToBounds = true
        surface.addSubview(hostingView)
        panel.contentView = surface
        panel.onDismiss = { [weak self] in
            self?.isUsageMenuOpen = false
            self?.lightweightMode.didHide("quota-menu")
        }
        updateMenuLayout(force: true)
        lightweightMode.register("quota-menu", isOpen: { [weak panel] in
            LightweightModeController.isOpen(panel)
        }, release: { [weak self] in
            guard let self else { return }
            self.usagePanel?.onDismiss = nil
            self.usagePanel?.contentView = nil
            self.hostingView = nil
            self.usagePanel?.close()
            self.usagePanel = nil
            self.usagePanelPlacement = nil
            CodexLocalUsageModel.shared.releasePresentationCaches()
        })
    }

    private func controlPanelController() -> ClashRoutePopoverController {
        if let clashRoutePopoverController { return clashRoutePopoverController }
        let controller = ClashRoutePopoverController(
            routeViewModel: clashRouteViewModel,
            connectionViewModel: clashConnectionViewModel,
            sleepProtectionCoordinator: sleepProtectionCoordinator,
            displayStore: clashPanelDisplayStore,
            accountStore: codexAuthAccountStore,
            stepAwayDimController: stepAwayDimController)
        clashRoutePopoverController = controller
        return controller
    }

    /// 持续追踪下拉菜单用到的所有 keyPath，任意一个变化时重算 menu 尺寸。
    private func observeMenuLayoutChanges() {
        observeProperties(viewModel) { vm in
            _ = vm.usageData
            _ = vm.error
            _ = vm.providerUsageData
            _ = vm.providerErrors
            _ = vm.cloudProviderUsageData
            _ = vm.cloudModelQuotaSamples
            _ = vm.modelQuotaSamples
            _ = vm.utilizationHistories
            _ = vm.lastRefreshTime
            _ = vm.appLanguage
            _ = vm.isLoading
            _ = vm.warningThreshold
            _ = vm.warningThresholdEnabled
        } onChange: { [weak self] in
            self?.updateMenuLayout()
        }
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        AppUsageAnalytics.shared.recordActivity()
        if NSApp.currentEvent?.type == .rightMouseUp {
            if rightHoldTriggeredStepAway {
                // The click that ends a step-away long press must not also
                // open the panel.
                rightHoldTriggeredStepAway = false
                return
            }
            dismissMenu()
            clashRouteViewModel.language = viewModel.appLanguage
            clashConnectionViewModel.language = viewModel.appLanguage
            controlPanelController().toggle(
                relativeTo: sender,
                automaticallyTest: true)
        } else {
            clashRoutePopoverController?.close()
            showMenu(relativeTo: sender)
        }
    }

    /// Watches right-button presses on the status item: holding past the
    /// threshold toggles hardware dimming, while a quick right-click
    /// keeps opening the panel.
    private func installStepAwayHoldMonitor(button: NSStatusBarButton) {
        rightButtonMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.rightMouseDown, .rightMouseUp]
        ) { [weak self] event in
            guard let self,
                  event.window === button.window,
                  button.frame.contains(
                    button.convert(event.locationInWindow, from: nil))
            else {
                return event
            }
            MainActor.assumeIsolated {
                switch event.type {
                case .rightMouseDown:
                    self.rightHoldTriggeredStepAway = false
                    self.rightHoldTimer?.invalidate()
                    let timer = Timer(
                        timeInterval: Self.stepAwayHoldThreshold,
                        repeats: false
                    ) { [weak self] _ in
                        Task { @MainActor [weak self] in
                            guard let self else { return }
                            // The button's tracking loop consumes the
                            // mouse-up event before our monitor sees it,
                            // so a short click cannot invalidate the timer.
                            // The physical button state at fire time is
                            // the authoritative long-press signal.
                            // NSEventButtonMask only covers pen buttons;
                            // pressedMouseButtons uses bit 1 for the right
                            // mouse button.
                            let rightButtonDown = NSEvent.pressedMouseButtons
                                & 0b10 != 0
                            guard rightButtonDown else { return }
                            self.rightHoldTriggeredStepAway = true
                            self.stepAwayDimController.toggleDimming()
                        }
                    }
                    timer.tolerance = 0.05
                    // Tracking runs the run loop in the event-tracking
                    // mode; a default-mode timer would never fire while the
                    // button is held.
                    RunLoop.main.add(timer, forMode: .common)
                    self.rightHoldTimer = timer
                case .rightMouseUp:
                    self.rightHoldTimer?.invalidate()
                    self.rightHoldTimer = nil
                default:
                    break
                }
            }
            return event
        }
    }

    func showResetAlerts() {
        guard let button = statusItem?.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        if usagePanel?.isVisible == true { usagePanel?.makeKeyAndOrderFront(nil) }
        else { showMenu(relativeTo: button) }
    }

    private func showMenu(relativeTo button: NSStatusBarButton) {
        if usagePanel?.isVisible == true {
            dismissMenu()
            return
        }
        ensureUsagePanel()
        guard let usagePanel, let placement = MenuBarPanelPlacement.resolve(relativeTo: button), let hostingView else { return }
        usagePanelPlacement = placement
        updateMenuConstraints(visibleHeight: placement.visibleFrame.height)
        isUsageMenuOpen = true
        updateMenuLayout(force: true)
        usagePanel.present(relativeTo: button, placement: placement, contentSize: hostingView.frame.size)
        lightweightMode.didShow("quota-menu")
    }

    private func updateMenuLayout(force: Bool = false) {
        // Reconcile to current data immediately before opening. A closed menu
        // must not force SwiftUI layout for every background model update.
        guard force || isUsageMenuOpen, let hostingView else { return }

        hostingView.layoutSubtreeIfNeeded()
        let fittingSize = hostingView.fittingSize
        let size = NSSize(
            width: ceil(fittingSize.width),
            height: ceil(min(fittingSize.height, maximumMenuHeight))
        )
        usagePanel?.contentView?.setFrameSize(size)
        hostingView.frame = NSRect(origin: .zero, size: size)
        if let usagePanel, usagePanel.isVisible, let placement = usagePanelPlacement {
            let frame = placement.panelFrame(contentSize: size)
            if usagePanel.frame != frame {
                usagePanel.setFrame(frame, display: true, animate: false)
                usagePanel.invalidateShadow()
            }
        }
    }

    private func updateMenuConstraints(visibleHeight: CGFloat) {
        maximumMenuHeight = MenuBarPanelLayout.maximumHeight(
            visibleHeight: visibleHeight)
        menuPresentationSizing.maximumScrollableHeight =
            MenuBarPanelLayout.maximumScrollableHeight(
                visibleHeight: visibleHeight)
        hostingView?.invalidateIntrinsicContentSize()
    }

    private func dismissMenu() {
        usagePanel?.dismiss()
        isUsageMenuOpen = false
    }

    private func openSettings() {
        (NSApp.delegate as? AppDelegate)?.openSettings()
    }

    func showClashRoutes(automaticallyTest: Bool = true) {
        guard let button = statusItem?.button else { return }
        dismissMenu()
        clashRouteViewModel.language = viewModel.appLanguage
        clashConnectionViewModel.language = viewModel.appLanguage
        controlPanelController().show(
            relativeTo: button,
            automaticallyTest: automaticallyTest)
    }

    private func handleConnectivityCheck() {
        updateStatusItem()
        clashPanelDisplayStore.alignRoutesWithConnectivity(
            connectivityMonitor.state)

        guard viewModel.configuredProviders.contains(.codex) else {
            consecutiveUnreachableChecks = 0
            hasHandledCurrentOutage = false
            return
        }

        // 跟随模式下 Codex 未运行：探测已停，保险起见不再触发自动恢复。
        if viewModel.followRunningApps,
           !viewModel.appPresenceMonitor.isRunning(.codex) {
            consecutiveUnreachableChecks = 0
            hasHandledCurrentOutage = false
            return
        }

        switch connectivityMonitor.state {
        case .unknown:
            return
        case .reachable:
            consecutiveUnreachableChecks = 0
            hasHandledCurrentOutage = false
        case .unreachable:
            consecutiveUnreachableChecks += 1
            guard consecutiveUnreachableChecks >= 2,
                  !hasHandledCurrentOutage,
                  recoveryTask == nil else {
                return
            }
            hasHandledCurrentOutage = true
            beginAutomaticRecovery()
        }
    }

    private func beginAutomaticRecovery() {
        clashRouteViewModel.language = viewModel.appLanguage
        recoveryTask = Task { @MainActor [weak self] in
            guard let self else { return }

            let outcome = await clashRouteViewModel.attemptAutomaticRecovery {
                await self.connectivityMonitor.recheckNow()?.value ?? .unknown
            }

            switch outcome {
            case let .recovered(result):
                await ClashRecoveryNotificationService.shared.notifyRecovery(
                    result,
                    language: self.viewModel.appLanguage)
            case .suppressed:
                break
            case let .needsAttention(shouldTestWhenShown):
                self.showClashRoutes(
                    automaticallyTest: shouldTestWhenShown)
            }

            self.recoveryTask = nil
        }
    }

    // MARK: - Active screen dimming

    /// 监听"激活屏变化"和"window 跨屏",让 statusView 跟随系统半透明规范:
    /// 非激活屏 0.5 opacity(NSScreen.main 在 macOS 14+ 是用户当前激活屏)。
    private func installActiveScreenObservers(button: NSStatusBarButton) {
        let refresh = { [weak self, weak button] in
            guard let button else { return }
            // 优先用 button 所在 window 的 screen;fallback 走 NSScreen.screens 几何
            let screen = button.window?.screen ?? self?.screenContaining(button: button)
            let isActive = (screen == NSScreen.main)
#if DEBUG
            NSLog("[menubar-dim] screen=%@ main=%@ isActive=%d", String(describing: screen), String(describing: NSScreen.main), isActive ? 1 : 0)
#endif
            self?.statusView.applyDim(isOnActiveScreen: isActive)
        }
        let paramsToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            refresh()
            Task { @MainActor [weak self] in self?.scheduleAppearanceUpdate() }
        }
        screenObserverTokens.append(paramsToken)

        if let win = button.window {
            let winToken = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeScreenNotification,
                object: win, queue: .main
            ) { _ in refresh() }
            screenObserverTokens.append(winToken)
            let backingToken = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeBackingPropertiesNotification,
                object: win, queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.scheduleAppearanceUpdate() }
            }
            screenObserverTokens.append(backingToken)
        }
    }

    deinit {
        resetAlertTimer?.invalidate()
        // 单例场景下不会真跑,但单测 / 未来替换会用到 —— 显式 removeObserver
        // 避免 zombie observer 留存。`NotificationCenter.removeObserver` 自身线程安全。
        if let accessibilityDisplayObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(accessibilityDisplayObserver)
        }
        let tokens = screenObserverTokens
        for token in tokens {
            NotificationCenter.default.removeObserver(token)
        }
    }

    func stop() {
        resetAlertTimer?.invalidate()
        resetAlertTimer = nil
        compactImageAnimationTask?.cancel()
        compactImageAnimationTask = nil
        recoveryTask?.cancel()
        recoveryTask = nil
        rightHoldTimer?.invalidate()
        rightHoldTimer = nil
        if let rightButtonMonitor {
            NSEvent.removeMonitor(rightButtonMonitor)
            self.rightButtonMonitor = nil
        }
        stepAwayDimController.stop()
        sleepProtectionCoordinator.stop()
        viewModel.appPresenceMonitor.stop()
        dismissMenu()
        clashRoutePopoverController?.close()
        clashConnectionViewModel.stop()
        connectivityMonitor.stop()
        mobileDashboardService.stopForApplicationTermination()
    }

    /// NSStatusItem.button 在某些 macOS 版本上无 window — 用 button 的全局 frame 反查 screen
    private func screenContaining(button: NSStatusBarButton) -> NSScreen? {
        // button 自身坐标 = window 坐标(NSStatusItem 没挪移);取 frame.origin 在 NSScreen.screens 里查找
        let origin = button.convert(button.bounds, to: nil).origin
        let originOnScreen: NSPoint
        if let win = button.window {
            originOnScreen = win.convertPoint(toScreen: origin)
        } else {
            originOnScreen = origin
        }
        for screen in NSScreen.screens where screen.frame.contains(originOnScreen) {
            return screen
        }
        return nil
    }

    // MARK: - Status item rendering

    private func scheduleAppearanceUpdate() {
        guard !appearanceUpdateScheduled else { return }
        appearanceUpdateScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.appearanceUpdateScheduled = false
            if self.resetAlertActive, let button = self.statusItem?.button,
               CodexResetAlertRenderState(button: button,
                   isDimmingActive: self.stepAwayDimController.isActive) == self.resetAlertRenderState,
               self.makeCompactRenderState(button: button, snapshots: self.resetAlertSnapshots) == self.resetAlertQuotaState { return }
            // Snapshot callbacks commonly report no persistent appearance change.
            // Avoid even layout/accessibility writes in that case.
            if let button = self.statusItem?.button,
               self.viewModel.menuBarAppearance == .compactRing,
               self.makeCompactRenderState(button: button) == self.compactRenderState { return }
            self.updateStatusItem()
        }
    }

    private func updateStatusItem() {
        statusView.isDimmingActive = stepAwayDimController.isActive
        let unreadCount = CodexResetAlertStore.shared.displayUnread.count
        if unreadCount > 0 {
            presentResetAlert(unreadCount: unreadCount)
            return
        }
        resetAlertTimer?.invalidate()
        resetAlertTimer = nil
        if resetAlertActive {
            resetAlertActive = false
            resetAlertRenderState = nil
            resetAlertImages = []
            resetAlertQuotaState = nil
            NSLog("aiquotabar: reset-alert attention stopped; restoring quota icon")
        }
        if viewModel.menuBarAppearance == .compactRing,
           let button = statusItem?.button,
           makeCompactRenderState(button: button) == compactRenderState {
            // Connectivity checks often change only tooltip text. Do not
            // reconfigure views, restart their loops or relayout the button.
            let tooltip = statusItemTooltip
            if button.toolTip != tooltip {
                button.toolTip = tooltip
                button.setAccessibilityLabel(tooltip)
            }
            return
        }
        switch viewModel.menuBarAppearance {
        case .detailedText:
            compactImageAnimationTask?.cancel()
            compactImageAnimationTask = nil
            compactRenderState = nil
            statusItem?.button?.image = nil
            attachStatusViewIfNeeded()
            statusView.isHidden = false
            let text = viewModel.statusBarText
            let parts = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            statusView.showDetailed(
                line1: parts.first ?? text,
                line2: parts.count > 1 ? parts[1] : "")
        case .compactRing:
            statusView.showCompact(
                snapshots: displayedCompactSnapshots,
                codexConnectivity: connectivityMonitor.state,
                paceDisplayMode: viewModel.menuBarPaceDisplayMode,
                taskWaveLayout: viewModel.menuBarTaskWaveLayout,
                isSelfTesting: viewModel.isMenuBarSelfTesting,
                activeTaskCounts: sleepProtectionCoordinator.ringActivityCounts,
                placeholderStyle: viewModel.menuBarPlaceholderStyle,
                horizontalPadding: viewModel.menuBarCompactHorizontalPadding,
                ringSpacing: viewModel.menuBarCompactRingSpacing,
                accessibilityLabel: statusItemTooltip)
        }
        statusItem?.button?.toolTip = statusItemTooltip
        statusItem?.button?.setAccessibilityLabel(statusItemTooltip)
        updateStatusItemLength()
        if viewModel.menuBarAppearance == .compactRing {
            presentCompactButtonImages()
        }
    }

    /// A native button image works in menu-bar replicas as well as the main
    /// screen. Keep quota geometry visible while only Codex signals unread updates.
    private func presentResetAlert(unreadCount: Int) {
        guard let button = statusItem?.button else { return }
        if !resetAlertActive {
            resetAlertActive = true
            NSLog("aiquotabar: reset-alert attention started; reduceMotion=%d",
                  NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0)
        }
        let renderState = CodexResetAlertRenderState(button: button,
            isDimmingActive: stepAwayDimController.isActive)
        let quotaState = makeCompactRenderState(button: button, snapshots: resetAlertSnapshots)
        if renderState != resetAlertRenderState || quotaState != resetAlertQuotaState {
            // Publish the state before AppKit can reenter an appearance callback.
            resetAlertRenderState = renderState
            resetAlertQuotaState = quotaState
            let rings = StatusBarCompactRingsView()
            rings.appearance = button.effectiveAppearance
            rings.setSnapshots(resetAlertSnapshots, codexConnectivity: connectivityMonitor.state,
                paceDisplayMode: viewModel.menuBarPaceDisplayMode,
                taskWaveLayout: viewModel.menuBarTaskWaveLayout,
                isSelfTesting: false, activeTaskCounts: sleepProtectionCoordinator.ringActivityCounts,
                placeholderStyle: viewModel.menuBarPlaceholderStyle,
                horizontalPadding: viewModel.menuBarCompactHorizontalPadding,
                ringSpacing: viewModel.menuBarCompactRingSpacing, accessibilityLabel: quotaTooltip)
            resetAlertImages = [true, false].compactMap {
                guard let image = rings.renderedFrames(scale: quotaState.scale,
                    height: max(22, button.bounds.height), resetAlertBright: $0).first else { return nil }
                return stepAwayDimController.isActive
                    ? StepAwayDimStatusIcon.image(addingTo: image, appearance: button.effectiveAppearance)
                    : image
            }
        }
        compactImageAnimationTask?.cancel()
        compactImageAnimationTask = nil
        compactRenderState = nil
        statusView.removeFromSuperview()
        let length = resetAlertImages.first?.size.width ?? button.bounds.width
        if statusItem?.length != length { statusItem?.length = length }
        let chinese = viewModel.appLanguage == .simplifiedChinese
        let tooltip = dimmingTooltip((chinese ? "Codex 重置消息：\(unreadCount) 条未读。点击查看并确认已读。"
            : "Codex reset updates: \(unreadCount) unread. Click to review and mark read.") + "\n" + quotaTooltip)
        button.toolTip = tooltip
        button.setAccessibilityLabel(tooltip)
        drawResetAlertImage()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            resetAlertTimer?.invalidate()
            resetAlertTimer = nil
            resetAlertBright = true
            drawResetAlertImage()
        } else if resetAlertTimer == nil {
            let timer = Timer(timeInterval: 0.75, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.resetAlertBright.toggle()
                    self.drawResetAlertImage()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            resetAlertTimer = timer
        }
    }

    private func drawResetAlertImage() {
        guard let button = statusItem?.button, resetAlertImages.count == 2 else { return }
        let image = resetAlertImages[resetAlertBright ? 0 : 1]
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        if button.image !== image { button.image = image }
    }

    private func attachStatusViewIfNeeded() {
        guard let button = statusItem?.button,
              statusView.superview !== button else { return }
        statusView.removeFromSuperview()
        statusView.frame = button.bounds
        statusView.autoresizingMask = [.width, .height]
        button.addSubview(statusView)
    }

    private var resetAlertSnapshots: [MenuBarSnapshot] {
        var snapshots = displayedCompactOrSingleSnapshots
        if !snapshots.contains(where: { $0.provider == .codex }) {
            snapshots.append(viewModel.menuBarSnapshots.first(where: { $0.provider == .codex })
                ?? MenuBarSnapshot(provider: .codex, modelName: nil,
                    remainingPercent: nil, ringPercent: nil, paceDeltaPercent: nil,
                    ringTrend: nil, resetsAt: nil, state: .needsSetup,
                    isLowQuota: false, tooltip: "Codex"))
        }
        return snapshots
    }

    private func makeCompactRenderState(button: NSStatusBarButton,
        snapshots: [MenuBarSnapshot]? = nil) -> CompactStatusRenderState {
        let scale = button.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        return CompactStatusRenderState(
            snapshots: snapshots ?? displayedCompactSnapshots, connectivity: connectivityMonitor.state,
            pace: viewModel.menuBarPaceDisplayMode,
            taskWaveLayout: viewModel.menuBarTaskWaveLayout,
            selfTesting: viewModel.isMenuBarSelfTesting,
            tasks: sleepProtectionCoordinator.ringActivityCounts,
            padding: viewModel.menuBarCompactHorizontalPadding, spacing: viewModel.menuBarCompactRingSpacing,
            appearance: button.effectiveAppearance.bestMatch(from: [.accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua, .darkAqua, .aqua])?.rawValue ?? "",
            scale: scale, height: statusView.frame.height,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
            placeholderStyle: viewModel.menuBarPlaceholderStyle,
            isDimmingActive: stepAwayDimController.isActive)
    }

    private func presentCompactButtonImages() {
        guard let button = statusItem?.button else { return }
        let renderState = makeCompactRenderState(button: button)
        let scale = renderState.scale
        button.setAccessibilityLabel(statusItemTooltip)
        guard renderState != compactRenderState else {
            statusView.suspendCompactAnimations()
            return
        }
        // Publish the key before AppKit callbacks can reenter this method.
        compactRenderState = renderState
        compactImageAnimationTask?.cancel()
        compactImageAnimationTask = nil

        // A custom status-item subview forces AppKit to bitmap-snapshot the
        // complete view hierarchy for every menu-bar replica. Compact mode is
        // already fully rasterizable, so detach that hierarchy and use the
        // status button's optimized image path instead.
        statusView.removeFromSuperview()
        statusView.appearance = button.effectiveAppearance
        let frames = statusView.renderedCompactFrames(scale: scale).map { image in
            stepAwayDimController.isActive
                ? StepAwayDimStatusIcon.image(addingTo: image, appearance: button.effectiveAppearance, scale: scale)
                : image
        }
        guard !frames.isEmpty else {
            button.image = nil
            return
        }

        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        let duration = statusView.compactAnimationDuration ?? 1
        let epoch = compactAnimationEpoch
        func currentFrame() -> NSImage {
            let elapsed = ProcessInfo.processInfo.systemUptime - epoch
            let phase = elapsed.truncatingRemainder(dividingBy: duration) / duration
            return frames[min(frames.count - 1, Int(phase * Double(frames.count)))]
        }
        presentCompactImage(currentFrame(), on: button)
        button.setAccessibilityLabel(statusItemTooltip)
        guard frames.count > 1 else { return }

        compactImageAnimationTask = Task { @MainActor [weak self, weak button] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(
                        nanoseconds: StatusBarAnimationCadence.continuousNanoseconds)
                } catch {
                    return
                }
                guard let self, let button else { return }
                self.presentCompactImage(currentFrame(), on: button)
            }
        }
    }

    private func presentCompactImage(_ image: NSImage, on button: NSStatusBarButton) {
        if button.image !== image { button.image = image }
    }

    private var statusItemTooltip: String {
        dimmingTooltip(quotaTooltip)
    }

    @objc(mouseEntered:) private func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    @objc(mouseExited:) private func mouseExited(with event: NSEvent) { focusRing(nil) }
    @objc(mouseMoved:) private func mouseMoved(with event: NSEvent) {
        guard viewModel.menuBarAppearance == .compactRing, let button = statusItem?.button else { return }
        let x = button.convert(event.locationInWindow, from: nil).x
        focusRing(statusView.compactRingIndex(at: x))
    }

    private func focusRing(_ index: Int?) {
        guard index != hoveredRingIndex else { return }
        hoveredRingIndex = index
        guard !resetAlertActive, let button = statusItem?.button else { return }
        let tooltip = statusItemTooltip
        guard button.toolTip != tooltip else { return }
        button.toolTip = tooltip
        button.setAccessibilityLabel(tooltip)
    }

    private func dimmingTooltip(_ base: String) -> String {
        guard stepAwayDimController.isActive else { return base }
        return viewModel.appLanguage.stepAwayActiveStatus(
            smartRestore: stepAwayDimController.smartRestoreEnabled) + "\n" + base
    }

    private var quotaTooltip: String {
        let displayedSnapshots = viewModel.menuBarAppearance == .compactRing
            ? displayedCompactSnapshots
            : [viewModel.menuBarSnapshot]
        // Read the current snapshots even if only tooltip text changed and
        // AppKit reused the previous raster frames.
        let quota: String
        if !resetAlertActive, let hoveredRingIndex,
           displayedSnapshots.indices.contains(hoveredRingIndex),
           displayedSnapshots.filter({ $0.provider == .codex }).count > 1 {
            quota = displayedSnapshots[hoveredRingIndex].tooltip
        } else {
            quota = displayedSnapshots.map(\.tooltip).joined(separator: "\n")
        }
        let activity = sleepProtectionCoordinator.modelActivity.tooltip(
            language: viewModel.appLanguage,
            providers: Set(displayedSnapshots.map(\.provider)))
        let base = activity.isEmpty ? quota : quota + "\n\n" + activity
        if viewModel.menuBarAppearance == .compactRing,
           viewModel.isMenuBarSelfTesting,
           displayedSnapshots.contains(where: { $0.provider == .codex }) {
            return viewModel.appLanguage.menuBarSelfTestTooltip()
        }
        guard displayedSnapshots.contains(where: { $0.provider == .codex }),
              connectivityMonitor.state == .unreachable else {
            return placeholderConnectivityTooltipSuffix(base) ?? base
        }
        return viewModel.appLanguage.codexConnectivityUnavailableTooltip(base: base)
    }

    /// 占位用连通性形态时的 tooltip 追加行。
    ///
    /// 只认「快照是占位 + 偏好是连通性形态」，**不**认 provider —— 占位快照的
    /// provider 只是文案占位，把它当门禁会出现「占位图标画着叉、tooltip 却说
    /// 不了原因」的情况。连通性那一句也不设门禁：紧凑形态是图标、文字形态是
    /// 标题行，两边都值得知道。
    private func placeholderConnectivityTooltipSuffix(_ base: String) -> String? {
        guard viewModel.menuBarPlaceholderStyle == .openAIConnectivity,
              displayedCompactOrSingleSnapshots.contains(where: { $0.state == .placeholder })
        else { return nil }
        return viewModel.appLanguage.placeholderConnectivityTooltip(
            base: base, connectivity: connectivityMonitor.state)
    }

    private var displayedCompactOrSingleSnapshots: [MenuBarSnapshot] {
        viewModel.menuBarAppearance == .compactRing
            ? displayedCompactSnapshots
            : [viewModel.menuBarSnapshot]
    }

    private var displayedCompactSnapshots: [MenuBarSnapshot] {
        MenuBarCompactSnapshotSelector.select(
            mode: viewModel.menuBarRingDisplayMode,
            snapshots: viewModel.menuBarSnapshots,
            activeProviders: sleepProtectionCoordinator.ringActiveProviders)
    }

    private func updateStatusItemLength() {
        guard let statusItem else { return }
        let targetLength = statusView.preferredWidth
        if abs(statusItem.length - targetLength) > 0.5 {
            statusItem.length = targetLength
        }
        if let button = statusItem.button {
            let targetHeight = max(button.bounds.height, statusView.frame.height)
            statusView.frame = NSRect(x: 0, y: 0, width: targetLength, height: targetHeight)
            statusView.needsLayout = true
        }
    }
}

enum StatusItemMenuAppearance {
    private static let supportedNames: [NSAppearance.Name] = [
        .accessibilityHighContrastAqua,
        .accessibilityHighContrastDarkAqua,
        .aqua,
        .darkAqua,
    ]

    static func resolvedName(
        from applicationAppearance: NSAppearance
    ) -> NSAppearance.Name {
        applicationAppearance.bestMatch(from: supportedNames) ?? .aqua
    }

    static func resolved(
        from applicationAppearance: NSAppearance
    ) -> NSAppearance {
        NSAppearance(
            named: resolvedName(from: applicationAppearance)
        ) ?? applicationAppearance
    }
}

// MARK: - @Observable 持续追踪桥接
//
// `withObservationTracking` 只触发一次回调；要"持续追踪"需在 onChange 里
// 重新订阅。下面的工具方法把这段样板收拢,避免在调用处散落。

@MainActor
private func observeProperties<Object: Observable>(
    _ object: Object,
    access: @escaping @MainActor (Object) -> Void,
    onChange: @escaping @MainActor () -> Void
) {
    withObservationTracking {
        access(object)
    } onChange: {
        Task { @MainActor in
            onChange()
            observeProperties(object, access: access, onChange: onChange)
        }
    }
}

/// 在详细文字和紧凑环形之间切换的单一状态栏容器。
@MainActor
final class StatusBarContentView: NSView {
    private let detailedView = StatusBarTwoLineView()
    private let compactView = StatusBarCompactRingsView()
    private var isCompact = false
    private let dimIndicator = NSImageView()
    var isDimmingActive = false {
        didSet {
            guard isDimmingActive != oldValue else { return }
            dimIndicator.isHidden = !isDimmingActive || isCompact
            needsLayout = true
        }
    }
    func compactRingIndex(at x: CGFloat) -> Int? {
        compactView.ringIndex(at: x)
    }

    var preferredWidth: CGFloat {
        (isCompact ? compactView.preferredWidth : detailedView.preferredWidth)
            + (isDimmingActive ? StepAwayDimStatusIcon.width : 0)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        addSubview(detailedView)
        addSubview(compactView)
        addSubview(dimIndicator)
        dimIndicator.isHidden = true
        compactView.isHidden = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        addSubview(detailedView)
        addSubview(compactView)
        addSubview(dimIndicator)
        dimIndicator.isHidden = true
        compactView.isHidden = true
    }

    override func layout() {
        super.layout()
        var contentBounds = bounds
        if isDimmingActive { contentBounds.size.width -= StepAwayDimStatusIcon.width }
        detailedView.frame = contentBounds
        compactView.frame = contentBounds
        dimIndicator.frame = NSRect(x: contentBounds.maxX, y: 0,
            width: StepAwayDimStatusIcon.width, height: bounds.height)
        if isDimmingActive && !isCompact {
            dimIndicator.image = StepAwayDimStatusIcon.image(appearance: effectiveAppearance,
                scale: window?.backingScaleFactor ?? 2)
        }
    }

    func showDetailed(line1: String, line2: String) {
        isCompact = false
        dimIndicator.isHidden = !isDimmingActive
        compactView.suspendAnimationLoops()
        detailedView.setLine1(line1)
        detailedView.setLine2(line2)
        detailedView.isHidden = false
        compactView.isHidden = true
        needsLayout = true
    }

    func showCompact(
        snapshots: [MenuBarSnapshot],
        codexConnectivity: CodexConnectivityState,
        paceDisplayMode: MenuBarPaceDisplayMode,
        taskWaveLayout: MenuBarTaskWaveLayout = .evenlySpaced,
        isSelfTesting: Bool,
        activeTaskCounts: [UsageProvider: Int],
        placeholderStyle: MenuBarPlaceholderStyle,
        horizontalPadding: Double,
        ringSpacing: Double,
        accessibilityLabel: String
    ) {
        isCompact = true
        dimIndicator.isHidden = true
        compactView.setSnapshots(
            snapshots,
            codexConnectivity: codexConnectivity,
            paceDisplayMode: paceDisplayMode,
            taskWaveLayout: taskWaveLayout,
            isSelfTesting: isSelfTesting,
            activeTaskCounts: activeTaskCounts,
            placeholderStyle: placeholderStyle,
            horizontalPadding: horizontalPadding,
            ringSpacing: ringSpacing,
            accessibilityLabel: accessibilityLabel)
        detailedView.isHidden = true
        compactView.isHidden = false
        needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let screen = window?.screen {
            applyDim(isOnActiveScreen: screen == NSScreen.main)
        }
    }

    func applyDim(isOnActiveScreen: Bool) {
        wantsLayer = true
        layer?.opacity = isOnActiveScreen ? 1.0 : 0.5
    }

    func suspendCompactAnimations() { compactView.suspendAnimationLoops() }
    var compactAnimationDuration: TimeInterval? { compactView.animationDuration }

    func renderedCompactFrames(
        scale: CGFloat,
        showsProviderInitials: Bool = false
    ) -> [NSImage] {
        compactView.renderedFrames(
            scale: scale,
            height: max(22, frame.height),
            showsProviderInitials: showsProviderInitials)
    }
}

/// A compact strip containing one quota ring per provider. Automatic selection
/// can therefore show Codex and Kimi together, while a fixed provider still
/// occupies the original 22pt width. Hover applies to the complete strip.
@MainActor
final class StatusBarCompactRingsView: NSView {
    private static let ringWidth: CGFloat = 19
    private var ringViews: [StatusBarCompactRingView] = []
    private var hoverTrackingArea: NSTrackingArea?
    private var isHovered = false
    private var horizontalPadding = CGFloat(
        MenuBarCompactLayoutPreferences.defaultHorizontalPadding)
    private var ringSpacing = CGFloat(
        MenuBarCompactLayoutPreferences.defaultRingSpacing)
    func ringIndex(at x: CGFloat) -> Int? {
        guard !ringViews.isEmpty, x >= 0, x < preferredWidth else { return nil }
        let offset = x - horizontalPadding + ringSpacing / 2
        return min(ringViews.count - 1, max(0, Int(offset / (Self.ringWidth + ringSpacing))))
    }

    var preferredWidth: CGFloat {
        let count = max(1, ringViews.count)
        return horizontalPadding * 2
            + CGFloat(count) * Self.ringWidth
            + CGFloat(max(0, count - 1)) * ringSpacing
    }

    func setSnapshots(
        _ snapshots: [MenuBarSnapshot],
        codexConnectivity: CodexConnectivityState,
        paceDisplayMode: MenuBarPaceDisplayMode,
        taskWaveLayout: MenuBarTaskWaveLayout = .evenlySpaced,
        isSelfTesting: Bool,
        activeTaskCounts: [UsageProvider: Int],
        placeholderStyle: MenuBarPlaceholderStyle = .openAIConnectivity,
        horizontalPadding: Double =
            MenuBarCompactLayoutPreferences.defaultHorizontalPadding,
        ringSpacing: Double =
            MenuBarCompactLayoutPreferences.defaultRingSpacing,
        accessibilityLabel: String
    ) {
        self.horizontalPadding = CGFloat(
            MenuBarCompactLayoutPreferences.horizontalPadding(
                horizontalPadding))
        self.ringSpacing = CGFloat(
            MenuBarCompactLayoutPreferences.ringSpacing(ringSpacing))
        let displayedSnapshots = snapshots.isEmpty ? [] : snapshots
        while ringViews.count < displayedSnapshots.count {
            let ringView = StatusBarCompactRingView()
            ringViews.append(ringView)
            addSubview(ringView)
        }
        while ringViews.count > displayedSnapshots.count {
            let ringView = ringViews.removeLast()
            ringView.suspendAnimationLoops()
            ringView.removeFromSuperview()
        }

        for (ringView, snapshot) in zip(ringViews, displayedSnapshots) {
            ringView.setSnapshot(
                snapshot,
                // 占位形态要看的恰恰是 OpenAI 连通性本身，跟这个占位快照标着
                // 哪家供应商无关 —— provider 只是文案占位，不能拿来当门禁，
                // 否则占位落在非 Codex 供应商上时记号会永远停在「探测中」。
                connectivity:
                    snapshot.provider == .codex || snapshot.state == .placeholder
                        ? codexConnectivity
                        : .unknown,
                paceDisplayMode: paceDisplayMode,
                taskWaveLayout: taskWaveLayout,
                isSelfTesting: isSelfTesting,
                activeTaskCount: snapshot.waveActivity(activeTaskCounts),
                placeholderStyle: placeholderStyle,
                accessibilityLabel: snapshot.tooltip)
            ringView.setHovered(isHovered)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(accessibilityLabel)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        for (index, ringView) in ringViews.enumerated() {
            ringView.frame = NSRect(
                x: horizontalPadding
                    + CGFloat(index) * (Self.ringWidth + ringSpacing),
                y: 0,
                width: Self.ringWidth,
                height: bounds.height)
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: nil)
        addTrackingArea(trackingArea)
        hoverTrackingArea = trackingArea
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        ringViews.forEach { $0.setHovered(true) }
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        ringViews.forEach { $0.setHovered(false) }
    }

    func suspendAnimationLoops() {
        ringViews.forEach { $0.suspendAnimationLoops() }
    }

    var animationDuration: TimeInterval? {
        let hasTasks = ringViews.contains { $0.hasActiveTaskForRendering }
        let hasSelfTest = ringViews.contains { $0.isSelfTestingForRendering }
        let hasOffline = ringViews.contains { $0.isOfflineForRendering }
        if hasTasks && (hasSelfTest || hasOffline) { return 9 }
        if hasSelfTest { return 3 }
        if hasTasks { return StatusBarAnimationCadence.taskWaveDuration }
        return hasOffline ? 1 : nil
    }

    func renderedFrames(
        scale: CGFloat,
        height: CGFloat,
        showsProviderInitials: Bool = false,
        resetAlertBright: Bool? = nil
    ) -> [NSImage] {
        ringViews.forEach {
            $0.resetAlertBright = resetAlertBright
            $0.setHovered(showsProviderInitials)
        }
        defer {
            ringViews.forEach {
                $0.resetAlertBright = nil
                $0.setHovered(false)
            }
        }
        let pointSize = NSSize(width: ceil(preferredWidth), height: ceil(height))
        // Native template tint follows the menu bar (including wallpaper and
        // replica appearances), independently of the application's appearance.
        // Semantic warning colors and the self-test retain their RGB frames.
        let usesTemplate = resetAlertBright == nil && !ringViews.contains { $0.requiresSemanticColorForRendering }
        ringViews.forEach { $0.rendersTemplateMask = usesTemplate }
        defer { ringViews.forEach { $0.rendersTemplateMask = false } }
        let duration = animationDuration ?? 0
        let frameCount = resetAlertBright == nil && !showsProviderInitials && duration > 0
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            ? Int((duration * Double(StatusBarAnimationCadence.framesPerSecond)).rounded()) : 1
        // Every frame carries native 1x and Retina pixels, including when the
        // primary menu bar lives on a 1x screen. Never upscale a cached 1x frame.
        let scales = Array(Set([CGFloat(1), CGFloat(2), max(1, scale)])).sorted(by: >)
        var previousFrame: NSImage?
        let frames = (0 ..< frameCount).compactMap { frameIndex -> NSImage? in
            // Drain temporary AppKit/CoreGraphics objects per frame rather
            // than retaining an entire animation cycle's drawing temporaries.
            autoreleasepool { () -> NSImage? in
                let image = NSImage(size: pointSize)
                for scale in scales {
                    let pixelsWide = max(1, Int(ceil(pointSize.width * scale)))
                    let pixelsHigh = max(1, Int(ceil(pointSize.height * scale)))
                    guard let bitmap = NSBitmapImageRep(
                        bitmapDataPlanes: nil,
                        pixelsWide: pixelsWide,
                        pixelsHigh: pixelsHigh,
                        bitsPerSample: 8,
                        samplesPerPixel: 4,
                        hasAlpha: true,
                        isPlanar: false,
                        colorSpaceName: .deviceRGB,
                        bytesPerRow: 0,
                        bitsPerPixel: 0),
                        let context = NSGraphicsContext(bitmapImageRep: bitmap)
                    else { return nil }

                    bitmap.size = pointSize
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = context
                    // NSGraphicsContext(bitmapImageRep:) keeps an identity CTM even
                    // when the bitmap representation has a 2x logical size. Draw in
                    // points explicitly so Retina frames preserve the on-screen size
                    // of the original custom status view.
                    context.cgContext.scaleBy(x: scale, y: scale)
                    context.cgContext.clear(NSRect(origin: .zero, size: pointSize))

                    for (index, ringView) in ringViews.enumerated() {
                        let ringFrame = NSRect(
                            x: horizontalPadding
                                + CGFloat(index) * (Self.ringWidth + ringSpacing),
                            y: 0,
                            width: Self.ringWidth,
                            height: height)
                        ringView.frame = NSRect(
                            origin: .zero,
                            size: ringFrame.size)
                        ringView.setAnimationTimeForRendering(
                            Double(frameIndex) * duration / Double(frameCount))
                        context.cgContext.saveGState()
                        context.cgContext.translateBy(x: (ringFrame.minX * scale).rounded() / scale, y: 0)
                        effectiveAppearance.performAsCurrentDrawingAppearance {
                            ringView.draw(ringView.bounds)
                        }
                        context.cgContext.restoreGState()
                    }
                    NSGraphicsContext.restoreGraphicsState()

                    image.addRepresentation(bitmap)
                }
                image.isTemplate = usesTemplate
                // A wave can spend several frames in the ring's empty gap.
                // Reuse identical pixels so playback skips the native status
                // item assignment and the replica snapshots it would trigger.
                if let previousFrame, Self.samePixels(image, previousFrame) {
                    return previousFrame
                }
                previousFrame = image
                return image
            }
        }
        ringViews.forEach { $0.suspendAnimationLoops() }
        return frames
    }

    private static func samePixels(_ lhs: NSImage, _ rhs: NSImage) -> Bool {
        let left = lhs.representations
        let right = rhs.representations
        return left.count == right.count && zip(left, right).allSatisfy { a, b in
            guard let a = a as? NSBitmapImageRep, let b = b as? NSBitmapImageRep,
                  a.bytesPerRow == b.bytesPerRow, a.pixelsHigh == b.pixelsHigh,
                  let ap = a.bitmapData, let bp = b.bitmapData else { return false }
            return memcmp(ap, bp, a.bytesPerRow * a.pixelsHigh) == 0
        }
    }

#if DEBUG
    func setHoveredForTesting(_ value: Bool) {
        isHovered = value
        ringViews.forEach { $0.setHovered(value) }
    }

    var providerInitialCountForTesting: Int {
        ringViews.filter(\.isShowingProviderInitialForTesting).count
    }

    var activeTaskCountsForTesting: [Int] {
        ringViews.map(\.activeTaskCountForTesting)
    }

    /// 每个环绑定的账号（nil = 不绑定具体账号）。
    var accountKeysForTesting: [String?] {
        ringViews.map(\.accountKeyForTesting)
    }
#endif
}

/// 单一 22pt glance target。
/// 缺口中的字母标识 provider；外环显示剩余；中心上方扇形为 reserve，下方扇形为 deficit。
/// 不可用时显示红色横杠，保留最后已知额度。服务商字母始终可见。
enum MenuBarTaskEnergyMotion {
    static let waveSpanFraction: CGFloat = 0.16
    static let maximumWaveCount = 5
    static let thickWaveLineWidth: CGFloat = 1.15
    static let thinWaveLineWidth: CGFloat = 1.15
    static let thinWaveOpacityScale: CGFloat = 0.45

    static func waveCount(activeTaskCount: Int) -> Int {
        min(maximumWaveCount, max(0, activeTaskCount))
    }

    static func phase(
        basePhase: CGFloat,
        waveIndex: Int,
        waveCount: Int
    ) -> CGFloat {
        guard waveCount > 0 else { return 0 }
        let offset = CGFloat(waveIndex) / CGFloat(waveCount)
        let combined = (basePhase + offset)
            .truncatingRemainder(dividingBy: 1)
        return combined < 0 ? combined + 1 : combined
    }

    /// Counterclockwise orbit position across the complete ring. Both ends of
    /// the phase map to the same top point, so a cycle restarts without a jump.
    static func orbitPosition(phase: CGFloat) -> CGFloat {
        let normalizedPhase = phase
            .truncatingRemainder(dividingBy: 1)
        let forwardPhase = normalizedPhase < 0
            ? normalizedPhase + 1
            : normalizedPhase
        return (1 - forwardPhase).truncatingRemainder(dividingBy: 1)
    }

    /// Map a physical clockwise orbit interval to the visible quota arc.
    /// The 104-degree opening is empty space, not an instantaneous wrap point.
    static func visibleArcInterval(start: CGFloat, end: CGFloat) -> ClosedRange<CGFloat>? {
        let openingEnd = (90 - QuotaSymbolRenderer.ringStartAngle) / 360
        let visibleSpan = QuotaSymbolRenderer.ringSweepAngle / 360
        let lower = max(start, openingEnd)
        let upper = min(end, openingEnd + visibleSpan)
        guard upper > lower else { return nil }
        return max(0, (lower - openingEnd) / visibleSpan)...min(1, (upper - openingEnd) / visibleSpan)
    }

    static func waveLineWidth(
        at position: CGFloat,
        remainingFraction: CGFloat
    ) -> CGFloat {
        let normalizedPosition = position
            .truncatingRemainder(dividingBy: 1)
        let position = normalizedPosition < 0
            ? normalizedPosition + 1
            : normalizedPosition
        let remaining = min(1, max(0, remainingFraction))
        return position < remaining
            ? thickWaveLineWidth
            : thinWaveLineWidth
    }

    static func waveOpacityScale(
        at position: CGFloat,
        remainingFraction: CGFloat
    ) -> CGFloat {
        let normalized = (position.truncatingRemainder(dividingBy: 1) + 1)
            .truncatingRemainder(dividingBy: 1)
        return normalized < min(1, max(0, remainingFraction)) ? 1 : thinWaveOpacityScale
    }

    static func waveOpacity(
        clockwiseDistanceFromHead: CGFloat
    ) -> CGFloat {
        let distance = min(
            1,
            max(0, clockwiseDistanceFromHead))
        // A sublinear falloff keeps most of the tail readable at 22pt.
        // It only dissolves quickly near the very end, so the wave reads
        // as flowing energy rather than a travelling dot.
        return pow(1 - distance, 0.65)
    }
}

enum StatusBarAnimationCadence {
    // Cache full-resolution frames once per state change; playback only swaps
    // images. Smooth motion must not trade away spatial resolution or contrast.
    static let selfTestNanoseconds: UInt64 = 66_000_000
    static let framesPerSecond = 12
    static let taskWaveDuration: TimeInterval = 1.8
    // Every tick marks the status view dirty, and AppKit answers each dirty
    // status item with a full CPU-side replicant bitmap re-render. Ambient
    // loops (task wave, offline pulse) therefore redraw at 12fps — slow orbit
    // and opacity motions stay visually smooth while cutting the render storm
    // by more than half. Short-lived self-test keeps its own faster cadence.
    static let continuousNanoseconds = UInt64(1_000_000_000 / framesPerSecond)
    static let taskWaveSegmentCount = 16
}

/// 追逐队列布局的几何与节拍。仅被 `MenuBarTaskWaveLayout.chaseQueue` 使用；
/// 移除该模式时本枚举可与对应绘制分支一并删除，`.evenlySpaced` 路径不受影响。
///
/// 所有比例均以可见弧（256°，即 `drawArcSegment` 的 0...1 分数）为坐标系：
/// 波到弧端点从另一侧接续，波头永不被顶部缺口遮挡，任意任务数下全部波同时可数。
/// 防贴靠三重保障：绝对空隙下限 + 尾迹提前归零留空 + 头部恒亮珠点。
enum MenuBarTaskChaseQueueMotion {
    /// 队列总长目标（可见弧度数）：约占 256° 可见弧的一半，两侧留呼吸空间。
    static let convoyTargetDegrees: CGFloat = 127
    /// 相邻波之间的绝对空隙下限（可见弧度数，约 1.6pt @22pt 环）。
    /// 可分辨性由绝对弧长决定，因此用度数而非相对比例表达。
    static let minimumGapDegrees: CGFloat = 12
    /// 单波最大长度，与均匀分布模式的 16% 圆周（57.6°）保持一致。
    static let maximumSpanDegrees: CGFloat = 57.6
    /// 尾迹占全波长的比例：亮度在 70% 处归零，后 30% 留空参与构成接头亮度谷。
    static let visibleTailFraction: CGFloat = 0.7
    /// 头部珠点占可见尾迹的比例：恒亮加粗，且不受剩余/消耗段压暗影响。
    static let beadFraction: CGFloat = 0.5
    /// 尾迹衰减指数：陡于均匀分布的 0.65，避免长亮尾在队列里糊成一条。
    static let fadeExponent: CGFloat = 1.6
    static let beadLineWidth: CGFloat = 1.9
    static let tailLineWidth: CGFloat = 1.15

    /// 第 N 道波的波长（可见弧度数）：队列装不下时按任务数收缩，单波不放大。
    static func spanDegrees(waveCount: Int) -> CGFloat {
        guard waveCount > 1 else { return maximumSpanDegrees }
        let budget = convoyTargetDegrees
            - CGFloat(waveCount - 1) * minimumGapDegrees
        return min(maximumSpanDegrees, max(0, budget / CGFloat(waveCount)))
    }

    /// 波长与相邻空隙（可见弧 0...1 分数）。
    static func layoutFractions(waveCount: Int) -> (span: CGFloat, gap: CGFloat) {
        let sweep = CGFloat(QuotaSymbolRenderer.ringSweepAngle)
        return (
            spanDegrees(waveCount: waveCount) / sweep,
            waveCount > 1 ? minimumGapDegrees / sweep : 0
        )
    }

    /// 头到头间距（可见弧分数）：波长 + 绝对空隙。
    static func slot(waveCount: Int) -> CGFloat {
        let layout = layoutFractions(waveCount: waveCount)
        return layout.span + layout.gap
    }

    /// 尾迹亮度。d∈[0,1] 为沿可见尾迹距波头的比例：珠点区恒 1，
    /// 之后按 `fadeExponent` 陡降到 1 处归零。
    static func tailOpacity(distanceFromHead: CGFloat) -> CGFloat {
        let distance = min(1, max(0, distanceFromHead))
        guard distance > beadFraction else { return 1 }
        let fade = (distance - beadFraction) / (1 - beadFraction)
        return pow(1 - fade, fadeExponent)
    }

    /// 减弱动态时的定帧相位：队列以可见弧底部（0.5）为中心整体摆放，
    /// 不跨过 0/1 接缝，静止姿态也能数清波数。
    static func staticPhase(waveCount: Int) -> CGFloat {
        let layout = layoutFractions(waveCount: waveCount)
        let convoy = CGFloat(max(0, waveCount - 1)) * slot(waveCount: waveCount)
            + layout.span * visibleTailFraction
        let leader = 0.5 - convoy / 2
        return (1 - leader).truncatingRemainder(dividingBy: 1)
    }
}

@MainActor
final class StatusBarCompactRingView: NSView {
    let preferredWidth: CGFloat = 22
    private static let consumedStrokeAlpha: CGFloat = 0.12
    private static let activeLiveRingOpacity: CGFloat = 1
    private static let offlinePulseMinimumOpacity: CGFloat = 0.32
    private static let offlinePulseDuration: TimeInterval = 1
    private var snapshot = MenuBarSnapshot(
        provider: .codex,
        modelName: nil,
        remainingPercent: nil,
        ringPercent: nil,
        paceDeltaPercent: nil,
        ringTrend: nil,
        resetsAt: nil,
        state: .loading,
        isLowQuota: false,
        tooltip: "")
    private var connectivity: CodexConnectivityState = .unknown
    private var paceDisplayMode: MenuBarPaceDisplayMode = .staged
    private var taskWaveLayout: MenuBarTaskWaveLayout = .evenlySpaced
    private var isSelfTesting = false
    private var activeTaskCount = 0
    private var selfTestFrame: MenuBarSelfTestFrame?
    private var taskOrbitPhase: CGFloat = 0
    private var offlinePulseOpacity: CGFloat = 1
    private var offlinePulseTask: Task<Void, Never>?
    private var selfTestTask: Task<Void, Never>?
    private var taskEnergyTask: Task<Void, Never>?
    private var isHovered = false
    private var placeholderStyle: MenuBarPlaceholderStyle = .openAIConnectivity
    override var isFlipped: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    func setHovered(_ value: Bool) {
        guard value != isHovered else { return }
        isHovered = value
        needsDisplay = true
    }

    func setSnapshot(
        _ snapshot: MenuBarSnapshot,
        connectivity: CodexConnectivityState,
        paceDisplayMode: MenuBarPaceDisplayMode = .staged,
        taskWaveLayout: MenuBarTaskWaveLayout = .evenlySpaced,
        isSelfTesting: Bool = false,
        activeTaskCount: Int = 0,
        placeholderStyle: MenuBarPlaceholderStyle = .openAIConnectivity,
        accessibilityLabel: String
    ) {
        let normalizedTaskCount = max(0, activeTaskCount)
        let normalizedSelfTesting = isSelfTesting && snapshot.provider == .codex
        let stateChanged = self.snapshot != snapshot
            || self.connectivity != connectivity
            || self.paceDisplayMode != paceDisplayMode
            || self.taskWaveLayout != taskWaveLayout
            || self.isSelfTesting != normalizedSelfTesting
            || self.activeTaskCount != normalizedTaskCount
            || self.placeholderStyle != placeholderStyle

        setAccessibilityLabel(accessibilityLabel)
        guard stateChanged else { return }

        self.snapshot = snapshot
        self.connectivity = connectivity
        self.paceDisplayMode = paceDisplayMode
        self.taskWaveLayout = taskWaveLayout
        self.isSelfTesting = normalizedSelfTesting
        self.activeTaskCount = normalizedTaskCount
        self.placeholderStyle = placeholderStyle
        updateOfflinePulseAnimation()
        updateSelfTestAnimation()
        updateTaskEnergyAnimation()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let state = selfTestFrame == nil ? snapshot.state : .ready
        let percent = selfTestFrame?.ringPercent ?? snapshot.ringPercent
        let delta = selfTestFrame?.paceDeltaPercent ?? snapshot.paceDeltaPercent
        let glyph = MenuBarPaceGlyph(deltaPercent: delta, mode: paceDisplayMode)
        if state == .placeholder && !showsResetAlert {
            let rect = bounds.insetBy(dx: 1, dy: 1)
            switch placeholderStyle {
            case .openAIConnectivity:
                QuotaSymbolRenderer.drawConnectivityMark(in: rect, connectivity: connectivity)
            case .providerCount:
                QuotaSymbolRenderer.drawBrandMark(in: rect, count: snapshot.placeholderProviderCount)
            case .brandMark:
                QuotaSymbolRenderer.drawBrandMark(in: rect)
            }
            return
        }
        let status: QuotaSymbolRenderer.Status
        if isOffline { status = .offline }
        else {
            switch state {
            case .ready: status = .ready
            case .loading: status = .loading
            case .needsSetup: status = .setup
            case .unavailable: status = .unavailable
            case .failed: status = .failed
            case .placeholder: status = .unavailable
            }
        }
        // The compact button rasterizes by calling draw directly, so view alpha
        // would be lost. Composite the entire symbol once, including its wave.
        let dimmed = snapshot.isPredictedAccount == false && !isOffline && !showsResetAlert && !isSelfTesting
        let context = dimmed ? NSGraphicsContext.current?.cgContext : nil
        context?.saveGState()
        context?.setAlpha(snapshot.isAccountActive ? 0.68 : 0.40)
        context?.beginTransparencyLayer(in: bounds, auxiliaryInfo: nil)
        defer {
            context?.endTransparencyLayer()
            context?.restoreGState()
        }
        let symbolRect = bounds.insetBy(dx: 1, dy: 1)
        QuotaSymbolRenderer.draw(
            in: symbolRect, initial: snapshot.providerInitial,
            remaining: percent.map { $0 / 100 },
            signedFill: delta.map { _ in glyph.fillFraction * (glyph.direction == .deficit ? -1 : 1) },
            status: status,
            lowQuota: selfTestFrame == nil ? snapshot.isLowQuota : (percent ?? 100) <= 20,
            offlineOpacity: offlinePulseOpacity,
            liveOpacity: showsTaskEnergy ? Self.activeLiveRingOpacity : 1,
            // A self-test frame is a scripted demo of the fan, so it keeps the fan.
            trend: selfTestFrame == nil ? snapshot.ringTrend : nil,
            resetAlert: showsResetAlert, resetAlertBright: showsResetAlert && resetAlertBright == true,
            isAccountActive: snapshot.isAccountActive)
        if showsTaskEnergy && !showsResetAlert {
            let scale = min(symbolRect.width / 367, symbolRect.height / 410)
            switch taskWaveLayout {
            case .evenlySpaced:
                drawTaskEnergyWave(
                    center: NSPoint(x: bounds.midX, y: bounds.midY - 21.5 * scale),
                    radius: 155.975 * scale,
                    originFraction: (percent ?? 0) / 100,
                    alpha: 1)
            case .chaseQueue:
                drawChaseQueueWave(
                    center: NSPoint(x: bounds.midX, y: bounds.midY - 21.5 * scale),
                    radius: 155.975 * scale,
                    originFraction: (percent ?? 0) / 100,
                    alpha: 1)
            }
        }
    }

    private var isOffline: Bool {
        snapshot.provider == .codex && snapshot.state != .needsSetup && connectivity == .unreachable && !isSelfTesting
    }

    private var showsTaskEnergy: Bool {
        activeTaskCount > 0 && snapshot.state == .ready && !isOffline && !isSelfTesting
    }

    /// 减弱动态时的静止相位：均匀分布沿用历史取值，追逐队列改为
    /// 以可见弧底部为中心的定帧姿态。
    private var staticOrbitPhase: CGFloat {
        switch taskWaveLayout {
        case .evenlySpaced:
            return 0.12
        case .chaseQueue:
            return MenuBarTaskChaseQueueMotion.staticPhase(
                waveCount: MenuBarTaskEnergyMotion.waveCount(
                    activeTaskCount: activeTaskCount))
        }
    }

    // Only used while producing button images; direct AppKit/SwiftUI drawing
    // keeps its existing foreground/background colors.
    var rendersTemplateMask = false
    var resetAlertBright: Bool?
    private var showsResetAlert: Bool { snapshot.provider == .codex && resetAlertBright != nil }

    var requiresSemanticColorForRendering: Bool {
        if snapshot.state == .placeholder {
            return placeholderStyle == .openAIConnectivity && connectivity == .unreachable
        }
        return isSelfTesting || isOffline || snapshot.isLowQuota
            || snapshot.state == .failed || snapshot.state == .unavailable
    }

    var isSelfTestingForRendering: Bool { isSelfTesting }
    var isOfflineForRendering: Bool { isOffline && snapshot.state != .placeholder }

    func setAnimationTimeForRendering(_ elapsed: Double) {
        setTaskOrbitPhaseForRendering(CGFloat(elapsed / StatusBarAnimationCadence.taskWaveDuration))
        if isSelfTesting {
            selfTestFrame = .frame(elapsed: elapsed, paceDisplayMode: paceDisplayMode)
        }
        if isOffline {
            let wave = (1 + cos(elapsed * 2 * .pi / Self.offlinePulseDuration)) / 2
            offlinePulseOpacity = Self.offlinePulseMinimumOpacity
                + (1 - Self.offlinePulseMinimumOpacity) * CGFloat(wave)
        }
    }

    var hasActiveTaskForRendering: Bool { showsTaskEnergy }

    func setTaskOrbitPhaseForRendering(_ value: CGFloat) {
        taskEnergyTask?.cancel()
        taskEnergyTask = nil
        taskOrbitPhase = value
            .truncatingRemainder(dividingBy: 1)
        if taskOrbitPhase < 0 {
            taskOrbitPhase += 1
        }
    }

    private func updateSelfTestAnimation() {
        guard isSelfTesting else {
            selfTestTask?.cancel()
            selfTestTask = nil
            selfTestFrame = nil
            return
        }
        guard selfTestTask == nil else { return }

        let startTime = ProcessInfo.processInfo.systemUptime
        selfTestFrame = .frame(elapsed: 0, paceDisplayMode: paceDisplayMode)
        selfTestTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let elapsed = ProcessInfo.processInfo.systemUptime - startTime
                let displayMode = self?.paceDisplayMode ?? .staged
                self?.selfTestFrame = .frame(
                    elapsed: elapsed,
                    paceDisplayMode: displayMode)
                self?.needsDisplay = true

                let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                do {
                    try await Task.sleep(
                        nanoseconds: reduceMotion
                            ? 1_000_000_000
                            : StatusBarAnimationCadence.selfTestNanoseconds)
                } catch {
                    return
                }
            }
        }
    }

    /// Detailed-text mode hides the compact view; pause its display loops until
    /// compact mode becomes visible again without changing refresh state.
    func suspendAnimationLoops() {
        selfTestTask?.cancel()
        selfTestTask = nil
        selfTestFrame = nil
        offlinePulseTask?.cancel()
        offlinePulseTask = nil
        offlinePulseOpacity = 1
        taskEnergyTask?.cancel()
        taskEnergyTask = nil
        taskOrbitPhase = 0
    }

    private func updateTaskEnergyAnimation() {
        guard showsTaskEnergy else {
            taskEnergyTask?.cancel()
            taskEnergyTask = nil
            taskOrbitPhase = 0
            return
        }

        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            taskEnergyTask?.cancel()
            taskEnergyTask = nil
            taskOrbitPhase = staticOrbitPhase
            return
        }
        guard taskEnergyTask == nil else { return }

        let startTime = ProcessInfo.processInfo.systemUptime
        taskOrbitPhase = 0
        taskEnergyTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    taskOrbitPhase = staticOrbitPhase
                    taskEnergyTask = nil
                    needsDisplay = true
                    return
                }

                let elapsed = ProcessInfo.processInfo.systemUptime - startTime
                taskOrbitPhase = CGFloat(
                    elapsed.truncatingRemainder(
                        dividingBy: StatusBarAnimationCadence.taskWaveDuration)
                        / StatusBarAnimationCadence.taskWaveDuration)
                needsDisplay = true

                do {
                    try await Task.sleep(
                        nanoseconds: StatusBarAnimationCadence.continuousNanoseconds)
                } catch {
                    return
                }
            }
        }
    }

    private func updateOfflinePulseAnimation() {
        guard isOfflineForRendering else {
            offlinePulseTask?.cancel()
            offlinePulseTask = nil
            offlinePulseOpacity = 1
            return
        }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            offlinePulseTask?.cancel()
            offlinePulseTask = nil
            offlinePulseOpacity = 1
            return
        }
        guard offlinePulseTask == nil else { return }

        let startTime = ProcessInfo.processInfo.systemUptime
        offlinePulseOpacity = 1
        offlinePulseTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                if self == nil { return }
                if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    self?.offlinePulseOpacity = 1
                    self?.offlinePulseTask = nil
                    self?.needsDisplay = true
                    return
                }

                let elapsed = ProcessInfo.processInfo.systemUptime - startTime
                let phase = elapsed
                    .truncatingRemainder(dividingBy: Self.offlinePulseDuration)
                    / Self.offlinePulseDuration
                let wave = (1 + cos(phase * 2 * .pi)) / 2
                self?.offlinePulseOpacity = Self.offlinePulseMinimumOpacity
                    + (1 - Self.offlinePulseMinimumOpacity) * CGFloat(wave)
                self?.needsDisplay = true
                do {
                    try await Task.sleep(
                        nanoseconds: StatusBarAnimationCadence.continuousNanoseconds)
                } catch {
                    return
                }
            }
        }
    }

#if DEBUG
    var isShowingProviderInitialForTesting: Bool { true }
    var activeTaskCountForTesting: Int { activeTaskCount }
    var accountKeyForTesting: String? { snapshot.accountKey }

    func setHoveredForTesting(_ value: Bool) {
        setHovered(value)
    }

    func setOfflinePulseOpacityForTesting(_ value: CGFloat) {
        offlinePulseTask?.cancel()
        offlinePulseTask = nil
        offlinePulseOpacity = min(1, max(0, value))
        needsDisplay = true
    }

    func setTaskOrbitPhaseForTesting(_ value: CGFloat) {
        setTaskOrbitPhaseForRendering(value)
        needsDisplay = true
    }
#endif

    /// 每个活跃任务映射为一道沿完整环逆时针前进的能量波，最多五道。
    /// 光带保持在外环内部，按物理圆周运动并遮去顶部缺口。
    /// 剩余段用反差亮线、消耗段用深线；外环自身不降透明度。
    private func drawTaskEnergyWave(
        center: NSPoint,
        radius: CGFloat,
        originFraction: Double,
        alpha: CGFloat
    ) {
        let remainingFraction = min(
            1,
            max(0, CGFloat(originFraction)))
        let waveCount = MenuBarTaskEnergyMotion.waveCount(
            activeTaskCount: activeTaskCount)
        guard waveCount > 0 else { return }

        let maximumSeparatedSpan = 1
            / (CGFloat(waveCount) * 1.45)
        let waveSpan = min(
            MenuBarTaskEnergyMotion.waveSpanFraction,
            maximumSeparatedSpan)
        let segmentCount = StatusBarAnimationCadence.taskWaveSegmentCount

        for waveIndex in 0 ..< waveCount {
            let phase = MenuBarTaskEnergyMotion.phase(
                basePhase: taskOrbitPhase,
                waveIndex: waveIndex,
                waveCount: waveCount)
            let waveHead = MenuBarTaskEnergyMotion.orbitPosition(
                phase: phase)
            let waveTail = waveHead + waveSpan

            let segmentWidth = (waveTail - waveHead)
                / CGFloat(segmentCount)
            for segmentIndex in 0 ..< segmentCount {
                let start = waveHead
                    + CGFloat(segmentIndex) * segmentWidth
                let end = start + segmentWidth
                let midpoint = (start + end) / 2
                let clockwiseDistance = (midpoint - waveHead)
                    / (waveTail - waveHead)
                let waveOpacity =
                    MenuBarTaskEnergyMotion.waveOpacity(
                        clockwiseDistanceFromHead:
                            clockwiseDistance)
                drawTaskEnergyArcSegment(
                    center: center,
                    radius: radius,
                    startFraction: start,
                    endFraction: end,
                    remainingFraction: remainingFraction,
                    color: NSColor.labelColor.withAlphaComponent(
                        min(
                            1,
                            alpha
                                * waveOpacity
                                * 0.78)))
            }
        }
    }

    /// 追逐队列：全部任务波在可见弧坐标系（0...1）里首尾相接成一列，
    /// 沿环逆时针行进（与均匀分布同向）。队首领先，后续波按 slot 间距跟随；
    /// 波头为恒亮珠点，尾迹在可见段末端归零，接头处必有亮度谷。
    private func drawChaseQueueWave(
        center: NSPoint,
        radius: CGFloat,
        originFraction: Double,
        alpha: CGFloat
    ) {
        let waveCount = MenuBarTaskEnergyMotion.waveCount(
            activeTaskCount: activeTaskCount)
        guard waveCount > 0 else { return }

        let layout = MenuBarTaskChaseQueueMotion.layoutFractions(waveCount: waveCount)
        let tailSpan = layout.span * MenuBarTaskChaseQueueMotion.visibleTailFraction
        let slot = layout.span + layout.gap
        let remainingFraction = min(
            1,
            max(0, CGFloat(originFraction)))
        let segmentCount = StatusBarAnimationCadence.taskWaveSegmentCount

        for waveIndex in 0 ..< waveCount {
            // 尾迹位于波头之后（分数增大一侧）；允许跨过 1.0 接缝，
            // 由分段绘制拆开折回弧起点。
            let head = MenuBarTaskEnergyMotion.orbitPosition(phase: taskOrbitPhase)
                + CGFloat(waveIndex) * slot
            let segmentWidth = tailSpan / CGFloat(segmentCount)
            // A single continuous stroke keeps the head solid at menu-bar size.
            let beadSegments = Int(CGFloat(segmentCount) * MenuBarTaskChaseQueueMotion.beadFraction)
            drawChaseArcSegment(
                center: center, radius: radius,
                start: head, end: head + CGFloat(beadSegments) * segmentWidth,
                remainingFraction: remainingFraction, isBead: true, opacity: 1, alpha: alpha)
            for segmentIndex in beadSegments ..< segmentCount {
                let start = head + CGFloat(segmentIndex) * segmentWidth
                let distance = (CGFloat(segmentIndex) + 0.5) / CGFloat(segmentCount)
                drawChaseArcSegment(
                    center: center,
                    radius: radius,
                    start: start,
                    end: start + segmentWidth,
                    remainingFraction: remainingFraction,
                    isBead: false,
                    opacity: MenuBarTaskChaseQueueMotion.tailOpacity(
                        distanceFromHead: distance),
                    alpha: alpha)
            }
        }
    }

    /// 追逐队列的单段绘制：拆 1.0 接缝与剩余/消耗分界。
    /// 珠点不随消耗段压暗（恒亮可数），尾迹保留剩余/消耗的明暗语境。
    private func drawChaseArcSegment(
        center: NSPoint,
        radius: CGFloat,
        start: CGFloat,
        end: CGFloat,
        remainingFraction: CGFloat,
        isBead: Bool,
        opacity: CGFloat,
        alpha: CGFloat
    ) {
        guard opacity > 0.001 else { return }
        var cursor = start
        while cursor < end - 0.000_001 {
            let revolution = floor(cursor)
            let pieceEnd = min(end, revolution + 1)
            let pieceStart = cursor - revolution
            let pieceFinish = pieceEnd - revolution

            var boundaries = [pieceStart, pieceFinish]
            if remainingFraction > pieceStart + 0.000_001,
               remainingFraction < pieceFinish - 0.000_001 {
                boundaries.insert(remainingFraction, at: 1)
            }
            for (start, end) in zip(boundaries, boundaries.dropFirst()) {
                let midpoint = (start + end) / 2
                let consumed = midpoint >= remainingFraction
                let base = consumed ? NSColor.labelColor : NSColor.windowBackgroundColor
                let dimming: CGFloat = consumed && !isBead
                    ? MenuBarTaskEnergyMotion.thinWaveOpacityScale
                    : 1
                drawArcSegment(
                    center: center,
                    radius: radius,
                    startFraction: start,
                    endFraction: end,
                    color: base.withAlphaComponent(
                        min(1, alpha * opacity * dimming * (isBead ? 1 : 0.78))),
                    cutsOutTemplate: !consumed,
                    lineWidth: isBead
                        ? MenuBarTaskChaseQueueMotion.beadLineWidth
                        : MenuBarTaskChaseQueueMotion.tailLineWidth)
            }
            cursor = pieceEnd
        }
    }

    private func drawTaskEnergyArcSegment(
        center: NSPoint,
        radius: CGFloat,
        startFraction: CGFloat,
        endFraction: CGFloat,
        remainingFraction: CGFloat,
        color: NSColor
    ) {
        var cursor = startFraction
        while cursor < endFraction - 0.000_001 {
            let revolution = floor(cursor)
            let revolutionEnd = revolution + 1
            let pieceEnd = min(endFraction, revolutionEnd)
            guard let visible = MenuBarTaskEnergyMotion.visibleArcInterval(
                start: cursor - revolution, end: pieceEnd - revolution) else {
                cursor = pieceEnd
                continue
            }
            let normalizedStart = visible.lowerBound
            let normalizedEnd = visible.upperBound

            var boundaries = [normalizedStart, normalizedEnd]
            if remainingFraction > normalizedStart + 0.000_001,
               remainingFraction < normalizedEnd - 0.000_001 {
                boundaries.insert(remainingFraction, at: 1)
            }
            for (start, end) in zip(boundaries, boundaries.dropFirst()) {
                let midpoint = (start + end) / 2
                let opacityScale =
                    MenuBarTaskEnergyMotion.waveOpacityScale(
                        at: midpoint,
                        remainingFraction: remainingFraction)
                drawArcSegment(
                    center: center,
                    radius: radius,
                    startFraction: start,
                    endFraction: end,
                    color: (midpoint < remainingFraction ? NSColor.windowBackgroundColor : NSColor.labelColor)
                        .withAlphaComponent(color.alphaComponent * opacityScale),
                    cutsOutTemplate: midpoint < remainingFraction,
                    lineWidth: MenuBarTaskEnergyMotion.waveLineWidth(
                        at: midpoint,
                        remainingFraction: remainingFraction))
            }
            cursor = pieceEnd
        }
    }

    private func drawArcSegment(
        center: NSPoint,
        radius: CGFloat,
        startFraction: CGFloat,
        endFraction: CGFloat,
        color: NSColor,
        cutsOutTemplate: Bool = false,
        lineWidth: CGFloat
    ) {
        guard endFraction > startFraction else { return }
        let path = NSBezierPath()
        path.appendArc(
            withCenter: center,
            radius: radius,
            startAngle: QuotaSymbolRenderer.ringStartAngle - QuotaSymbolRenderer.ringSweepAngle * startFraction,
            endAngle: QuotaSymbolRenderer.ringStartAngle - QuotaSymbolRenderer.ringSweepAngle * endFraction,
            clockwise: true)
        path.lineWidth = lineWidth
        path.lineCapStyle = .butt
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        if rendersTemplateMask && cutsOutTemplate {
            // A template ignores RGB. Erase the wave's alpha instead of painting
            // a background-colored stroke that would become solid foreground.
            NSGraphicsContext.current?.cgContext.setBlendMode(.destinationOut)
        }
        color.setStroke()
        path.stroke()
    }


}

/// 两行 NSTextField 容器。直接 addSubview 到 NSStatusBarButton。
@MainActor
private final class StatusBarTwoLineView: NSView {
    private let line1Field = NSTextField(labelWithString: "...")
    private let line2Field = NSTextField(labelWithString: "")
    private let horizontalPadding: CGFloat = 4
    private let minimumWidth: CGFloat = 24

    private let font: NSFont = {
        // 9pt 偏小被截；用 10pt 跟 codexbar 看起来更接近
        NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .medium)
    }()

    var preferredWidth: CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let line1Width = (line1Field.stringValue as NSString).size(withAttributes: attributes).width
        let line2Width = (line2Field.stringValue as NSString).size(withAttributes: attributes).width
        return max(minimumWidth, ceil(max(line1Width, line2Width) + horizontalPadding * 2))
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setUpLabels()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUpLabels()
    }

    private func setUpLabels() {
        wantsLayer = false
        addSubview(line1Field)
        addSubview(line2Field)
        for label in [line1Field, line2Field] {
            label.font = font
            label.textColor = .labelColor
            label.backgroundColor = .clear
            label.drawsBackground = false
            label.isBordered = false
            label.isEditable = false
            label.isSelectable = false
            label.cell?.lineBreakMode = .byClipping
            label.alignment = .left
        }
    }

    override func layout() {
        super.layout()
        // 两行：上半行 / 下半行；按 frame 高度均分
        let lineHeight = bounds.height / 2
        let textWidth = max(0, bounds.width - horizontalPadding * 2)
        line1Field.frame = NSRect(x: horizontalPadding, y: lineHeight, width: textWidth, height: lineHeight)
        line2Field.frame = NSRect(x: horizontalPadding, y: 0, width: textWidth, height: lineHeight)
    }

    func setLine1(_ text: String) {
        line1Field.stringValue = text
    }

    func setLine2(_ text: String) {
        line2Field.stringValue = text
    }

}
