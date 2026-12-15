import Foundation
import Observation

/// 右键 Clash 面板中的分区。
enum ClashPanelSection: String, Codable, CaseIterable, Sendable {
    case accounts
    case routes
    case connections
}

/// 右键面板两个 OpenAI 分区（routes / connections）的折叠状态。
///
/// 「跟随运行中的应用」开启时由 Codex 的运行状态自动对齐；用户手动点击
/// 写入同一集合，最后一次操作生效。面板重开与 App 重启后保持。
@MainActor
@Observable
final class ClashPanelDisplayStore {
    static let storageKey = "clashPanelDisplayPreferences"
    private static let magpieAccountsExpandedKey = "magpieRememberedAccountsExpanded"

    private(set) var collapsedSections: Set<ClashPanelSection>
    private(set) var magpieAccountsExpanded: Bool

    /// 面板可用的最大高度（锚点所在屏幕可用高度的 90%）。
    /// 由 ClashRoutePopoverController 在展示 / 重排时写入，不持久化；
    /// nil 表示尚未测定（预览、测试），按内容自然高度求解。
    var panelMaximumHeight: CGFloat?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        magpieAccountsExpanded = defaults.bool(forKey: Self.magpieAccountsExpandedKey)
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(
                Set<ClashPanelSection>.self,
                from: data) {
            collapsedSections = decoded
        } else {
            // 路由列表只在 OpenAI 不可达时自动展开；首次使用不占右键面板空间。
            collapsedSections = [.routes]
        }
    }

    var isRoutesCollapsed: Bool {
        collapsedSections.contains(.routes)
    }

    var isAccountsCollapsed: Bool {
        collapsedSections.contains(.accounts)
    }

    func accountsCollapsed(magpieManaged: Bool) -> Bool {
        magpieManaged ? !magpieAccountsExpanded : isAccountsCollapsed
    }

    func toggleAccounts(magpieManaged: Bool) {
        if magpieManaged {
            magpieAccountsExpanded.toggle()
            defaults.set(magpieAccountsExpanded, forKey: Self.magpieAccountsExpandedKey)
        } else {
            toggle(.accounts)
        }
    }

    var isConnectionsCollapsed: Bool {
        collapsedSections.contains(.connections)
    }

    /// 用户手动点击分区标题，或自动对齐写入；变化时持久化。
    func setCollapsed(_ collapsed: Bool, section: ClashPanelSection) {
        var updated = collapsedSections
        if collapsed {
            updated.insert(section)
        } else {
            updated.remove(section)
        }
        guard updated != collapsedSections else { return }
        collapsedSections = updated
        persist()
    }

    func toggle(_ section: ClashPanelSection) {
        setCollapsed(!collapsedSections.contains(section), section: section)
    }

    /// 跟随运行中的应用开启时，只让连接监控区跟随 Codex 运行状态。
    /// 路由区由 OpenAI 连通性决定：默认收起，探测不可达才自动展开。
    func alignWithCodexPresence(
        isRunning: Bool,
        followRunningAppsEnabled: Bool
    ) {
        guard followRunningAppsEnabled else { return }
        setCollapsed(!isRunning, section: .connections)
    }

    /// OpenAI 连通性异常时露出路由选择器，恢复后回到默认收起状态。
    /// `.unknown` 不视为故障，避免启动探测尚未完成时闪现展开。
    func alignRoutesWithConnectivity(_ state: CodexConnectivityState) {
        setCollapsed(state != .unreachable, section: .routes)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(collapsedSections) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
