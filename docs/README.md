# 项目文档

这里区分当前说明、运维记录和历史设计资料。实现行为以代码和“当前”文档为准；带日期的方案与调研用于保留决策背景。

## 当前文档

- [一分钟轻量模式](./research/lightweight-mode-2026-11-12.md)：Magpie / Clash Verge 源码对照、默认开启的 macOS 原生界面回收、ring 与后台服务边界。

- [任务与模型流光归属](./task-activity-reconciliation.md)：未发布的 macOS 本地 Magpie 实际路由、四个服务商环及模型悬停明细，Codex Hook/日志终态对账、子会话去重和检测限制。

- [官网首屏重置提醒体验](./website-hero-reset-experience-2026-10-28.md)：通知到达、持续未读、明确确认与可交互演示。

- [Dim 输入恢复说明](./releases/v1.39.2.zh-CN.md)：macOS v1.39.2 默认输入即恢复、辅助功能权限与隐私边界。
- [Codex 重置提醒使用说明](./codex-reset-alerts.md)：Mac v1.39.3 的黄点圆环、确认、通知、24 小时显示窗口、逐条消除、常驻线索和 Dim 状态；[调研与接口记录](./research/codex-reset-alerts-2026-10-28.md)。
- [Windows 安装与功能指南](../win/README.md)：v1.38.6-beta.1 的安装更新、设置、凭据、Watch、手机看板与实际平台差异。
- [官网现状与差异审查（2026-10-28）](./website-status-audit-2026-10-28.md)：源码/发布/生产部署三层核对与整改证据。
- [推送与官网发布规则](../AGENTS.md)：每次推送评估官网影响、版本门禁、双语同步与线上验证。

- [产品规格历史快照](./SPEC.md)：v1.16.0 时点的功能、数据来源与设置结构；最新行为以当前代码、用户指南和后续发布说明为准。
- [关注账号（按邮箱公开查询）](./codex-watch-accounts.md)：在另一台 Mac 上显示本机 Codex 额度，只填邮箱、不要团队和密钥、凭据不出机器。
- [凭据守护镜像](./codex-auth-guard.md)：每个本机见过的 Codex 账号在 `~/.codex` 之外留一份凭据副本，外部网关改写登录态时不丢凭据、不静默换号。
- [MiniMax API 字段](./api-field-mapping.md)：MiniMax 剩余额度字段与时间单位。
- [GLM API 字段](./glm-api-field-mapping.md)：GLM API Key、网页 cURL、新旧额度类型及周期映射。
- [云同步后端](../cloudflare/README.md)：Worker API、D1 结构、部署和迁移。
- [Windows 迁移](./win-migration/analysis/)：macOS 版六大模块的功能规格分析（Codex／提供方／Clash／电源／UI·设置／云团队），Windows 版实现见 [`win/`](../win/)。

## 发布说明

- [macOS v1.39.10 · 切换线路后立即复查 OpenAI 连通性](./releases/v1.39.10.zh-CN.md) · [English](./releases/v1.39.10.en.md) · [发布验证记录](./releases/v1.39.10-checklist.md)
- [macOS v1.39.9 · 预测线悬停显示用完时间，彗尾波头更清晰，过期重置提醒停止](./releases/v1.39.9.zh-CN.md) · [English](./releases/v1.39.9.en.md)；[发布验证记录](./releases/v1.39.9-checklist.md)

- [已纳入 v1.39.9 · Codex 重置提醒在 24 小时后停止](./releases/unreleased-reset-alert-expiry.zh-CN.md)：[本地验证记录](./releases/unreleased-reset-alert-expiry-checklist.md)，仅 macOS。

- [macOS v1.39.8 · 右键菜单辅助功能授权指南](./releases/v1.39.8.zh-CN.md) · [English](./releases/v1.39.8.en.md)

- [macOS v1.39.7 · Magic Keyboard、Dim 授权与可选 Magpie](./releases/v1.39.7.zh-CN.md) · [English](./releases/v1.39.7.en.md)

- [已纳入 v1.39.4 · 一分钟轻量模式](./releases/unreleased-lightweight.zh-CN.md)：[验证记录](./releases/unreleased-lightweight-checklist.md)，仅 macOS。

- [已纳入 v1.39.4 · 后台额度与常驻圆环](./releases/unreleased-background-quota.zh-CN.md)：[Magpie 源码方案对照与使用步骤](./research/magpie-quota-2026-11-12.md)；[验证记录](./releases/unreleased-background-quota-checklist.md)。

- [未发布 · 官网上线记录](./releases/unreleased-website-deployment-checklist.md)：轻量模式与后台额度功能的中英文官网同步与生产环境核验。

- [macOS v1.39.6](./releases/v1.39.6.zh-CN.md)：折叠 Codex 账号行显示同一周期的使用节奏；[发布验证记录](./releases/v1.39.6-checklist.md)；[本地实施记录](./releases/unreleased-collapsed-codex-pace-checklist.md)。

- [macOS v1.39.5](./releases/v1.39.5.zh-CN.md)：不打开 Kimi 也能读取额度；[发布验证记录](./releases/v1.39.5-checklist.md)。

- [macOS v1.39.4](./releases/v1.39.4.zh-CN.md)：一分钟轻量模式、Magpie 多账号圆环、按账号拆分的 Codex 环、周期重置通知；[发布验证记录](./releases/v1.39.4-checklist.md)。

- [macOS v1.39.3](./releases/v1.39.3.zh-CN.md)：重置消息 24 小时窗口与逐条消除、线路区按连通性收起、Dim 权限引导；[发布验证记录](./releases/v1.39.3-checklist.md)。
- [macOS v1.39.2](./releases/v1.39.2.zh-CN.md)：Dim 默认输入即恢复；[发布验证记录](./releases/v1.39.2-checklist.md)。
- [macOS v1.39.1](./releases/v1.39.1.zh-CN.md)：黄点圆环提醒、菜单账号脱敏；[发布验证记录](./releases/v1.39.1-checklist.md)。
- [macOS v1.39.0](./releases/v1.39.0.zh-CN.md)：Codex 重置收件箱、Dim 状态、官网与 Windows 指南同步；[发布验证记录](./releases/v1.39.0-checklist.md)。

- [Windows v1.38.6-beta.1](./releases/v1.38.6-beta.1.zh-CN.md)：托盘可见性、设置排版和 Codex Watch；[发布验证记录](./releases/v1.38.6-beta.1-checklist.md)。

- [v1.23.1](./releases/v1.23.1.zh-CN.md)：菜单到期行与副标题打磨，官网团队面板预览对齐。
- [v1.23.0](./releases/v1.23.0.zh-CN.md)：常驻性能、存储显示与上传修复。

- [v1.16.0](./releases/v1.16.0.md)
- [v1.15.0](./releases/v1.15.0.md)
- [全部发布说明](https://github.com/techfanseric/ai-quota-bar/releases)

## 运维与历史资料

- [常驻负载与本机用量审查](./performance-audit-2026-09-20.md)：2026-09-20 的现场测量、修复与边界说明。

- [任务检测准确性调研与计划](./task-detection-accuracy-plan.md)：2026-09-24 的全链路审查、ZCode 混合检测实施记录，以及 Codex/Kimi/MiniMax 三项待实验方案与实验工具。
- [D1 读成本迁移记录](../cloudflare/DEPLOYMENT_NOTES.md)：2026-09-02 的生产迁移和验证结果。
- [云同步实现沿革](./cloud-sync-implementation-summary.md)：从初版到当前内置服务的变化。
- [Raycast 扩展调研](./raycast-extension-research.md)：2026-05-07 的替代实现调研，当前没有实施。
- [早期运行排查记录](./run-experience-2026-04-09.md)：早期 Debug/Release 验证经验，部分命令和界面已变化。
- `superpowers/specs` 与 `superpowers/plans`：已执行或被后续实现替代的设计与实施记录。

- [2026-10-23 性能复核与原生动画限制](performance-audit-2026-10-23.md)
