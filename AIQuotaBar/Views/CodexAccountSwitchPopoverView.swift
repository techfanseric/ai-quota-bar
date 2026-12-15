import SwiftUI

/// 右键面板「Codex 账号」分区：列出 auth.json 当前账号与账号池备份，
/// 免登录切换、登录新账号、重命名 / 删除 / 导入备份。
@MainActor
struct CodexAccountSwitchPopoverView: View {
    @AppStorage(MenuAccountPrivacy.storageKey) private var masksMenuAccounts = false
    @Bindable var store: CodexAuthAccountStore
    let isCollapsed: Bool
    let onToggleCollapse: () -> Void
    var language: AppLanguage = .current

    @State private var renamingLabel: String?
    @State private var renameText = ""
    @State private var deleteCandidate: CodexStashedAccount?

    var body: some View {
        VStack(spacing: 0) {
            header
            if !isCollapsed {
                Divider()
                if store.isMagpieAccountSwitchingManaged {
                    magpieContent
                } else {
                    content
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 5) {
            Button(action: onToggleCollapse) {
                HStack(spacing: 5) {
                    Image(
                        systemName: isCollapsed
                            ? "chevron.right" : "chevron.down"
                    )
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 9)

                    Text(language.codexAccountsSectionTitle())
                        .font(.system(size: 13, weight: .semibold))

                    if store.isMagpieAccountSwitchingManaged {
                        Spacer(minLength: 4)
                        Text(language.codexAccountsMagpieSummary(store.rememberedAccountCount))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !store.isMagpieAccountSwitchingManaged {
                Spacer(minLength: 8)
            }
            if !isCollapsed && !store.isMagpieAccountSwitchingManaged {
                Button {
                    store.refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel(
                    Text(language.codexAccountsRefreshAccessibilityLabel()))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 30)
    }

    // MARK: - 内容

    private var magpieContent: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 8) {
                if let accounts = store.rememberedAccounts {
                    CodexRememberedAccountList(accounts: accounts, language: language, masked: masksMenuAccounts)
                }
                Text(language.codexAccountsMagpieManagementTitle())
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var content: some View {
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                if store.pendingRequest != nil {
                    pendingBanner
                    Divider()
                        .padding(.leading, 42)
                }

                currentRow

                if let change = store.lastExternalAccountChange {
                    Divider()
                        .padding(.leading, 42)
                    externalChangeRow(change)
                }

                ForEach(store.stashedAccounts) { stash in
                    Divider()
                        .padding(.leading, 42)
                    stashRow(stash)
                }

                ForEach(store.legacyBackupFileNames, id: \.self) { fileName in
                    Divider()
                        .padding(.leading, 42)
                    legacyRow(fileName)
                }

                Divider()
                    .padding(.leading, 42)
                loginNewRow

                if let message = store.statusMessage {
                    Divider()
                        .padding(.leading, 42)
                    statusRow(message)
                }
            }
        }
        .frame(maxHeight: .infinity)
        .confirmationDialog(
            deleteCandidate.map {
                language.codexAccountsDeleteConfirmationTitle(accountDisplay($0.label))
            } ?? "",
            isPresented: Binding(
                get: { deleteCandidate != nil },
                set: { if !$0 { deleteCandidate = nil } }),
            titleVisibility: .visible
        ) {
            Button(
                language.codexAccountsDeleteConfirmationButton(),
                role: .destructive
            ) {
                if let candidate = deleteCandidate {
                    store.deleteStashedAccount(candidate.label)
                }
                deleteCandidate = nil
            }
            Button(language.codexAccountsCancelButtonTitle(), role: .cancel) {
                deleteCandidate = nil
            }
        } message: {
            Text(language.codexAccountsDeleteConfirmationMessage())
        }
    }

    // MARK: - 当前账号行

    private var currentRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 12))
                .foregroundStyle(Color.green)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 1) {
                Text(currentAccountTitle)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                Text(language.codexAccountsCurrentBadge())
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if store.currentQuotaSnapshot != nil {
                    quotaText(store.currentQuotaSnapshot!)
                }
            }

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 14)
        .frame(height: ClashPopoverLayout.accountRowHeight)
    }

    private var currentAccountTitle: String {
        switch store.currentStatus {
        case let .chatgptLogin(login):
            return login.email.map(accountDisplay) ?? language.codexAccountsUnrecognizedFile()
        case .unauthenticated:
            return language.codexAccountsNotLoggedIn()
        case .apiKeyMode:
            return language.codexAccountsAPIKeyMode()
        case .unreadable:
            return language.codexAccountsNotLoggedIn()
        }
    }

    // MARK: - 外部切换行

    /// 外部工具（magpie 这类网关）改写了 auth.json 的登录账号。
    /// 把「谁换走了、换上了谁」说出来，而不是让当前账号凭空变一个。
    private func externalChangeRow(_ change: CodexExternalAccountChange) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(.orange)
                .frame(width: 18)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 1) {
                Text(language.codexAccountsExternalSwitchTitle())
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(language.codexAccountsExternalSwitchDetail(
                    from: change.previousEmail.map(accountDisplay), to: change.email.map(accountDisplay)))
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(language.codexAccountsStatusExternalSwitch(
                        from: change.previousEmail.map(accountDisplay), to: change.email.map(accountDisplay)))
            }

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
    }

    // MARK: - 备份行

    private func stashRow(_ stash: CodexStashedAccount) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 12))
                .foregroundStyle(stash.isLoggedIn ? Color.secondary : Color.orange)
                .frame(width: 18)

            if isRenaming(stash) && !masksMenuAccounts {
                TextField(
                    language.codexAccountsRenamePlaceholder(),
                    text: $renameText
                )
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .onSubmit { commitRename(stash) }

                Button {
                    renamingLabel = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    // 重命名按钮直接跟在名称后面，示意更明确；
                    // 切换 / 删除保持在行尾。
                    HStack(spacing: 4) {
                        Text(accountDisplay(stash.label))
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)

                        Button {
                            beginRename(stash)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .buttonStyle(.plain)
                        .disabled(masksMenuAccounts)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(
                            Text(language.codexAccountsRenameAccessibilityLabel()))
                    }

                    Text(subtitle(for: stash))
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)

                    if let quota = stash.quota {
                        quotaText(quota)
                    }
                }

                Spacer(minLength: 8)

                if stash.isLoggedIn {
                    Button(language.codexAccountsSwitchButtonTitle()) {
                        store.requestSwitch(to: stash.label)
                    }
                    .controlSize(.mini)
                    .buttonStyle(.borderless)
                }

                Button {
                    deleteCandidate = stash
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 9, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel(
                    Text(language.codexAccountsDeleteAccessibilityLabel()))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: ClashPopoverLayout.accountRowHeight)
    }

    private func subtitle(for stash: CodexStashedAccount) -> String {
        switch stash.status {
        case let .chatgptLogin(login):
            return login.email.map(accountDisplay) ?? language.codexAccountsUnrecognizedFile()
        case .unauthenticated:
            return language.codexAccountsNotLoggedIn()
        case .apiKeyMode:
            return language.codexAccountsAPIKeyMode()
        case .unreadable:
            return language.codexAccountsUnrecognizedFile()
        }
    }

    // MARK: - 配额行

    /// 单行紧凑摘要：「5h 68%→16:41 · wk 41%→09/29」。
    /// minimumScaleFactor 兜底：任何语言/数据组合下都不允许出现省略号。
    private func quotaLine(_ quota: CodexAccountQuotaSnapshot) -> String? {
        guard let short = quota.shortRemainingPercent else { return nil }
        var parts = [language.codexAccountsQuotaShort(
            percent: short,
            resetText: quota.shortResetsAt.map(resetTimeText) ?? "—")]
        if let long = quota.longRemainingPercent {
            parts.append(language.codexAccountsQuotaWeekly(
                percent: long,
                resetText: quota.longResetsAt.map(resetTimeText) ?? "—"))
        }
        return parts.joined(separator: language.codexAccountsQuotaSeparator())
    }

    private func quotaText(_ quota: CodexAccountQuotaSnapshot) -> some View {
        Group {
            if let line = quotaLine(quota) {
                Text(line)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .allowsTightening(true)
                    .minimumScaleFactor(0.85)
                    .help(quotaTooltip(quota))
            }
        }
    }

    private func quotaTooltip(_ quota: CodexAccountQuotaSnapshot) -> String {
        language.codexAccountsQuotaDetail(
            shortRemaining: quota.shortRemainingPercent ?? 0,
            shortReset: quota.shortResetsAt.map(fullTimeText) ?? "—",
            longRemaining: quota.longRemainingPercent,
            longReset: quota.longResetsAt.map(fullTimeText),
            capturedAt: fullTimeText(quota.capturedAt))
    }

    /// 当天只显示时刻，跨天显示日期（完整日期+时间在悬停提示里）。
    /// 备份行右侧按钮挤压了文字区，行内摘要必须保持最短。
    private func resetTimeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: date)
        }
        if Calendar.current.isDateInTomorrow(date) {
            formatter.dateFormat = "'\(AppLanguage.current.codexAccountsTomorrowPrefix())'HH:mm"
            return formatter.string(from: date)
        }
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: date)
    }

    /// 悬停提示用的完整时间。
    private func fullTimeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MM/dd HH:mm"
        return formatter.string(from: date)
    }

    // MARK: - 待接力横幅

    private var pendingBanner: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.mini)

            Text(pendingBannerText)
                .font(.system(size: 9))
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            // 手动模式下提供就地切换：改完立即重估，自动退出马上接管。
            if store.exitMode == .manual,
               store.pendingBlockers.contains(.desktopApp) {
                Button(language.codexAccountsSwitchToAutoAction()) {
                    store.exitMode = .automatic
                }
                .controlSize(.mini)
                .buttonStyle(.borderless)
            }

            Button(language.codexAccountsCancelButtonTitle()) {
                store.cancelPendingRequest()
            }
            .controlSize(.mini)
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 28)
        .background(Color.orange.opacity(0.08))
    }

    private var pendingBannerText: String {
        let desktop = store.pendingBlockers.contains(.desktopApp)
        let cli = store.pendingBlockers.contains(.cliProcess)
        return store.exitMode == .manual
            ? language.codexAccountsPendingManualBanner(desktopAppRunning: desktop, cliRunning: cli)
            : language.codexAccountsPendingAutoBanner(desktopAppRunning: desktop, cliRunning: cli)
    }

    // MARK: - 旧备份导入行

    private func legacyRow(_ fileName: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "tray.full")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 18)

            Text(language.codexAccountsLegacyImportTitle(accountDisplay(fileName)))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Button(language.codexAccountsLegacyImportButton()) {
                store.importLegacyBackup(fileName)
            }
            .controlSize(.mini)
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 14)
        .frame(height: 30)
    }

    // MARK: - 登录新账号

    private var loginNewRow: some View {
        Button {
            store.requestLoginNewAccount()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 11))
                Text(language.codexAccountsLoginNewButtonTitle())
                    .font(.system(size: 11, weight: .medium))
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .padding(.horizontal, 14)
        .frame(height: 32)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 状态行

    private func statusRow(_ message: CodexAccountSwitchStatusMessage) -> some View {
        // Status messages can refer to deleted or renamed accounts that are no
        // longer in the store. Use a neutral summary rather than risk leaking them.
        Text(masksMenuAccounts
            ? (message.isError
                ? (language == .simplifiedChinese ? "账号操作失败。关闭菜单账号脱敏后可查看详情。" : "Account action failed. Turn off menu account masking to view details.")
                : (language == .simplifiedChinese ? "账号状态已更新。" : "Account status updated."))
            : message.text)
            .font(.system(size: 9))
            .foregroundStyle(message.isError ? Color.red : Color.secondary)
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .frame(minHeight: 20)
    }

    // MARK: - 重命名

    private func accountDisplay(_ account: String) -> String {
        MenuAccountPrivacy.display(account, masked: masksMenuAccounts)
    }

    private func isRenaming(_ stash: CodexStashedAccount) -> Bool {
        renamingLabel == stash.label
    }

    private func beginRename(_ stash: CodexStashedAccount) {
        renamingLabel = stash.label
        renameText = stash.label
    }

    private func commitRename(_ stash: CodexStashedAccount) {
        store.renameStashedAccount(stash.label, to: renameText)
        renamingLabel = nil
    }
}

struct CodexRememberedAccountList: View {
    let accounts: [CodexRememberedAccount]
    let language: AppLanguage
    let masked: Bool

    var body: some View {
        let counts = Dictionary(grouping: accounts, by: { displayName($0).lowercased() })
        VStack(alignment: .leading, spacing: 8) {
            ForEach(accounts) { account in
                let name = displayName(account)
                let duplicate = (counts[name.lowercased()]?.count ?? 0) > 1
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Image(systemName: "person.crop.circle")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(verbatim: duplicate ? "\(name) · \(account.shortID)" : name)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func displayName(_ account: CodexRememberedAccount) -> String {
        if let name = account.email ?? account.label {
            return MenuAccountPrivacy.display(name, masked: masked)
        }
        return language.codexAccountsUnnamed(account.shortID)
    }
}
