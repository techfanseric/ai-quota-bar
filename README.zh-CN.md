# AI Quota Bar

> **2026-12-15 起停止独立维护。** 后续开发和修复已迁至 [DeskRelay](https://github.com/techfanseric/DeskRelay) 私有仓库，需获授权才能访问。本仓库保留历史源码、说明和下载。标为「未发布」的改动仅包含在最终源码中。旧版不会自动升级到 DeskRelay。

[产品介绍与交互演示](https://ai-quota-bar.pages.dev/)

<p align="center">
  随时知道 AI 编程配额还能用多久，让 Codex 长任务不中断，并在 OpenAI 连不上时直接从菜单栏恢复线路。
</p>

<p align="center">
  <a href="https://github.com/techfanseric/ai-quota-bar/releases/latest"><img alt="最新版本" src="https://img.shields.io/github/v/release/techfanseric/ai-quota-bar?display_name=tag"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-000000?logo=apple">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/release-Apple%20Silicon-6f42c1">
  <a href="./LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
</p>

<p align="center">
  <a href="./README.md">English</a> ·
  <a href="https://github.com/techfanseric/ai-quota-bar/releases/latest/download/AIQuotaBar.pkg">下载安装包</a> ·
  <a href="https://github.com/techfanseric/ai-quota-bar/releases">版本记录</a>
</p>

做 AI 编程时，配额在一个地方、代理线路在另一个地方，Mac 睡眠设置又在第三个地方。AI Quota Bar 把这些事情放进菜单栏：左键判断当前配额够不够完成接下来的工作，右键让 Codex 安心跑完长任务，或者快速处理 OpenAI 连接异常。

<p align="center">
  <img src="./docs/images/control-center.png" alt="AI Quota Bar 右键控制中心" width="342">
</p>

## v1.39.10 · 切换线路后立即复查 OpenAI 连通性

在 AI Quota Bar 中手动切换 Clash/Mihomo 线路或自动恢复时，Mac 会立即用新连接检查 OpenAI。菜单栏圆环在收到结果后更新，旧线路的迟到响应不会覆盖新状态。 [发布说明](./docs/releases/v1.39.10.zh-CN.md)

## v1.39.9 · 预测线悬停显示用完时间，彗尾波头更清晰，过期重置提醒停止

在额度图中悬停预测虚线，即可看到预计用完时间或重置时的剩余额度。实测点仍优先，未来的空白区域不再显示上一次刷新的数值。菜单栏 ring 的彗尾波头改为更宽、完全不透明的连续弧线，帧率不变、绘制段数更少。Codex 重置提醒与收件箱共用 24 小时窗口，移出面板的旧消息不再闪烁或重复通知。[发布说明](./docs/releases/v1.39.9.zh-CN.md)

## 未发布的 macOS 源码 · Codex 重置提醒满 24 小时自动停止

Codex 圆环、面板未读数和重复通知将共用 24 小时窗口。最后一条未读消息到期后，圆环恢复正常，应用清除重置通知。旧消息继续留在本机归档，用于去重。 [重置提醒使用说明](./docs/codex-reset-alerts.md)

## 未发布的 macOS 源码 · 左键菜单显示任务数并记住展开状态

左键菜单会记住你手动展开或收起的供应商分区和 Codex 账号。任务开始、结束或客户端开关时，菜单保持原样。正在工作的供应商和账号标题会加粗，旁边的蓝色标记显示数量。Magpie 无法区分任务时，账号标记会注明请求数。[源码说明](./docs/releases/unreleased-left-menu-activity.zh-CN.md)

## 未发布的 macOS 源码 · Codex 多账号圆环

菜单栏按本机 Magpie 额度报告的顺序为每个 Codex 账号保留一个圆环，空闲时也能看到全部账号。实心点和流光显示正在处理请求的账号。使用 Magpie 的周额度盈余策略时，预计会优先处理下一次同类请求的账号保持明亮，其他环变淡。 [源码说明](./docs/releases/unreleased-magpie-ring-forecast.zh-CN.md)

## 未发布的 macOS 源码 · 在 Magpie 中管理 Codex 账号

当 Codex 选用本机 Magpie 网关时，右键菜单的「Codex 账号」默认收起，标题旁的「Magpie · 已记住 N 个」显示本应用在这台 Mac 上记住的账号数。展开即可查看每个账号，以及在 Magpie 中切换账号的提示。开启「菜单账号脱敏」后，名单也会脱敏。改用其他服务商后，本地「切换」和「登录新账号」入口会重新显示。[源码说明](./docs/releases/unreleased-magpie-accounts.zh-CN.md)

## v1.39.8 · 在右键菜单完成辅助功能授权

右键点击菜单栏图标。当亮度键或键盘恢复亮度需要权限时，菜单顶部会显示「去授权」。点一下即可打开系统设置的辅助功能列表，打开 AI Quota Bar 旁的开关即可。如果列表里没有应用，直接把置顶引导窗中的应用图标拖入，再打开开关。

升级后如果开关已开但提示仍在，选中列表中的旧条目，点「−」移除，再从引导窗把当前应用拖进去。引导窗会停靠在系统设置旁；检测到授权后，引导窗和菜单提示都会自动消失。 [发布说明](./docs/releases/v1.39.8.zh-CN.md)

## v1.39.7 · Magic Keyboard 重连后继续调节外接屏亮度

开启跟随指针的亮度键并授予辅助功能权限后，把指针移到支持的外接屏上，按 F1 或 F2 调节亮度。两款已验证的蓝牙 Magic Keyboard（产品 ID 0x029A 和 0x0267）重连后会自动恢复亮度键映射。开启「登录时启动」即可在 Mac 重启登录后继续使用。已有的自定义键位优先。

Magpie 是可选组件。未安装时，Codex 沿用现有数据源读取当前已登录账号。使用 Magpie 的可见额度环每五秒读取本机缓存，网关异常时常规刷新回退到当前账号。仅当本机服务商 ID 或显示名为 Magpie 时才识别该网关，指向同一地址的别名也受支持。

 [发布说明](./docs/releases/v1.39.7.zh-CN.md)

## v1.39.6 · Codex 账号折叠时显示节奏

macOS 左键菜单中，折叠 Codex 账号后，账号名与剩余额度之间会显示使用节奏，不必展开就能判断当前节奏能否坚持到重置。节奏与剩余额度采用同一个额度周期；展开账号可切换可用周期。节奏只在所选周期有效且数据足够时显示。Windows 未包含此改动。[发布说明](./docs/releases/v1.39.6.zh-CN.md)。

## v1.39.5 · 不打开 Kimi 也能读取额度

Kimi.app 关闭后，AI Quota Bar 可在内存中用 Kimi 桌面客户端已保存的 refresh token 续期过期的桌面 access token，额度继续刷新，无需打开客户端。Kimi 的 refresh token 不轮换、不写回；token 不上传、不记录。如果 Kimi 拒绝 refresh token，需要在 Kimi 中重新登录。v1.39.5 下载已包含此改动。[发布说明](./docs/releases/v1.39.5.zh-CN.md)。

## v1.39.4 · 一分钟轻量模式

macOS 的 **设置 → 通用 → 系统 → 轻量模式** 默认开启。已关闭的菜单与设置界面在一分钟后释放原生界面资源，下次点击重建；额度环、模型流光、悬停明细、提醒和后台功能继续运行。可见、最小化的窗口不回收。已保存设置保留，未保存的临时输入可能清空。v1.39.4 下载已包含此功能，Windows 未移植。[调研与行为说明](./docs/research/lightweight-mode-2026-11-12.md) · [发布说明](./docs/releases/v1.39.4.zh-CN.md)。

## v1.39.4 · 关闭服务商应用后仍刷新额度

macOS 版 Codex 现可在关闭 Codex/ChatGPT 后通过本机登录凭证和 OAuth 优先链路刷新额度。若 Codex 配置了本机 Magpie 网关，Codex 环会优先读取 Magpie 的多账号额度报告。未发布的源码为每个 Magpie 账号保留一个环，空闲时也能看到各自的额度。AIQuotaBar 全程不接触 Magpie 凭据。Magpie 不存在或异常时，会自动回退到原本的当前账号读取链路。在 **设置 → 通用 → 菜单栏** 选择 **常驻显示** 并点击 **全选**，即可显示全部已配置且启用的额度环。常驻圆环优先于「跟随运行中的应用」。周期重置通知也默认开启：已登记的 5 小时／周／月窗口到期后，先刷新额度，再发送一条去重摘要，说明上个周期是否用完、新周期还剩多少。通知遵循 macOS 权限与专注模式，账号名复用菜单脱敏设置，可在 **设置 → 用量与团队 → 刷新** 关闭。AI Quota Bar 本身仍须运行。这些改动已包含在 v1.39.4 下载中。[圆环调度调研](./docs/research/magpie-ring-scheduling-2026-11-17.md) · [发布说明](./docs/releases/v1.39.4.zh-CN.md)。

macOS v1.39.4 还会按回合对账 Codex Hook 与日志，清除已结束或取消的任务，并合并能确认归属的子会话，减少重复计数。关闭睡眠保护后仍继续统计 Hook 活动。流光现按**模型所属服务商**归环，而非按 Codex 客户端归环：配置了本机 Magpie 时，实际执行请求会驱动 Codex/Kimi/GLM/MiniMax 对应环，悬停显示具体模型和数量。直接运行的本地模型任务保留生命周期检测，同一工作不会按任务和请求重复相加。工具执行空档可能没有网关流光，睡眠保护仍可继续。[显示口径与限制](./docs/task-activity-reconciliation.md)。

## v1.39.3 · 重置消息 24 小时窗口与线路区智能收起

重置提醒面板改为只显示最近 24 小时：未读计数、常驻线索和时钟历史共用同一窗口，更早的消息仍在本机归档 30 天用于修订去重。每条消息新增「消除」按钮，移除后同一修订版本不会在下次轮询时重新出现。

右键面板的 OpenAI 线路区默认收起：探测到 OpenAI 不可达时自动展开、恢复后重新收起；「跟随运行中的应用」只联动连接监控区，手动展开的线路区不再被覆盖。右键菜单顶部可直达辅助功能设置。应用条目缺失或升级后失效时，可从置顶引导窗直接拖入当前应用。

[发布说明](./docs/releases/v1.39.3.zh-CN.md)

## v1.39.2 · Dim 默认输入即恢复

macOS 的 Dim 现在默认开启「输入即恢复」：移动、点击或滚动内置触控板／蓝牙鼠标，或按下内置／蓝牙键盘，都会恢复调暗前保存的亮度。键盘检测需要辅助功能权限；未授权时，触控板和鼠标活动仍可恢复。用户可关闭此选项，仅保留恢复按钮和长按菜单栏图标右键两种手动方式；升级时会保留已经明确保存的开关选择。

Windows 尚未提供分屏 Dim 或此恢复选项。

### 本机 Dim 自动化

AI Quota Bar 运行时，同一登录会话内的本机自动化可以通过 `NSDistributedNotificationCenter` 发布 `com.techfanseric.aiquotabar.control.dim.request.v1` 请求 Dim，并在 `userInfo` 中携带非空 `requestID`。执行完成后，应用会通过 `com.techfanseric.aiquotabar.control.dim.response.v1` 返回相同 `requestID` 与布尔值 `success`。该控制面只提供 Dim，不暴露 Restore。

[发布说明](./docs/releases/v1.39.2.zh-CN.md)

## v1.39.1 · 提醒保留额度圆环与菜单账号脱敏

Codex 重置消息未读时保留全部额度圆环，C 改为常亮黄点，仅 Codex 单元每 0.75 秒在黄色与正常配色间交替。额度数据继续更新；开启「减少动态效果」时黄色常亮。Dim 状态标记仍独立可见。

「设置 → 通用 → 账号显示 → 菜单账号脱敏」可选开启，默认关闭，对左右键菜单中的账号名称和邮箱脱敏。账号身份与同步不变，设置页面仍可能显示完整账号。Windows 尚未实现这两项功能。

[发布说明](./docs/releases/v1.39.1.zh-CN.md) · [重置提醒使用说明](./docs/codex-reset-alerts.md)

公开重置消息来自 codex-reset.com 与 codex-resets.com；未读时每五分钟重复系统通知，直到明确确认已读。打开原文或关闭通知不会自动已读。面板显示最近 24 小时（本机仍归档 30 天用于去重），最新明确线索在已读后仍常驻，也可逐条消除。第三方公告不代表你的账号额度已经重置。

## Windows v1.38.6-beta.1 · 原生托盘应用

[下载 Windows x64 ZIP](https://github.com/techfanseric/ai-quota-bar/releases/download/v1.38.6-beta.1/AIQuotaBar-win-x64.zip) · [发布说明](./docs/releases/v1.38.6-beta.1.zh-CN.md) · [Windows 安装与功能指南](./win/README.md)

支持 64 位 Windows 10+；解压运行 `AIQuotaBar/AIQuotaBar.exe`，内含 .NET 8，无需另装运行时。目前没有安装器或 Windows 代码签名。更新时先退出旧进程，再替换程序目录；设置及 DPAPI 凭据保险库保留在 `%APPDATA%\AIQuotaBar`。

当前已包含 Codex OAuth 额度与 CLI 回退、Kimi／GLM／MiniMax 额度、Clash 线路及连接、本机用量、只读手机看板和 Codex 任务防睡眠。通过「Settings → Providers」逐账号管理分享与关注邮箱，Watch 修改即时保存并请求刷新。分享默认关闭；知道已分享邮箱的人无需入队即可读取公开额度，供应商登录凭据留在本机。

| 能力 | macOS v1.39.10 | Windows v1.38.6-beta.1 |
| --- | --- | --- |
| 预测线悬停与彗尾波头 | v1.39.9：悬停预测线查看用完时间；ring 彗尾波头更清晰 | 暂未提供 |
| 辅助功能授权 | 右键菜单提示与置顶拖入引导 | 暂未提供 |
| 蓝牙 Magic Keyboard 亮度键 | 已支持型号重连后自动恢复 | 暂未提供 |
| 服务商应用关闭时显示全部环 | v1.39.6：常驻显示优先于跟随应用 | 无对应圆环设置 |
| 一分钟轻量模式 | v1.39.6：默认开启，释放关闭界面并保留完整圆环体验 | 未移植 |
| Kimi 客户端关闭时读取桌面额度 | v1.39.6：过期 access token 在内存中续期 | 通过自己的数据源控制可用 |
| Codex 多账号圆环 | 未发布。显示全部 Magpie 账号，按周额度盈余提示下次首选 | 未移植 |
| 按模型归属显示流光 | v1.39.6：本地模型元数据及本机 Magpie 实际路由，悬停显示模型/数量 | 未移植 |
| 额度周期重置通知 | v1.39.6：每个已登记账号/模型窗口在成功刷新后发送一条去重摘要 | 未移植 |
| Codex Hook/日志生命周期对账 | v1.39.6：终态对账与子会话归并 | 未移植 |
| Codex／Kimi／GLM／MiniMax 额度 | 已有 | 已有，数据源控制不同 |
| 按邮箱关注 Codex | 已有 | 已有，修改即时保存 |
| 左键菜单任务计数与手动展开记忆 | 未发布的 macOS 源码 | 未移植 |
| Codex 账号折叠行显示节奏 | v1.39.6：与剩余百分比同一所选周期 | 暂未提供 |
| 切换线路后立即复查 OpenAI 连通性 | v1.39.10 | 暂未提供 |
| Clash/Mihomo 线路与连接 | 已有 | 已有 |
| 任务防睡眠 | 四家供应商 | Codex 任务 |
| 菜单账号脱敏 | 已提供；默认关闭，仅菜单 | 未实现 |
| 本机用量、手机看板 | 已有 | 已有；看板为 Mac 数据子集 |
| 服务商多账号管理、数据源选择 | 已提供。未发布的源码在使用 Magpie 时可展开查看本机已记住的账号 | 尚未完全对齐，暂无 Magpie 提示 |
| 建队、加入、成员视图 | App 内可用 | 底层客户端已有，桌面引导尚未完整接通 |
| 分屏 Dim、亮度键、凭据守护镜像 | 已有 | 尚未移植 |
| 公开重置收件箱、Dim 状态标记 | 已有 | 尚未移植 |
| 更新方式 | Mac 安装包 | 检查提醒并打开发布页，手动替换 ZIP |

Windows 使用独立预发布，不替换 Mac 稳定版下载。更具体的平台限制和带日期的验证记录见 [Windows 指南](./win/README.md)。

## v1.38.5 · 凭据守护镜像

本机见过的每个 Codex 账号都会在 `~/.codex` 之外留一份凭据副本。外部网关改写登录态时，账号不会凭空消失，面板也会直接告诉你被换走了谁。

[v1.38.5 完整发布说明](./docs/releases/v1.38.5.zh-CN.md)

后台历史检查改为增量处理，菜单栏减少重复更新，保留刷新和动画节奏；尚未验证空闲 CPU 低于 1%。[性能复核](docs/performance-audit-2026-10-23.md)。

## v1.38.4 · 低额度预警更醒目

预警改用随外观调整的饱和橙色，字母和中心有效图形一起变色，接近零额度时也能看清。

[v1.38.4 完整发布说明](./docs/releases/v1.38.4.zh-CN.md)

## v1.38.3 · 菜单栏图标跟随系统着色

正常图标改用系统模板着色，保留警示色，并让两种任务动画在模板模式下继续清晰可见。

[v1.38.3 完整发布说明](./docs/releases/v1.38.3.zh-CN.md)

## v1.38.2 · 亮度控制不再被后台服务卡住

隔离无响应的外接屏服务发现，保留 Dim 保持任务中的手动恢复，并减少连续亮度键调节时的重复读写。

[v1.38.2 完整发布说明](./docs/releases/v1.38.2.zh-CN.md)

## v1.38.1 · 修复 Dim 后无法调亮

修复外接屏硬件亮度升高但 Gamma 仍被压暗的问题，并处理 Dim 进行中按亮度键的竞态。

[v1.38.1 完整发布说明](./docs/releases/v1.38.1.zh-CN.md)

## v1.38.0 · 亮度键跟随指针

亮度键控制指针所在屏幕；支持各屏幕独立 Dim 目标与即时预览，并修复 UU 远程连接时本地 Gamma 被重置的问题。无软件遮罩，不修改显示器对比度或 RGB 增益。

[v1.38.0 完整发布说明](./docs/releases/v1.38.0.zh-CN.md)

## v1.27.0 更新

v1.27.0 引入了跟随应用开合的供应商分区。未发布的 macOS 源码仅保留手动开合。启动钥匙串授权合并为一次（Kimi 桌面端密钥首次授权后缓存进自家凭证库）；Kimi 月计划柱图按天切分并补齐节奏（reserve/deficit）提示。

[v1.27.0 完整发布说明](./docs/releases/v1.27.0.zh-CN.md)

## v1.26.0 更新

设置 → 显示新增「跟随运行中的应用」：开启后菜单栏与左键菜单只显示已打开应用对应的供应商（ChatGPT、ZCode、Kimi、MiniMax Code），应用退出自动隐藏、打开自动恢复；后台配额刷新不受影响。

[v1.26.0 完整发布说明](./docs/releases/v1.26.0.zh-CN.md)

## v1.25.0 更新

设置 → 显示新增「菜单供应商顺序」，可用箭头调整左键菜单中各供应商的排列（默认 Codex、Kimi、GLM、MiniMax）；Kimi 月度「Total usage」的历史柱图标签从「Week cycles」修正为「Monthly cycles」，菜单与手机看板同步生效。

[v1.25.0 完整发布说明](./docs/releases/v1.25.0.zh-CN.md)

## v1.24.0 更新

Kimi 现在自动检测桌面与网页登录，同时保留 CLI 兼容。已保存的 API Key 优先，设置页显示最近成功来源。

[v1.24.0 完整发布说明](./docs/releases/v1.24.0.zh-CN.md)

## v1.23.1 · 菜单文字更简洁，官网预览对齐

左键菜单 MiniMax 套餐到期行去掉重复的「到期」字样，只保留日期；套餐名过长时副标题轻微缩小而不是截断。官网首页团队面板预览复现真实 /team 面板，并移除了与真实前端图表类名冲突的旧演示样式。

[v1.23.1 完整发布说明](./docs/releases/v1.23.1.zh-CN.md)

## v1.23.0 · 更低常驻负载，存储与上传可核查

修复菜单栏动画重复生成与历史用量全量处理，保留监测频率和 30 fps 动画。单机十分钟实测平均进程 CPU 约 9.07%，旧版约 95.39%；结果随机器和任务变化。设置新增存储占用、上传分类和云端核验，修复额度上传 HTTP 413。界面只加载最近 35 天，磁盘历史不删除。

[v1.23.0 完整发布说明](./docs/releases/v1.23.0.zh-CN.md)

## v1.22.0 · 更清楚的图标与准确的 GLM 状态

更大的**双向扇形**让菜单栏节奏更容易辨认：上方表示余量，下方表示透支，中点表示正常。顶部开口加宽，让常驻的服务商字母与环端头分开；黄色提示低额度，红色横杠表示不可用。启动、菜单栏、警告弹窗、移动端及官网采用同一套图形。

![浅色和深色下的菜单栏状态](./docs/design/quota-symbol-states.png)

GLM 外环与中心节奏正确跟随所选周周期；5h 即使缺少重置时间，也会按实际采样绘制曲线。支持的个人网页凭证还可只读显示可用重置次数与最近到期时间，不执行兑换。

[自 v1.21.0 以来的完整更新](./docs/releases/v1.22.0.zh-CN.md)，包含团队网页细节改进。

## v1.21.0 有什么变化

用量月历标出额度重置日期，悬停显示具体时间；矩阵气泡跟随所在格子；官网同步复现团队设置与用量图表。[已发布更新日志](https://ai-quota-bar.pages.dev/changelog)。

## v1.20.0 有什么变化

**设置内直接建团，查看和管理团队无需反复登录。**「用量与团队」默认展示创建入口，已加入后也可创建或加入其他团队；团队用量自动加载。所有成员可一键打开只读团队面板，管理者通过本机钥匙串保存的凭据直达管理页；旧团队管理者首次补录一次管理密码即可。

**直观看到谁用了多少：**成员用量条形图、本月日历和最近 24 小时的 288 格五分钟矩阵；点日期查看当天明细，按成员／设备／账号筛选，切换 Tokens、记录数、缓存命中及成本。App 设置与团队网页均可用。

浏览器直达链接有效期两分钟、只能使用一次。成员能查看本团队成员、设备、用量与额度账号，不能删除数据、撤销设备或更新邀请码；跨团队操作仍集中在 `/admin`。本次还修复官网与原生 App 的 UI 还原，包括 hero 热力图格子交叉问题。

[官网](https://ai-quota-bar.pages.dev) · [更新日志](https://ai-quota-bar.pages.dev/changelog) · [完整 v1.20.0 发布说明](./docs/releases/v1.20.0.md)

## v1.17.1 有什么变化

Codex 用量改为 30 天矩阵，完善新手引导、钥匙串缓存与低打扰更新提醒。左键菜单移除快捷暂停和云错误，设置增加同步日志。官网补齐左右键面板，以及横屏亮色、竖屏暗色的真实看板演示。

[官网](https://ai-quota-bar.pages.dev) · [更新日志](https://ai-quota-bar.pages.dev/changelog) · [完整 v1.17.1 发布说明](./docs/releases/v1.17.1.md)

## 它能帮你解决什么

| 你遇到的问题 | AI Quota Bar 如何帮你 |
| --- | --- |
| 不知道配额能不能撑到工作完成 | 同时展示剩余量、重置时间、近期消耗和当前节奏是否可持续 |
| ChatGPT 或 Codex 突然连不上 | 直接在菜单栏测试和切换 Clash/Mihomo 线路，真正故障时也可自动恢复 |
| 感觉连接很慢，却不知道卡在哪里 | 查看当前有没有连接、是否真的在传输，以及是否堆积了持续很久的连接 |
| Codex 跑长任务时担心 Mac 睡着 | 只在 Codex 工作期间保持唤醒，任务完成后自动恢复正常 |
| 想从另一块屏幕持续观察 | 在手机安装本地 Mobile Dashboard，实时查看配额、任务、线路、连接与保护状态 |
| 偶尔需要合盖让任务继续 | 可选开启合盖模式，并用电量、温度、心跳和最长时间保护机器 |
| 希望换台 Mac 还能看到近期趋势 | 可选同步最近的配额快照，保留真正有用的历史 |

## 界面预览

### 配额面板

多个账户放在一起看。百分比回答“还剩多少”，趋势和盈余/透支提示则回答更关键的问题：“照现在的用法，能不能撑到下次重置？”

<p align="center">
  <img src="./docs/images/dropdown.png" alt="配额面板" width="464">
</p>

### 不打开菜单也能快速判断

菜单栏圆环让你一眼看到 Weekly 剩余配额。中心区域表示当前用量是还有余裕，还是消耗得过快；Codex 工作时，每个活跃任务都会在剩余环内形成一道能量流，最多显示五道。如果两个 OpenAI 站点都无法连接，圆环会直接变成断网提醒。

<p align="center">
  <img src="./docs/images/menu-bar-self-test-preview.png" alt="Codex 配额圆环状态" width="792">
</p>

### 用量与团队

创建或加入一个团队，查看团队汇总、成员和设备，并分别控制本机用量上报与账号配额共享。

<p align="center"><img src="./docs/images/team-settings-zh-Hans.png" alt="用量与团队设置" width="720"></p>

## 系统要求

- macOS 14 Sonoma 或更高版本。
- 预编译安装包当前面向 Apple Silicon；源码构建会使用构建 Mac 的架构。
- 至少配置一个配额来源：
  - 已安装并登录的 Codex CLI。
  - 已登录的 Kimi 桌面端、Kimi 网页登录、Kimi Code CLI，或 Kimi Code API Key。
  - GLM Coding Plan API Key，或从 GLM 用量页面复制的额度请求 cURL。
  - MiniMax 编程套餐 bearer token。
- 可选：启用了本地 external controller 的 Clash Verge Rev、Mihomo 或 Clash。
- 可选：启用合盖继续运行时需要管理员授权。

### Kimi 数据来源

默认自动检测，无需选择额度来源：已保存的 API Key → 有效桌面登录 → 已保存的网页登录 → CLI → 可直接读取的浏览器登录。桌面本地登录失效时自动检查其他来源；已选中有效登录后，网络或服务端错误不会触发账号切换。手动来源保留在「设置 → 服务商 → Kimi → 高级」中。

- 桌面端：支持新版 Kimi 的加密登录存储和旧版 Cookie。必要时点击「允许读取桌面登录」完成 macOS 钥匙串授权；后台刷新不会弹出授权窗口。
- 网页端：自动检测可无交互读取的 kimi.com 登录，扫描结果缓存 5 分钟；多个账号才需要在高级选项中选择。也可显式导入浏览器登录或手动连接 kimi.ai。自动检测不会弹出浏览器钥匙串授权窗口。
- 桌面端的 access token 有效期很短，且只有 Kimi 客户端运行时才会续写；过期后 AI Quota Bar 会用同一份本地登录存储里的 refresh token 换取新的 access token，因此不打开 Kimi 也能继续读取额度。该 refresh token 不会被轮换，Kimi 自己保存的凭证依然有效，项目也不会写入 Kimi 的存储、钥匙串条目或 Cookie。只有桌面登录本身被拒绝时才需要在 Kimi 中重新登录；网页登录需要重新导入。
- 展示 Code 短周期、周额度，以及接口提供的会员总额度。国内桌面端已实机验证；海外接口尚未实机验证。

## 安装

1. 下载最新的 [`AIQuotaBar.pkg`](https://github.com/techfanseric/ai-quota-bar/releases/latest/download/AIQuotaBar.pkg)。
2. 打开安装包并按向导完成安装。它会先退出正在运行的旧版，把新版装到原位置，装完自动删掉安装包——不用再拖拽，也没有第二步。
3. 启动应用，在左键菜单底部打开 **Settings**。

### Gatekeeper 提示

项目目前没有使用付费 Apple Developer 证书，公开版本采用 ad-hoc 签名，未经过 Apple 公证。macOS 因此会同时提示安装包和应用：按住 Control 点击 `AIQuotaBar.pkg` 选择“打开”开始安装；若首次启动应用被拦截，可在“系统设置 → 隐私与安全性”中允许打开。不要全局关闭 Gatekeeper。

## 快速开始

### Codex

如果 Codex 已经能在终端正常使用，设置几乎已经完成。用官方 CLI 登录一次，然后刷新 AI Quota Bar：

```bash
codex
```

账户会自动出现，并在配额面板中分别展示。凭证继续保存在本机 Codex/CodexBar 账户存储中。

<details>
<summary>进阶：选择从哪里读取 Codex 配额</summary>

AI Quota Bar 通过 [`CodexBarCore`](https://github.com/steipete/CodexBar) 提供以下数据来源：

- **Auto**：依次尝试 OAuth、CLI 本地数据和浏览器会话。
- **OAuth**：只使用 Codex CLI OAuth 凭证。
- **CLI**：只使用 Codex/CodexBar 本地配置。
- **Web**：只使用本机 OpenAI 浏览器会话。

</details>

### Kimi

登录 Kimi 桌面端后刷新 AI Quota Bar 即可。在“Settings → Providers → Kimi”中将 API Key 留空，保持默认自动检测。可读取的浏览器登录也可作为来源。若使用 CLI 兼容来源，先登录一次：

```bash
kimi
```

AI Quota Bar 会在本地 PTY 中向真实 CLI 发送 `/status` 来读取配额。这个本地斜杠指令不会创建模型对话或消耗上下文 Token，登录刷新仍由官方 CLI 负责。也可以选择把 Kimi Code API Key 存入 macOS 钥匙串。

### GLM

打开“Settings → Providers → GLM”，填写个人版 GLM Coding Plan API Key，测试连接后保存。支持 5 小时与周积分额度，凭据保存在 macOS 钥匙串。也可在[GLM 用量页面](https://bigmodel.cn/coding-plan/personal/usage)的 DevTools → Network 中复制 `quota/limit` 请求为 cURL 后粘贴；网页会话过期后需重新复制。详见[接口字段说明](./docs/glm-api-field-mapping.md)。

### MiniMax

打开“Settings → Providers → MiniMax”，粘贴你的 MiniMax 编程套餐 token，然后刷新。Token 会留在 macOS 钥匙串中。

## 从手机观察工作状态

打开“Settings → Mobile Dashboard”，启用本地仪表盘，再使用同一网络中的设备扫描二维码。页面可以安装为 PWA；网络支持时会通过稳定的本地主机名自动重连，不支持时也会提供明确的 IP 备用地址。

Mobile Dashboard 是为常亮监控设计的：

- 选择一至两个配额模型，查看与 Mac 原生界面一致的配额曲线、重置时间和节奏判断。
- 查看准确的 Codex 活跃任务数、逐任务遥测、当前线路、连接活动和睡眠保护状态；手机页面只读，不提供修改 Mac 状态的控制。
- Codex Activity 背景可以选择颗粒数字雨、点阵波浪或 Task telemetry barrage，弹幕中的每一项字段都能单独配置。
- 支持自动、浅色和深色外观，可选 OLED 位移保护，以及只在最新信号确认空闲后出现的全屏 IDLE 屏保。
- 如需尽量保持手机屏幕唤醒，可以在 Mac 开启实验性媒体功能后，再在手机上主动启用；浏览器或系统的省电策略仍可能覆盖它。

手动配对是可选功能。开启后，短码会在五分钟后过期，并换取可撤销的安装凭证；凭证不会写进保存的链接。Task 进展文字只在这种配对模式下可共享，而且默认关闭。

## 在配额耗尽前安排好工作

AI Quota Bar 不只是显示一个百分比。它会把剩余配额、重置时间和近期消耗放在一起，让你判断现在适不适合开始一个大任务，是否需要放慢使用速度，或者换到另一个账户继续。

- 在同一个菜单里查看 Codex、Kimi、GLM 与 MiniMax，包括多个 Codex 账户。
- 同时看到 **5h** 这类短周期和 **Weekly** 这类长周期限制。
- 从趋势线看出配额下降速度。
- 用“盈余/透支”判断当前节奏能否坚持到重置。
- macOS v1.39.6 在 Codex 账号折叠时显示使用节奏，与右侧剩余百分比采用同一个额度周期。展开账号可切换可用周期。
- 在配额真正见底之前收到提醒。
- 平时只看菜单栏圆环，也能快速掌握状态。

菜单栏既可以固定展示某个供应商，也可以使用自动模式，让最需要关注的账户优先出现。

## OpenAI 连不上时，不必再切回 Clash

当 ChatGPT 或 Codex 无法连接时，右键菜单栏图标即可。AI Quota Bar 会找到相关的本机 Clash/Mihomo 策略组，测试其中的线路，并把延迟最低的可用选择放在前面。

- 可以用 `🇯🇵`、`日本` 或 `JP` 等习惯用法筛选国家。
- 需要精确匹配时可以打开正则模式。
- Hysteria2、VLESS、AnyTLS 等常见协议会显示为紧凑标识，不用再通过第二行文字判断线路类型。
- 点击一次即可手动切换，并能看到最近三次换线记录。
- 设定常用国家或线路范围后，也可以让应用在 OpenAI 确实中断时自动选择其中延迟最低的线路。

自动恢复不会因为打开面板、测速或勾选开关就换线。只有 `openai.com` 与 `chatgpt.com` 连续两轮同时失败时，它才会从筛选结果中按延迟依次尝试；连接恢复后立即停止，并发送系统通知。

在 AI Quota Bar 中手动切换 Clash/Mihomo 线路或自动恢复时，Mac 会立即用新连接检查 OpenAI。菜单栏圆环在收到结果后更新，旧线路的迟到响应不会覆盖新状态。探测开启时，切换成功就开始检查，无需等待下一轮 8～12 秒的轮询。等待期间保留上次结果。chatgpt.com 或 openai.com 任一站点响应即视为可达，两个请求都失败才显示不可达。每个请求超时为 3 秒。

为避免访问远程控制器，AI Quota Bar 只接受位于本机的 Clash/Mihomo 地址：`127.0.0.1`、`localhost` 或 `::1`。

## 看懂 OpenAI 为什么慢、是不是卡住了

感觉 ChatGPT 很慢时，连接面板可以快速回答三个问题：

- **现在到底有没有连接？** 直接看 OpenAI/ChatGPT 活跃连接数。
- **数据有没有在传？** 查看总上传和下载速度。
- **这是刚发起的请求，还是已经挂了很久？** 新连接是绿色，持续越久越接近橙色。

最近 60 分钟的图表能看出连接高峰、空白时段，以及持续时间异常的长连接。下方列表会在 Clash/Mihomo 提供数据时显示域名、协议、线路、连接时长和速度。

这里完全只读，不会关闭连接，也不会改动 Clash 配置。

## 让 Codex 长任务自己跑完

启动一个耗时较长的 Codex 任务后，你可以放心离开，而不必为了这一项任务把 Mac 全天设为永不睡眠。AI Quota Bar 会判断 Codex 是否真的在工作，并只在这段时间保持显示器、阻止屏保和系统空闲睡眠。

最后一个任务完成、关闭保护或退出应用后，Mac 会立刻恢复原来的行为。多个任务同时运行时也会分别计数，不会因为其中一个先结束就提前停止保护。菜单栏圆环会用最多五道能量流同步表示活跃任务数，不打开控制中心也能确认任务还在工作。

### 合盖继续运行

如果偶尔需要合上 MacBook 仍让任务完成，可以单独开启合盖模式。它默认关闭，第一次使用时会请求管理员授权。

辅助程序会在以下情况恢复原来的睡眠设置：

- Codex 任务结束。
- 应用断开连接或停止发送心跳。
- 电量低于安全阈值。
- macOS 报告严重或临界温度压力。
- 达到 12 小时最长租约。
- 用户关闭功能。

这是一道安全保障，并不能替代良好散热。MacBook 合盖后散热能力会下降，请只在通风和供电条件合适时使用。

## 统管一个团队的用量

打开「设置 → 用量与团队」创建团队，管理密码自动保存到本机钥匙串，请另存备份，并只把邀请码分享给成员；成员通过邀请码、成员名和成员口令加入。创建或加入后启用成员用量上报和账号配额共享，两项可分别暂停。换台 Mac 使用相同成员口令加入；退出团队会撤销当前设备凭证。

- 无需加入团队也能使用本机统计。
- 「查看团队」直接打开只读团队面板，无需输入密码；成员能互相查看本团队用量、设备和账号额度。
- 「管理团队」使用已保存凭据直达；旧团队管理者首次补录一次管理密码。
- 「创建或加入其他团队」成功后切换本机，已归属旧团队的用量不会转移。
- 其他团队不可读写或删除这些数据。
- 团队配额历史保留 90 天，管理员在 `/team` 清理本团队账号或撤销成员设备。
- 平台管理员通过独立登录的 `/admin` 查看跨团队数据、旧数据、数据库用量和删除审计。
- 共享数据包括用量统计、配额元数据与账号标签（可能含邮箱），不包括供应商凭证或对话内容。

## 隐私与安全边界

macOS v1.39.1：在「设置 → 通用 → 账号显示」开启「菜单账号脱敏」，左右键菜单的账号名和邮箱会显示为 `a****g@example.com`。默认关闭，选择会保存；短账号会额外隐藏字符。账号切换、采集及同步仍使用原始数据，手机看板脱敏使用独立开关。脱敏时暂停菜单内重命名，并以通用文字显示账号操作状态，避免提示泄漏账号。截图设置页面前仍需自行检查敏感信息。

- MiniMax 凭证存储在 macOS 钥匙串。
- GLM API Key 或网页请求凭据存储在 macOS 钥匙串。
- 可选的 Kimi API Key 和显式保存的网页登录存储在 macOS 钥匙串；桌面及浏览器登录只在本机读取，桌面端的 access token 可以在内存中用 Kimi 本地登录存储里已有的 refresh token 续期，不会写回 Kimi；CLI 凭证继续由 Kimi Code 管理。
- Codex 凭证由本机 Codex/CodexBar 管理。
- 本机见过的每个 Codex 账号都会在 `~/.codex` 之外留一份凭据副本（目录 0700、文件 0600），外部工具改写登录态时不会把凭据弄丢。详见[凭据守护镜像](docs/codex-auth-guard.md)。
- Clash/Mihomo 只允许访问回环地址的 external controller。
- 连接监控只读。
- Codex 活跃检测只读取本机生命周期状态，不上传任务内容。
- Mobile Dashboard 只在本地网络提供只读状态页面，并默认隐藏账户名称。
- Task 进展文字只有在启用手动配对并再次明确选择共享后才会出现在手机端。
- 云同步必须由用户主动开启，不上传供应商凭证，但会上传上一节列出的配额元数据。公开 Codex 关注是另一条单独开启的分享通道，知道已分享邮箱的人即可查询其额度。
- 重置提醒直接向两个第三方站点查询公开公告，不发送 Codex 登录凭据，也不检查你的个人账号是否真的重置。
- 合盖相关系统修改必须明确管理员授权，并由辅助程序自动恢复。

## Codex 本机用量与成员统计

菜单与设置现支持本机 token、有效用量记录数、缓存命中率、可配置价格的估算成本，以及按成员和设备上报。统计来源为本机 Codex 日志，与账号剩余额度分开；未加入团队时不上报，创建或加入后可分别暂停共享。详见[配置、部署和验证说明](docs/codex-local-usage.md)。

## 从源码构建

架构和维护文档索引见 [`docs/README.md`](./docs/README.md)。

Swift Package 当前要求 CodexBar 与本仓库处于同级目录：

```bash
mkdir ai-quota-bar-workspace
cd ai-quota-bar-workspace
git clone https://github.com/steipete/CodexBar.git codexbar
git -C codexbar checkout b6e65a83dc471817b7ff7678e68e0204c9dd604f
git clone https://github.com/techfanseric/ai-quota-bar.git
cd ai-quota-bar

make build
make install
```

构建要求：

- Xcode Command Line Tools，Swift 5.9 或更高版本。
- macOS 14 SDK 或更高版本。
- macOS/Xcode 自带的 `hdiutil`、`iconutil`、`sips`、`pkgbuild`、`productbuild` 与 `codesign`。

常用命令：

```bash
swift test       # 运行测试
make build       # 构建 release 二进制
make app         # 组装 dist/AIQuotaBar.app
make install     # 替换 Applications 中的应用并重启
make pkg         # 生成 dist/AIQuotaBar.pkg（发布制品）
make dmg         # 可选：生成 dist/AIQuotaBar.dmg 作为备用
```

`make pkg` 默认使用 ad-hoc 签名。如果维护者具备 Developer ID，可通过 `CODESIGN_IDENTITY` 指定应用签名身份、通过 `PKG_CODESIGN_IDENTITY` 指定安装包签名身份，并在单独的发布流水线中完成公证。

## 常见问题

### 找不到 Clash 线路

- 确认 Clash/Mihomo 正在运行。
- 启用 external controller。
- 将控制器绑定到回环地址。
- 确认 `openai.com` 或 `chatgpt.com` 的当前规则最终进入可切换策略组。

### 自动恢复没有换线路

- 两个公开域名必须连续两轮同时失败。
- 自动恢复开关必须打开。
- 线路筛选条件必须非空且有效。
- 至少有一条匹配线路成功完成测速。

### Codex 保护一直显示没有活跃任务

- 确认 Codex 正在执行，而不是等待输入。
- 保持默认的 `~/.codex` 状态目录，或在所有相关进程中一致设置 `CODEX_HOME`。
- 升级后重启一次 AI Quota Bar，让应用注册随包附带的生命周期 Hook。

### 合盖模式不可用

让应用保持在前台，打开一次合盖模式开关并批准管理员提示。新的应用版本会改变辅助程序指纹，因此升级后可能需要一次性更新辅助程序。

## 致谢

- [`CodexBar`](https://github.com/steipete/CodexBar) 提供 `CodexBarCore`。
- Clash、Mihomo 与 Clash Verge Rev 提供本机线路和连接监控所使用的控制器 API。

## 许可证

AI Quota Bar 使用 [MIT License](./LICENSE) 发布。
