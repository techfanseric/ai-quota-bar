import Foundation

/// 右键面板「Codex 账号」分区与账号切换服务的全部文案。
extension AppLanguage {
    // MARK: - 配额行

    /// 行内紧凑摘要（备份行文字区约 120pt，必须最短）：
    /// 英文「5h 68%→16:41 · wk 41%→09/29」，中文「5h 68%→16:41 · 周 41%→09/29」。
    /// 极端情况下由 minimumScaleFactor 收缩，不允许省略号。
    func codexAccountsQuotaShort(percent: Int, resetText: String) -> String {
        switch self {
        case .english: return "5h \(percent)%→\(resetText)"
        case .simplifiedChinese: return "5h \(percent)%→\(resetText)"
        }
    }

    func codexAccountsQuotaWeekly(percent: Int, resetText: String) -> String {
        switch self {
        case .english: return "wk \(percent)%→\(resetText)"
        case .simplifiedChinese: return "周 \(percent)%→\(resetText)"
        }
    }

    func codexAccountsQuotaSeparator() -> String {
        switch self {
        case .english: return " · "
        case .simplifiedChinese: return " · "
        }
    }

    /// 行内紧凑摘要里「明天」的前缀（悬停提示里有完整日期）。
    func codexAccountsTomorrowPrefix() -> String {
        switch self {
        case .english: return "tmr "
        case .simplifiedChinese: return "明天 "
        }
    }

    /// 悬停提示用完整表述：「5h 68%，resets 16:31；Weekly 41%，resets 09/28 14:00（captured 13:20）」。
    func codexAccountsQuotaDetail(
        shortRemaining: Int,
        shortReset: String,
        longRemaining: Int?,
        longReset: String?,
        capturedAt: String
    ) -> String {
        switch self {
        case .english:
            var parts = ["5h \(shortRemaining)% resets \(shortReset)"]
            if let longRemaining, let longReset {
                parts.append("Weekly \(longRemaining)% resets \(longReset)")
            }
            return parts.joined(separator: "; ") + " · captured " + capturedAt
        case .simplifiedChinese:
            var parts = ["5h 剩 \(shortRemaining)%，\(shortReset) 重置"]
            if let longRemaining, let longReset {
                parts.append("周 剩 \(longRemaining)%，\(longReset) 重置")
            }
            return parts.joined(separator: "；") + "（抓取于 \(capturedAt)）"
        }
    }

    func codexAccountsQuotaCapturedAt(_ text: String) -> String {
        switch self {
        case .english: return "Quota captured %@".replacingOccurrences(of: "%@", with: text)
        case .simplifiedChinese: return "配额抓取于 %@".replacingOccurrences(of: "%@", with: text)
        }
    }

    // MARK: - 分区 UI（原有文案）

    func codexAccountsSectionTitle() -> String {
        switch self {
        case .english: return "Codex accounts"
        case .simplifiedChinese: return "Codex 账号"
        }
    }

    func codexAccountsMagpieManagementTitle() -> String {
        switch self {
        case .english: return "Codex is configured to use Magpie. Switch accounts in Magpie."
        case .simplifiedChinese: return "Codex 已配置 Magpie，请在 Magpie 中切换账号。"
        }
    }

    func codexAccountsRememberedCount(_ count: Int?) -> String {
        switch self {
        case .english:
            guard let count else { return "Saved account count unavailable" }
            return count == 1 ? "1 account saved by this app" : "\(count) accounts saved by this app"
        case .simplifiedChinese:
            guard let count else { return "暂时无法读取已记住的账号数" }
            return "本应用已记住 \(count) 个账号"
        }
    }

    func codexAccountsMagpieSummary(_ count: Int?) -> String {
        switch self {
        case .english: return count.map { "Magpie · \($0) saved" } ?? "Magpie · Count unavailable"
        case .simplifiedChinese: return count.map { "Magpie · 已记住 \($0) 个" } ?? "Magpie · 数量未知"
        }
    }

    func codexAccountsUnnamed(_ shortID: String) -> String {
        switch self {
        case .english: return "Account \(shortID)"
        case .simplifiedChinese: return "账号 \(shortID)"
        }
    }

    func codexAccountsCurrentBadge() -> String {
        switch self {
        case .english: return "Current"
        case .simplifiedChinese: return "当前"
        }
    }

    func codexAccountsNotLoggedIn() -> String {
        switch self {
        case .english: return "Not logged in"
        case .simplifiedChinese: return "未登录"
        }
    }

    func codexAccountsAPIKeyMode() -> String {
        switch self {
        case .english: return "API key mode"
        case .simplifiedChinese: return "API Key 模式"
        }
    }

    func codexAccountsUnrecognizedFile() -> String {
        switch self {
        case .english: return "Unrecognized"
        case .simplifiedChinese: return "无法识别"
        }
    }

    func codexAccountsSwitchButtonTitle() -> String {
        switch self {
        case .english: return "Switch"
        case .simplifiedChinese: return "切换"
        }
    }

    func codexAccountsLoginNewButtonTitle() -> String {
        switch self {
        case .english: return "Log in a new account"
        case .simplifiedChinese: return "登录新账号"
        }
    }

    func codexAccountsCancelButtonTitle() -> String {
        switch self {
        case .english: return "Cancel"
        case .simplifiedChinese: return "取消"
        }
    }

    func codexAccountsRenameAccessibilityLabel() -> String {
        switch self {
        case .english: return "Rename account backup"
        case .simplifiedChinese: return "重命名账号备份"
        }
    }

    func codexAccountsDeleteAccessibilityLabel() -> String {
        switch self {
        case .english: return "Delete account backup"
        case .simplifiedChinese: return "删除账号备份"
        }
    }

    func codexAccountsRenamePlaceholder() -> String {
        switch self {
        case .english: return "Account name"
        case .simplifiedChinese: return "账号名称"
        }
    }

    func codexAccountsDeleteConfirmationTitle(_ label: String) -> String {
        switch self {
        case .english: return "Delete backup “\(label)”?"
        case .simplifiedChinese: return "删除备份“\(label)”？"
        }
    }

    func codexAccountsDeleteConfirmationMessage() -> String {
        switch self {
        case .english:
            return "The backup moves to the Trash. Switching back to this account later requires logging in again."
        case .simplifiedChinese:
            return "备份会移到废纸篓；之后想切回该账号需要重新登录。"
        }
    }

    func codexAccountsDeleteConfirmationButton() -> String {
        switch self {
        case .english: return "Delete"
        case .simplifiedChinese: return "删除"
        }
    }

    func codexAccountsLegacyImportTitle(_ fileName: String) -> String {
        switch self {
        case .english: return "Found legacy backup \(fileName)"
        case .simplifiedChinese: return "发现旧备份 \(fileName)"
        }
    }

    func codexAccountsLegacyImportButton() -> String {
        switch self {
        case .english: return "Import"
        case .simplifiedChinese: return "导入"
        }
    }

    func codexAccountsRefreshAccessibilityLabel() -> String {
        switch self {
        case .english: return "Refresh accounts"
        case .simplifiedChinese: return "刷新账号列表"
        }
    }

    /// 手动模式横幅：指引必须明确「菜单 Quit（⌘Q）」且不是登出（Log out）。
    func codexAccountsPendingManualBanner(desktopAppRunning: Bool, cliRunning: Bool) -> String {
        switch self {
        case .english:
            switch (desktopAppRunning, cliRunning) {
            case (true, true):
                return "Choose Quit (⌘Q) in the ChatGPT menu — not Log out — and quit the codex CLI. The switch finishes automatically."
            case (true, false):
                return "Choose Quit (⌘Q) in the ChatGPT menu — not Log out. The switch finishes automatically after the quit."
            case (false, true):
                return "Quit the running codex CLI — the switch finishes automatically."
            case (false, false):
                return "Finishing automatically…"
            }
        case .simplifiedChinese:
            switch (desktopAppRunning, cliRunning) {
            case (true, true):
                return "请在 ChatGPT 菜单选择「退出」（⌘Q）——不是「登出」，再退出 codex 命令行；之后自动完成切换"
            case (true, false):
                return "请在 ChatGPT 菜单选择「退出」（⌘Q）——注意不是「登出」；正常退出后将自动完成切换"
            case (false, true):
                return "退出正在运行的 codex 命令行后将自动完成切换"
            case (false, false):
                return "正在自动完成切换…"
            }
        }
    }

    /// 自动模式横幅：桌面版由应用代为正常退出，CLI 仍需手动。
    func codexAccountsPendingAutoBanner(desktopAppRunning: Bool, cliRunning: Bool) -> String {
        switch self {
        case .english:
            switch (desktopAppRunning, cliRunning) {
            case (true, true):
                return "Quitting ChatGPT automatically… quit the codex CLI by hand; the switch then finishes automatically."
            case (true, false):
                return "Quitting ChatGPT automatically (normal ⌘Q-style quit)… the switch finishes right after."
            case (false, true):
                return "Quit the running codex CLI — the switch finishes automatically."
            case (false, false):
                return "Finishing automatically…"
            }
        case .simplifiedChinese:
            switch (desktopAppRunning, cliRunning) {
            case (true, true):
                return "正在自动正常退出 ChatGPT…codex 命令行请手动退出，之后自动完成切换"
            case (true, false):
                return "正在自动正常退出 ChatGPT（等同 ⌘Q）…完全退出后自动完成切换"
            case (false, true):
                return "退出正在运行的 codex 命令行后将自动完成切换"
            case (false, false):
                return "正在自动完成切换…"
            }
        }
    }

    /// 横幅内的一键切换入口。
    func codexAccountsSwitchToAutoAction() -> String {
        switch self {
        case .english: return "Switch to auto mode"
        case .simplifiedChinese: return "切换至自动模式"
        }
    }

    // MARK: - 设置：退出方式

    func codexAccountSwitchExitModeLabel() -> String {
        switch self {
        case .english: return "Quitting ChatGPT during account switches"
        case .simplifiedChinese: return "账号切换时退出 ChatGPT 的方式"
        }
    }

    func codexAccountSwitchExitModeHelp() -> String {
        switch self {
        case .english:
            return "Manual: the panel guides you to choose Quit (⌘Q) — not Log out — and finishes the switch once the app quits. Automatic: the app brings ChatGPT forward and performs the same normal quit for you, then relaunches it after a random 1–2 s pause so the rhythm stays unremarkable. The codex CLI always needs a manual quit."
        case .simplifiedChinese:
            return "手动：面板指引你用菜单「退出」（⌘Q）正常退出（不是「登出」），退出后自动完成切换。自动：应用会把 ChatGPT 激活到前台并执行同样的正常退出（等同 ⌘Q，不产生异常退出记录），完全退出后随机等待 1–2 秒再重启，尽量拟人。codex 命令行始终需要手动退出。"
        }
    }

    func codexAccountSwitchExitModeDisplayName(_ mode: CodexAccountSwitchExitMode) -> String {
        switch self {
        case .english:
            switch mode {
            case .manual: return "Manual (default)"
            case .automatic: return "Automatic quit"
            }
        case .simplifiedChinese:
            switch mode {
            case .manual: return "手动（默认）"
            case .automatic: return "自动退出"
            }
        }
    }

    // MARK: - 通知

    func codexAccountsSwitchNotificationTitle() -> String {
        switch self {
        case .english: return "Codex account switched"
        case .simplifiedChinese: return "Codex 账号已切换"
        }
    }

    func codexAccountsSwitchNotificationBody(_ label: String) -> String {
        switch self {
        case .english: return "Now using %@. Opening ChatGPT for you.".replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "当前账号：%@，正在为你打开 ChatGPT。".replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsLoginNewNotificationTitle() -> String {
        switch self {
        case .english: return "Ready for a new Codex login"
        case .simplifiedChinese: return "可以登录新的 Codex 账号了"
        }
    }

    func codexAccountsLoginNewNotificationBody(previousLabel: String?) -> String {
        switch self {
        case .english:
            if let previousLabel {
                return "Previous account %@ is saved in the pool. Log in inside ChatGPT."
                    .replacingOccurrences(of: "%@", with: previousLabel)
            }
            return "Log in inside ChatGPT; the new account becomes the current one."
        case .simplifiedChinese:
            if let previousLabel {
                return "原账号 %@ 已存入账号池，请在 ChatGPT 中登录新账号。"
                    .replacingOccurrences(of: "%@", with: previousLabel)
            }
            return "请在 ChatGPT 中登录新账号，登录后即成为当前账号。"
        }
    }

    // MARK: - 面板状态行

    func codexAccountsStatusSwitched(_ label: String) -> String {
        switch self {
        case .english: return "Switched to %@.".replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "已切换到 %@。".replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsStatusSwitchFailed(_ label: String, _ reason: String) -> String {
        switch self {
        case .english: return "Could not switch to \(label): \(reason)"
        case .simplifiedChinese: return "切换到 \(label) 失败：\(reason)"
        }
    }

    func codexAccountsStatusAlreadyCurrent(_ label: String) -> String {
        switch self {
        case .english: return "%@ is already the active account.".replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "%@ 已经是当前账号。".replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsStatusStashed(_ label: String) -> String {
        switch self {
        case .english: return "Saved %@ to the account pool.".replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "已将 %@ 存入账号池。".replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsStatusPendingCancelled() -> String {
        switch self {
        case .english: return "Switch cancelled."
        case .simplifiedChinese: return "已取消切换。"
        }
    }

    func codexAccountsStatusImported(_ label: String) -> String {
        switch self {
        case .english: return "Imported %@.".replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "已导入 %@。".replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsStatusImportAlreadyInPool(_ label: String) -> String {
        switch self {
        case .english: return "This account is already in the pool as %@."
            .replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "该账号已在账号池中（%@），未重复导入。"
            .replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsStatusImportNotLoggedIn() -> String {
        switch self {
        case .english: return "That file is not a logged-in auth backup."
        case .simplifiedChinese: return "该文件不是已登录的 auth 备份。"
        }
    }

    func codexAccountsStatusRenamed() -> String {
        switch self {
        case .english: return "Backup renamed."
        case .simplifiedChinese: return "备份已重命名。"
        }
    }

    func codexAccountsStatusDeleted(_ label: String) -> String {
        switch self {
        case .english: return "Deleted backup %@.".replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "已删除备份 %@。".replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsStatusTargetMissing(_ label: String) -> String {
        switch self {
        case .english: return "Backup %@ no longer exists.".replacingOccurrences(of: "%@", with: label)
        case .simplifiedChinese: return "备份 %@ 已不存在。".replacingOccurrences(of: "%@", with: label)
        }
    }

    func codexAccountsStatusOperationFailed(_ reason: String) -> String {
        switch self {
        case .english: return "Operation failed: %@".replacingOccurrences(of: "%@", with: reason)
        case .simplifiedChinese: return "操作失败：%@".replacingOccurrences(of: "%@", with: reason)
        }
    }

    /// 外部工具改了 auth.json 的登录账号时的状态行。
    func codexAccountsStatusExternalSwitch(from: String?, to: String?) -> String {
        switch self {
        case .english:
            let from = from ?? "the previous account"
            let to = to ?? "another account"
            return "\(from) → \(to). Signed in outside this app — a gateway like magpie may have switched accounts."
        case .simplifiedChinese:
            let from = from ?? "原账号"
            let to = to ?? "其他账号"
            return "\(from) → \(to)。登录态被外部工具改写（可能是 magpie 之类的网关切了账号）。"
        }
    }

    /// 面板里「外部切换」那一行的标题。
    func codexAccountsExternalSwitchTitle() -> String {
        switch self {
        case .english: return "Signed in outside this app"
        case .simplifiedChinese: return "登录态被外部改写"
        }
    }

    /// 面板里「外部切换」那一行的详情：谁换走了、换上了谁。
    func codexAccountsExternalSwitchDetail(from: String?, to: String?) -> String {
        switch self {
        case .english:
            let from = from ?? "previous account"
            let to = to ?? "another account"
            return "\(from) → \(to)"
        case .simplifiedChinese:
            let from = from ?? "原账号"
            let to = to ?? "其他账号"
            return "\(from) → \(to)"
        }
    }
}
