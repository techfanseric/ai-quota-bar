import CodexBarCore
import SwiftUI

/// codexbar 风格的 Codex 配置 section：title + source mode picker + 账号列表。
@MainActor
struct CodexSettingsSection: View {
    let language: AppLanguage
    @Binding var sourceMode: CodexDataSourceMode
    let accounts: [CodexAccountDraft]
    let onAdd: () -> Void
    let onRemove: (String) -> Void
    let onRefresh: (String) -> Void
    let onSignOut: (String) -> Void
    let onSourceModeChange: (CodexDataSourceMode) -> Void
    /// 本机当前登录的 Codex 账号，供「关注」区勾选可分享的对象。
    let localCodexAccounts: [String]
    /// 关注区要显示每个被关注邮箱的真实状态（有没有团队通道、云端有没有数据），
    /// 所以需要 viewModel，而不是只靠 store 里的名单。
    let viewModel: UsageViewModel
    private let switchStore = CodexAuthAccountStore.shared
    @State private var showingAddAlert: Bool = false
    @State private var showsRememberedAccounts = false
    @AppStorage(MenuAccountPrivacy.storageKey) private var masksMenuAccounts = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PreferencePickerRow(
                title: language.codexSourceModeLabel(),
                subtitle: nil,
                selection: $sourceMode,
                maxWidth: 200
            ) {
                ForEach(CodexDataSourceMode.allCases) { mode in
                    Text(language.codexSourceModeDisplayName(mode)).tag(mode)
                }
            }
            .onChange(of: sourceMode) { _, newMode in
                onSourceModeChange(newMode)
            }

            if switchStore.isMagpieAccountSwitchingManaged {
                VStack(alignment: .leading, spacing: 4) {
                    Text(language.codexAccountsMagpieManagementTitle())
                        .font(.subheadline.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    let summary = Text(language.codexAccountsRememberedCount(switchStore.rememberedAccountCount))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let remembered = switchStore.rememberedAccounts, !remembered.isEmpty {
                        DisclosureGroup(isExpanded: $showsRememberedAccounts) {
                            CodexRememberedAccountList(
                                accounts: remembered, language: language, masked: masksMenuAccounts)
                                .padding(.top, 4)
                        } label: {
                            summary
                        }
                    } else {
                        summary
                    }
                }
            } else {
                PreferencePickerRow(
                    title: language.codexAccountSwitchExitModeLabel(),
                    subtitle: nil,
                    selection: Binding(
                        get: { switchStore.exitMode },
                        set: { switchStore.exitMode = $0 }),
                    maxWidth: 200
                ) {
                    ForEach(CodexAccountSwitchExitMode.allCases, id: \.self) { mode in
                        Text(language.codexAccountSwitchExitModeDisplayName(mode))
                            .tag(mode)
                    }
                }

                Text(language.codexAccountSwitchExitModeHelp())
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(language.codexAccountsHelpText())
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if accounts.isEmpty {
                    Text(language.codexAccountEmptyStateText())
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                        .padding(.vertical, 4)
                }
            }

            if !accounts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(accounts) { account in
                        CodexAccountRow(
                            account: account,
                            language: language,
                            onRefresh: { onRefresh(account.id) },
                            onSignOut: { onSignOut(account.id) },
                            onRemove: { onRemove(account.id) })
                    }
                }
            }

            if !switchStore.isMagpieAccountSwitchingManaged {
                Button {
                    showingAddAlert = true
                } label: {
                    Label(language.codexAccountAddButtonText(), systemImage: "plus.circle")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .alert(language.codexAccountAddButtonText(), isPresented: $showingAddAlert) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(language.codexAccountEmptyStateText())
                }
            }

            Divider()

            CodexWatchSettingsSection(
                language: language,
                localCodexAccounts: localCodexAccounts,
                viewModel: viewModel)
        }
    }
}

private struct CodexAccountRow: View {
    let account: CodexAccountDraft
    let language: AppLanguage
    let onRefresh: () -> Void
    let onSignOut: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if account.isActive {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                }

                Text(displayName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)

                Spacer()

                Text(account.sourceLabel)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                if let planDisplay = CodexPlanFormatting.displayName(account.planType) {
                    Text(planDisplay)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let last = account.lastRefresh {
                    Text(language.codexLastRefreshedText(last))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            HStack(spacing: 8) {
                Button {
                    onRefresh()
                } label: {
                    Label(language.codexAccountRefreshButtonText(), systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    onSignOut()
                } label: {
                    Label(language.codexAccountSignOutButtonText(), systemImage: "rectangle.portrait.and.arrow.right")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button(role: .destructive) {
                    onRemove()
                } label: {
                    Label(language.codexAccountRemoveButtonText(), systemImage: "trash")
                }
                .buttonStyle(.borderless)
                .controlSize(.small)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var displayName: String {
        account.name.isEmpty ? account.email : account.name
    }
}
