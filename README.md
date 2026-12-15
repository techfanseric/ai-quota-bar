# AI Quota Bar

> **Standalone development ended on December 15, 2026.** Maintenance continues in [DeskRelay](https://github.com/techfanseric/DeskRelay), a private repository that requires access. This archive preserves the source, documentation and previous downloads. Changes marked “unreleased” are available in the final source snapshot only. There is no automatic upgrade to DeskRelay.

[Product website & interactive demos](https://ai-quota-bar.pages.dev/)

<p align="center">
  Know how much AI coding time you have left, keep long Codex tasks running, and recover OpenAI connections without leaving the menu bar.
</p>

<p align="center">
  <a href="https://github.com/techfanseric/ai-quota-bar/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/techfanseric/ai-quota-bar?display_name=tag"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-000000?logo=apple">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/release-Apple%20Silicon-6f42c1">
  <a href="./LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
</p>

<p align="center">
  <a href="./README.zh-CN.md">简体中文</a> ·
  <a href="https://github.com/techfanseric/ai-quota-bar/releases/latest/download/AIQuotaBar.pkg">Download installer</a> ·
  <a href="https://github.com/techfanseric/ai-quota-bar/releases">Release notes</a>
</p>

AI coding work is hard to manage when quota, network routes, and Mac sleep settings live in different places. AI Quota Bar brings them together: left-click to see whether your quota can support the work ahead, and right-click to keep Codex running or repair a slow or broken OpenAI connection.

<p align="center">
  <img src="./docs/images/control-center.png" alt="AI Quota Bar control center" width="342">
</p>

## v1.39.10 · Immediate OpenAI checks after route changes

When you switch Clash/Mihomo routes in AI Quota Bar or automatic recovery selects a route, your Mac immediately checks OpenAI over a fresh connection. The menu bar ring updates when the result arrives and ignores late responses from the previous route. [Release notes](./docs/releases/v1.39.10.en.md)

## v1.39.9 · Forecast hover tooltips, brighter comet heads, expiring reset reminders

In the quota chart, hover a dashed forecast line to see when it runs out or what remains at reset. Observed samples keep priority; the blank future area no longer shows the last refresh. The menu bar ring's comet head is now a wider, fully opaque arc with the same frame rate and fewer drawn segments. Codex reset reminders now share the inbox's 24-hour window, so updates that leave the panel stop flashing and notifying. [Release notes](./docs/releases/v1.39.9.en.md)

## Unreleased macOS source · Codex reset reminders expire after 24 hours

The Codex ring, unread count and repeat notifications will share the inbox’s 24-hour window. Once the last unread message expires, the ring returns to its normal display and the app clears the reset notification. Older messages remain in the local archive for deduplication. [Reset inbox guide](./docs/codex-reset-alerts.md)

## Unreleased macOS source · Task counts and saved sections in the left-click menu

The left-click menu remembers which provider sections and Codex accounts you open or close. Starting or finishing work and opening or quitting a client leave those choices intact. Active headings turn bold and show a blue count. When Magpie cannot distinguish tasks, the account badge shows the request count. [Source notes](./docs/releases/unreleased-left-menu-activity.en.md)

## Unreleased macOS source · Codex account rings

The menu bar keeps a ring for each Codex account in the order reported by local Magpie, even when idle. Dots and moving waves show requests in progress. With Magpie’s weekly surplus strategy, likely candidates for the next similar request stay bright while other rings fade. [Source notes](./docs/releases/unreleased-magpie-ring-forecast.en.md)

## Unreleased macOS source · Managing Codex accounts with Magpie

When Codex uses the local Magpie gateway, **Codex accounts** in the right-click menu starts collapsed. Its “Magpie · N saved” label counts the accounts AI Quota Bar remembers on this Mac. Expand it to see each saved account and a reminder to switch accounts in Magpie. The list respects **Mask accounts in menus**. Selecting another provider restores **Switch** and **Log in a new account**. [Source notes](./docs/releases/unreleased-magpie-accounts.en.md)

## v1.39.8 · Accessibility setup from the right-click menu

Right-click the menu bar icon and choose **Open Settings** at the top. If brightness keys or keyboard restore needs Accessibility, the notice takes you straight to the macOS Accessibility list. Turn on AI Quota Bar. If the app is missing, drag its icon from the floating guide into the list and turn it on.

If the switch is already on after an upgrade and the notice persists, select the old AI Quota Bar entry, click the minus button, then drag the current app back in. The guide stays beside System Settings. Both the guide and the menu notice disappear when the app detects the grant. [Release notes](./docs/releases/v1.39.8.en.md)

## v1.39.7 · Magic Keyboard brightness after reconnect

With pointer brightness keys enabled and Accessibility granted, place the pointer on a supported external display and press F1 or F2. AI Quota Bar restores the brightness mappings for the two verified Bluetooth Magic Keyboard models (product IDs 0x029A and 0x0267) when they reconnect. Enable Launch at login to restore this behavior after restarting your Mac. Custom key assignments take priority.

Magpie is optional. Without it, Codex reads the current signed-in account through the usual quota source. A visible Magpie-backed ring checks its local cache every five seconds. If the gateway fails, the regular refresh falls back to the current account. A loopback provider must be named Magpie (provider ID or display name) to enable discovery; aliases pointing to the same address work too.

 [Release notes](./docs/releases/v1.39.7.en.md)

## v1.39.6 · Pace in collapsed Codex account rows

In the macOS left-click menu, a collapsed Codex account now shows pace between
the account name and its remaining quota, so you can tell whether the current
pace lasts until reset without expanding the account. Pace and remaining quota
use the same window; expand the account to switch between available windows.
Pace appears only when the selected window is current and has enough data.
Windows does not include this change. [Release notes](./docs/releases/v1.39.6.en.md).

## v1.39.5 · Kimi quota without opening the client

When Kimi.app is closed, AI Quota Bar can renew an expired Kimi Desktop access
token in memory using the refresh token already stored by Kimi's own desktop
client. Quota keeps refreshing without opening the client; Kimi's refresh token
is not rotated or written back, and no token is logged or uploaded. If Kimi
rejects the refresh token, sign in again in Kimi. Ships in the v1.39.5
download. [Release notes](./docs/releases/v1.39.5.en.md).

## v1.39.4 · One-minute lightweight mode

On macOS, **Settings → General → System → Lightweight mode** is on by default. Closed menus and settings release their native interface resources after one minute and rebuild on the next click. Quota rings, live model lights, hover details, alerts and background services keep running. Open/minimized windows are protected. Saved settings remain; unsaved temporary input may be cleared. It is included in the v1.39.4 download and is not ported to Windows. [Research and behavior](./docs/research/lightweight-mode-2026-11-12.md) · [Release notes](./docs/releases/v1.39.4.en.md).

## v1.39.4 · Quota refresh with provider apps closed

On macOS, Codex now refreshes using the saved-sign-in OAuth-first pipeline even with Codex/ChatGPT closed. If Codex is configured for a local Magpie gateway, the Codex ring prefers Magpie's multi-account quota report. The unreleased build keeps a ring for every Magpie account, including idle accounts. AIQuotaBar never touches Magpie's credentials. When Magpie is missing or unhealthy, the original active-account reader is used automatically. In **Settings → General → Menu bar**, choose **Always visible** and **Select all** to show every configured, enabled quota ring. Always-visible rings override **Follow running apps**. Quota cycle notifications are also enabled by default: after a registered 5h/weekly/monthly window ends, AI Quota Bar refreshes and sends one deduplicated summary covering whether the old cycle was exhausted and what the new cycle has left. Notifications honor macOS permission/Focus settings, use menu account masking, and can be turned off in **Settings → Usage & Team → Refresh**. AI Quota Bar itself must keep running. These changes ship in the v1.39.4 download. [Ring scheduling research](./docs/research/magpie-ring-scheduling-2026-11-17.md) · [Release notes](./docs/releases/v1.39.4.en.md).

macOS v1.39.4 also reconciles Codex hooks and rollout logs by turn, clearing finished/canceled work without double-counting a known child session. Turning sleep protection off no longer stops hook activity counting. Lights now follow the **model family**, not the Codex client: configured local Magpie routes drive live request counts on the Codex/Kimi/GLM/MiniMax rings, with model names and counts on hover. Direct local model tasks keep their lifecycle signal; gateway requests are not added to those same tasks. Tool gaps may show no gateway lights while task sleep protection continues. [Activity behavior and limits](./docs/task-activity-reconciliation.md).

## v1.39.3 · Reset alerts: 24-hour window and smarter routes panel

The reset-alert panel now shows only the last 24 hours: the unread count, pinned signal and clock history share that window, while older announcements stay archived locally for 30 days for revision deduplication. Each message gains a **Dismiss** action — the same revision cannot return on the next poll.

The right-click panel's OpenAI routes section now starts collapsed: it auto-expands only when OpenAI connectivity is unreachable and collapses again once reachable; "Follow running apps" aligns only the connections section. Open Accessibility from the top of the right-click menu. Drag the current app from the floating guide if the entry is missing or stale after an upgrade.

[Release notes](./docs/releases/v1.39.3.en.md)

## v1.39.2 · Dim restores on local input by default

**Restore on input** is now the default Dim behavior on macOS. Moving, clicking or scrolling with the built-in trackpad or a Bluetooth mouse, and pressing the built-in or Bluetooth keyboard, restores the saved brightness. Keyboard detection requires Accessibility permission; pointer activity continues to work without it. Users can turn the option off to keep manual Restore and the menu-bar right-button hold as the only restore paths. An explicitly saved on/off choice is preserved across upgrades.

Windows does not yet provide per-display Dim or this restore option.

### Local dim automation

While AI Quota Bar is running, local automation in the same login session can request Dim by posting `com.techfanseric.aiquotabar.control.dim.request.v1` through `NSDistributedNotificationCenter`, with a non-empty `requestID` in `userInfo`. Completion is acknowledged on `com.techfanseric.aiquotabar.control.dim.response.v1` with the same `requestID` and a Boolean `success`. This surface is deliberately dim-only and does not expose Restore.

[Release notes](./docs/releases/v1.39.2.en.md)

## v1.39.1 · Quota rings during alerts and menu account masking

Unread Codex reset announcements preserve every quota ring. A yellow dot replaces Codex’s C, and only the Codex unit alternates between yellow and normal colors every 0.75 seconds. Quota data continues to update; Reduce Motion keeps the yellow frame steady. The Dim badge stays visible.

Optional **Settings → General → Account display → Mask accounts in menus** hides account names and emails in both menus, off by default. Identity and sync are unchanged; settings pages can still show full accounts. Windows does not implement these two features.

[Release notes](./docs/releases/v1.39.1.en.md) · [Reset inbox guide](./docs/codex-reset-alerts.md)

Public reset announcements come from codex-reset.com and codex-resets.com. System notifications repeat every five minutes until explicitly acknowledged. Opening a source or dismissing a notification does not mark it read. The panel shows the last 24 hours (older entries stay archived locally for 30 days for deduplication); the latest explicit reset signal remains after acknowledgement, and individual updates can be dismissed. These third-party announcements do not prove that your account’s quota has reset.

## Windows v1.38.6-beta.1 · Native tray app

[Download Windows x64 ZIP](https://github.com/techfanseric/ai-quota-bar/releases/download/v1.38.6-beta.1/AIQuotaBar-win-x64.zip) · [Release notes](./docs/releases/v1.38.6-beta.1.en.md) · [Windows installation and feature guide](./win/README.md)

Unzip and run `AIQuotaBar/AIQuotaBar.exe` on 64-bit Windows 10 or later. The ZIP includes .NET 8; no runtime installation is required. There is currently no installer or Windows code signature. Quit the old process before replacing program files; settings and the DPAPI credential vault remain under `%APPDATA%\AIQuotaBar`.

This beta includes Codex OAuth quota with CLI fallback, Kimi/GLM/MiniMax quota, Clash routes and connections, local usage, a read-only mobile dashboard and Codex task sleep protection. Settings → Providers manages per-account sharing and watched emails, with immediate Watch saves and refresh requests. Sharing is off by default; anyone knowing a shared email can query its published quota without joining a team. Provider credentials stay local.

| Capability | macOS v1.39.10 | Windows v1.38.6-beta.1 |
| --- | --- | --- |
| Forecast exhaustion tooltip and comet head | v1.39.9: hover forecast lines; brighter ring comet heads | Unavailable |
| Accessibility setup | Right-click menu notice and floating drag guide | Unavailable |
| Bluetooth Magic Keyboard brightness | Automatically restored on supported models | Unavailable |
| All rings with companion apps closed | v1.39.6: Always visible overrides Follow running apps | No equivalent ring controls |
| One-minute lightweight mode | v1.39.6: on by default; releases closed UI, keeps full rings | Not ported |
| Kimi Desktop quota with client closed | v1.39.6: expired access token renews in memory | Available through its own source controls |
| Codex account rings | Unreleased. All Magpie accounts with a weekly surplus forecast | Not ported |
| Model-based activity rings | v1.39.6: local model metadata and actual local Magpie routes; hover shows models/counts | Not ported |
| Quota cycle-reset notifications | v1.39.6: one deduplicated summary per registered account/model window after a successful refresh | Not ported |
| Codex hook/log lifecycle reconciliation | v1.39.6: terminal events and child identities reconciled | Not ported |
| Codex / Kimi / GLM / MiniMax quota | Available | Available; source controls differ |
| Codex Watch by email | Available | Available; changes save immediately |
| Left-click task counts and saved expansion choices | Unreleased macOS source | Not ported |
| Pace in collapsed Codex account rows | v1.39.6: same selected window as the remaining percentage | Unavailable |
| Immediate OpenAI checks after route changes | v1.39.10 | Unavailable |
| Clash/Mihomo routes and connections | Available | Available |
| Task sleep protection | Four providers | Codex tasks |
| Local usage and mobile dashboard | Available | Available; dashboard uses a subset of Mac data |
| Provider account management and source selection | Available. The unreleased build adds an expandable list of locally saved accounts when using Magpie | Partial support. No Magpie notice |
| Team creation/join and member views | Available in app | Client interfaces exist; desktop onboarding remains incomplete |
| Per-display Dim / brightness keys / credential mirror | Available | Not ported |
| Public reset inbox and Dim status badge | Available | Not ported |
| Menu account masking | Available; opt-in, menus only | Not implemented |
| Updates | Mac installer | Check/reminder and release-page link; replace ZIP manually |

The Windows beta is a separate prerelease and does not replace the Mac stable download. The detailed platform limits and dated verification records are in the [Windows guide](./win/README.md).

## v1.38.5 · Credential guard mirror

Every Codex account seen on this Mac now keeps a copy of its credentials outside `~/.codex`. A gateway that rewrites the sign-in can no longer make an account vanish, and the panel says who was switched away.

[v1.38.5 release notes](./docs/releases/v1.38.5.en.md)

Background work now uses incremental history checks and avoids redundant menu-bar updates. Refresh and animation cadence are retained; idle CPU below 1% is not yet verified. [Performance audit](docs/performance-audit-2026-10-23.md).

## v1.38.4 · Clearer low-quota warnings

Saturated, appearance-aware orange now marks the provider initial and active center, so warnings remain visible even near zero quota.

[v1.38.4 release notes](./docs/releases/v1.38.4.en.md)

## v1.38.3 · Follow the menu bar icon tint

Normal icons now use native template tint; semantic warning colors and both task animation layouts are preserved.

[v1.38.3 release notes](./docs/releases/v1.38.3.en.md)

## v1.38.2 · Keep brightness controls responsive

Isolates stalled display-service discovery, keeps manual Restore available during Dim maintenance, and reduces repeated I/O during brightness key presses.

[v1.38.2 release notes](./docs/releases/v1.38.2.en.md)

## v1.38.1 · Fix brightness getting stuck after Dim

Restores the full-brightness gamma reference and handles brightness keys pressed while Dim is still in progress.

[v1.38.1 release notes](./docs/releases/v1.38.1.en.md)

## v1.38.0 · Brightness keys follow the pointer

Control the display under the pointer with brightness keys, save per-display Dim targets with immediate preview, and retain local gamma dimming through UU remote connections. No software overlay or monitor contrast/RGB gain changes.

[v1.38.0 release notes](./docs/releases/v1.38.0.en.md)

## New in v1.27.0

Version 1.27.0 introduced automatic section collapse with “Follow running apps”. The unreleased macOS build leaves expansion and collapse to you. Launch needs only one Keychain authorization (the Kimi desktop key is cached in our own vault after a single approval), and Kimi's monthly bar is segmented by day with pace (reserve/deficit) indicators.

[v1.27.0 release notes](./docs/releases/v1.27.0.en.md)

## v1.26.0 · Menus follow running apps

Settings → Display adds "Follow running apps": once enabled, the menu bar and left-click menu only show providers whose desktop app is currently open (ChatGPT, ZCode, Kimi, MiniMax Code) — hidden when the app quits, restored when it relaunches, with background quota refresh unaffected.

[v1.26.0 release notes](./docs/releases/v1.26.0.en.md)

## v1.25.0 · Reorderable menu providers

Settings → Display can now reorder providers in the left-click menu with arrow buttons (default: Codex, Kimi, GLM, MiniMax), and Kimi's monthly "Total usage" history bars are correctly labeled "Monthly cycles" instead of "Week cycles", in the menu and on the mobile dashboard.

[v1.25.0 release notes](./docs/releases/v1.25.0.en.md)

## v1.24.0 · Automatic Kimi desktop and web sessions

Kimi now automatically discovers desktop and web sessions alongside CLI credentials. Saved API keys remain preferred, and Settings show the most recently successful source.

[v1.24.0 release notes](./docs/releases/v1.24.0.en.md)

## v1.23.1 · Calmer menu text, website preview aligned

The MiniMax subscription line in the menu drops the repeated "expires" wording and shows just the date, and long subscription subtitles shrink slightly instead of truncating. The homepage team-panel preview reproduces the released /team dashboard, and legacy demo styles that collided with the real chart classes were removed.

[v1.23.1 release notes](./docs/releases/v1.23.1.en.md)

## v1.23.0 · Lower background load, visible storage and delivery

Fix repeated menu-bar frame generation and full-history usage processing while retaining monitoring intervals and 30 fps animation. A ten-minute single-machine run averaged 9.07% process CPU versus 95.39% for the old build; results vary by machine and workload. Settings now show storage, delivery states and a cloud verification action. Oversized quota uploads causing HTTP 413 are fixed. The interface loads 35 days while older disk records remain intact.

[v1.23.0 release notes](./docs/releases/v1.23.0.en.md)

## v1.22.0 · Clearer icons and accurate GLM status

Larger **bidirectional fan** icons make pace easier to read: upper segments mean reserve, lower segments mean deficit, and a center dot means on pace. A wider opening separates the persistent provider letter from the ring. Yellow warns of low quota; a red dash means unavailable. Launch, menu-bar, warning, mobile and website icons share the same design.

![Menu-bar states in light and dark appearances](./docs/design/quota-symbol-states.png)

GLM now follows the selected weekly quota for its ring and pace. Its 5h chart uses actual samples even when reset metadata is missing. Supported personal web credentials also show available reset allowances and the next expiry, without redeeming them.

[Full changes since v1.21.0](./docs/releases/v1.22.0.en.md), including team-dashboard refinements.

## What’s new in v1.21.0

Quota-reset dates are marked on the usage calendar, with exact times on hover. Matrix callouts follow their cells, and the website recreates the team settings and usage charts. [Published changelog](https://ai-quota-bar.pages.dev/en/changelog).

## What’s new in v1.20.0

**Create teams in Settings and open your team without signing in again.** Usage & Team now defaults to creation, offers an explicit create/join-and-switch flow, and loads team usage automatically. Every member can open a read-only team dashboard; managers enter directly with credentials saved in macOS Keychain. Existing managers enter their password once to enable this.

**See who used how much:** member comparison bars, monthly calendars and 288 five-minute cells for the last 24 hours. Select a day to inspect its details, filter by member/device/account, and switch tokens, records, cache hit or cost. Available in Settings and the team dashboard.

Browser handoff links last two minutes and can be used once. Members can inspect their team's members, devices, usage and quota accounts, but cannot delete data, revoke devices or rotate invitations. Cross-team controls remain in `/admin`. This release also corrects website previews against the native app, including overlapping hero heatmap cells.

[Website](https://ai-quota-bar.pages.dev) · [Changelog](https://ai-quota-bar.pages.dev/changelog) · [Full v1.20.0 release notes](./docs/releases/v1.20.0.md)

## What’s new in v1.17.1

30-day Codex usage matrix, clearer first-run guidance, cached Keychain credentials, discreet update reminders, and sync diagnostics in Settings. The website now shows both click panels and light/dark landscape/portrait dashboards.

[Website](https://ai-quota-bar.pages.dev) · [Changelog](https://ai-quota-bar.pages.dev/changelog) · [Full v1.17.1 release notes](./docs/releases/v1.17.1.md)

## What it helps you do

| Your goal | How AI Quota Bar helps |
| --- | --- |
| Plan work before quota runs out | See remaining Codex, Kimi, GLM, and MiniMax quota, reset times, recent usage, and whether your current pace is sustainable |
| Get OpenAI working again quickly | Test and switch Clash/Mihomo routes from the menu bar, or let the app recover automatically after a real outage |
| Understand a slow connection | See whether OpenAI has active traffic, whether data is moving, and whether old connections are piling up |
| Let long Codex tasks finish | Keep the Mac awake only while Codex is working, then return to normal automatically |
| Monitor from another screen | Install the local Mobile Dashboard on a phone to follow quota, tasks, routing, connections, and protection live |
| Close the lid when necessary | Optionally keep a task running with safety cutoffs for battery, heat, lost contact, and maximum duration |
| Keep useful history | Optionally sync recent quota snapshots so trends remain available across Macs |

## Screenshots

### Quota dashboard

See every account in one place. The remaining percentage answers “how much is left,” while the trend and reserve/deficit message answer the more useful question: “at this pace, am I likely to make it to the reset?”

<p align="center">
  <img src="./docs/images/dropdown.png" alt="Quota dashboard" width="464">
</p>

### A quick answer without opening the menu

The menu bar ring shows Weekly quota at a glance. Its center tells you whether you have room to spare or are spending faster than the quota can sustain. While Codex is working, one flowing highlight per active task travels only through the remaining part of the ring, up to five waves. If both OpenAI sites become unreachable, the ring changes to an offline warning.

<p align="center">
  <img src="./docs/images/menu-bar-self-test-preview.png" alt="Compact Codex quota ring states" width="792">
</p>

### Usage & Team

Create or join a team, inspect member and device summaries, and control local usage reporting and account quota sharing independently.

<p align="center"><img src="./docs/images/team-settings-en.png" alt="Usage and Team settings" width="720"></p>

## Requirements

- macOS 14 Sonoma or later.
- Apple Silicon for the prebuilt installer. Source builds target the architecture of the build Mac.
- At least one quota provider:
  - Codex CLI installed and signed in.
  - A Kimi Desktop sign-in, web session, Kimi Code CLI sign-in, or Kimi Code API key.
  - A GLM Coding Plan API key, or a quota-request cURL copied from the GLM usage page.
  - MiniMax coding-plan bearer token.
- Optional: Clash Verge Rev, Mihomo, or Clash with a loopback-bound external controller.
- Optional: administrator approval to install the closed-lid helper.

### Kimi data sources

No source setup is needed. Auto detects a saved API key → valid Desktop sign-in → saved web session → CLI → accessible browser sign-in. Unavailable local credentials are skipped; network/server errors after selecting a valid login do not switch accounts. Manual overrides remain under Settings → Providers → Kimi → Advanced.

- Desktop supports the newer encrypted Kimi token store and legacy cookies. Click **Allow Desktop Access** if macOS Keychain authorization is needed. Background refresh never prompts.
- Web automatically detects accessible kimi.com browser sessions without Keychain prompts. Scan results are cached for five minutes. Multiple accounts require a choice in Advanced, which also supports explicit browser import and manual kimi.ai sign-in.
- When the Desktop access token has expired — it is short-lived and Kimi only rewrites it while the app is running — AI Quota Bar renews it from the refresh token in the same local token store, so quota keeps working with Kimi closed. The refresh token is not rotated, Kimi's own stored credential stays valid, and nothing is written to Kimi's store, Keychain entry, or cookies. Sign in again when the Desktop sign-in itself is rejected; re-import an expired web session.
- Code short-window and weekly limits are shown separately from the membership total when provided. Mainland Desktop has been verified on a real installation; overseas endpoints have not.

## Install

1. Download the latest [`AIQuotaBar.pkg`](https://github.com/techfanseric/ai-quota-bar/releases/latest/download/AIQuotaBar.pkg).
2. Open it and follow the installer. It quits the running app, installs the new version in its place, and removes the package once it is done — there is nothing left to drag and no second step.
3. Launch the app and choose **Settings** from the left-click menu.

### Gatekeeper note

The public build is ad-hoc signed because the project does not currently use a paid Apple Developer certificate. It is not Apple-notarized. macOS will flag both the installer package and the app: Control-click `AIQuotaBar.pkg` and choose **Open** to start the install, and if the app is blocked on first launch, allow it in **System Settings → Privacy & Security**. Do not disable Gatekeeper globally.

## Quick start

### Codex

If Codex already works in Terminal, setup is almost finished. Sign in once with the official CLI, then refresh AI Quota Bar:

```bash
codex
```

Your Codex accounts appear automatically and stay grouped separately. Credentials remain in the local Codex/CodexBar account store.

<details>
<summary>Advanced: choose where Codex quota is read from</summary>

AI Quota Bar uses [`CodexBarCore`](https://github.com/steipete/CodexBar) and offers these source choices:

- **Auto** — OAuth, CLI data, then local web session.
- **OAuth** — Codex CLI OAuth credentials only.
- **CLI** — local Codex/CodexBar configuration only.
- **Web** — local OpenAI browser session only.

</details>

### Kimi

Sign in to Kimi Desktop, then refresh AI Quota Bar. Leave the API key blank and use the default Automatic source under **Settings → Providers → Kimi**. A readable browser session also works. To use the CLI fallback, sign in once:

```bash
kimi
```

AI Quota Bar reads quota by sending `/status` to the real CLI in a local PTY. This local slash command does not create a model turn or consume context tokens, and the official CLI remains responsible for refreshing its login. You can alternatively store a Kimi Code API key in macOS Keychain.

### GLM

Open **Settings → Providers → GLM**, enter a personal GLM Coding Plan API key, test the connection, and save. Five-hour and weekly credit quotas are supported; credentials stay in macOS Keychain. Alternatively, open the [BigModel usage page](https://bigmodel.cn/coding-plan/personal/usage), use DevTools → Network → Copy as cURL on the `quota/limit` request, and paste it into settings. Web credentials must be copied again when the session expires.

### MiniMax

Open **Settings → Providers → MiniMax**, paste your MiniMax coding-plan token, and refresh. The token stays in macOS Keychain.

## Monitor work from a phone

Open **Settings → Mobile Dashboard**, enable the local dashboard, and scan the QR code from a device on the same network. The page can be installed as a PWA and reconnects through a stable local hostname when the network supports it, with explicit IP fallbacks available when it does not.

The dashboard is designed as an always-on monitor:

- Select one or two quota models and follow the same native quota curves, reset times, and pace guidance used by the Mac app.
- See the exact active Codex task count, task-specific telemetry, current route, connection activity, and sleep-protection state without exposing controls that modify the Mac.
- Choose digital rain, dot waves, or Task telemetry barrage for the Codex Activity background. Every telemetry field is individually configurable.
- Use automatic, light, or dark appearance; optional OLED shifting; and a full-screen IDLE screen saver after a fresh confirmed idle signal.
- Optionally enable experimental background media after a tap on the phone when a display should remain awake. Browser and operating-system power policies may still override it.

Manual pairing is optional. When enabled, the short code expires after five minutes and is exchanged for a revocable install credential; the credential is not embedded in saved links. Sharing task progress text is available only in this paired mode and stays off until explicitly enabled.

## Plan work before quota runs out

AI Quota Bar does more than show a percentage. It combines remaining quota, reset time, and recent pace so you can decide whether to continue a large task now, slow down, or move work to another account.

- Track Codex, Kimi, GLM, and MiniMax from one menu, including multiple Codex accounts.
- See both short limits such as **5h** and longer limits such as **Weekly**.
- Use the trend line to see how quickly quota is falling.
- Use the reserve/deficit message to see whether your current pace can last until reset.
- In macOS v1.39.6, a collapsed Codex account shows pace for the same quota window as its remaining percentage. Expand the account to switch between available windows.
- Receive a warning before a limit becomes a surprise.
- Use the compact ring when you only need a quick glance.

You can pin one provider in the menu bar or let Automatic mode surface whichever account needs attention first.

## Get OpenAI working again without opening Clash

When ChatGPT or Codex stops connecting, right-click the menu bar icon. AI Quota Bar finds the relevant local Clash/Mihomo group, tests its routes, and puts the fastest working choices first.

- Search by country in the way that feels natural: `🇯🇵`, `日本`, and `JP` all work.
- Turn on regex when you need precise route-name rules.
- Recognize common protocols such as Hysteria2, VLESS, and AnyTLS from compact badges without opening a second line of detail.
- Switch manually with one click and review the last three changes.
- Keep a filter such as a preferred country, then optionally let the app choose the fastest match when OpenAI is genuinely down.

Automatic recovery is intentionally cautious. It does nothing when you merely open the panel, run a speed test, or enable the option. It starts only after both `openai.com` and `chatgpt.com` fail twice in a row, tries filtered routes from fastest to slowest, stops as soon as connectivity returns, and then sends a notification.

When you switch Clash/Mihomo routes in AI Quota Bar or automatic recovery selects a route, your Mac immediately checks OpenAI over a fresh connection. The menu bar ring updates when the result arrives and ignores late responses from the previous route. With monitoring active, the check starts as soon as the switch succeeds, skipping the usual 8–12 second wait. The ring keeps its last confirmed state until chatgpt.com or openai.com responds, or both requests fail. Each request has a 3-second timeout.

For safety, AI Quota Bar accepts only Clash/Mihomo controllers on this Mac (`127.0.0.1`, `localhost`, or `::1`).

## Understand slow or stuck OpenAI traffic

When ChatGPT feels slow, the connection panel helps answer three quick questions:

- **Is anything connected?** See the active OpenAI/ChatGPT connection count.
- **Is data actually moving?** See total upload and download speed.
- **Is this a fresh request or a long-lived connection?** New connections are green and gradually turn orange as they age.

The 60-minute chart makes spikes, quiet periods, and connections that remain active unusually long easy to spot. The list below shows the host, protocol, route, age, and speed when Clash/Mihomo provides them.

This view is read-only: it never closes or changes your connections.

## Let long Codex tasks finish unattended

Start a long Codex task and step away without changing the Mac’s sleep settings for the whole day. AI Quota Bar detects when Codex is actually working and can keep the display awake, block the screen saver, and prevent idle sleep only for that active period.

When the last task finishes—or when you disable protection or quit the app—the Mac immediately returns to its normal behavior. Multiple simultaneous tasks are counted, so protection does not end early while another task is still running. The compact ring mirrors that count with up to five flowing waves, so you can confirm work is still active without opening the control center.

### Continue with the lid closed

If you occasionally need to close a MacBook while a task finishes, you can enable closed-lid mode separately. It is off by default and asks for administrator approval the first time.

The helper restores your previous sleep setting when:

- The Codex task finishes.
- The app disconnects or stops sending heartbeats.
- Battery falls below the safety threshold.
- macOS reports serious or critical thermal pressure.
- The 12-hour maximum lease expires.
- The user disables the feature.

This is a safety net, not a replacement for ventilation. A closed MacBook can cool less effectively, so use the option only when the machine has suitable airflow and power.

## Manage a team’s usage

Open **Settings → Usage & Team** to create a team. Its management password is saved in Keychain; keep a separate backup and share only the invite code with members. Members join with an invite code, member name and member passphrase. Creating or joining enables member reporting and quota sharing; each can be paused independently. Use the same member passphrase on another Mac. Leaving revokes the current device credential.

- Local statistics work without a team.
- **View team** opens the member dashboard directly, with no password entry. Members see each other’s usage, devices and quota accounts in read-only mode.
- **Manage team** opens management directly for saved credentials; existing managers enter the management password once.
- **Create or join another team** switches this Mac only after success; usage already assigned to the old team stays there.
- Other teams cannot read, change or delete this team’s data.
- Quota history is retained for 90 days. Owners clean up team accounts or revoke member devices in `/team`.
- Platform operators use independently authenticated `/admin` for cross-team data, legacy records, database usage and deletion audit.
- Shared data includes usage statistics, quota metadata and account labels (which may contain email addresses), never provider credentials or conversations.

## Privacy and security boundaries

On macOS v1.39.1, enable **Settings → General → Account display → Mask accounts in menus** to show names and emails in both menus as `a****g@example.com`. Off by default; the choice is saved. Short names hide extra characters. Account switching, collection and sync keep their original identities; Mobile Dashboard masking is separate. Menu renaming is paused and account action messages use neutral summaries while masking is on. Check settings pages for sensitive information before sharing screenshots.

- MiniMax credentials are stored in macOS Keychain.
- GLM API keys and imported web-request credentials are stored in macOS Keychain.
- Optional Kimi API keys and explicitly saved web sessions are stored in macOS Keychain. Desktop and browser sessions are read locally; the Desktop access token may be renewed in memory from the refresh token already in Kimi's local token store, without writing to Kimi. CLI credentials remain managed by Kimi Code.
- Codex credentials are managed locally by Codex/CodexBar. The Mac credential guard also keeps local copies outside `~/.codex` (0700 directory, 0600 files); see the [credential mirror guide](docs/codex-auth-guard.md).
- Clash/Mihomo access is limited to a loopback external controller.
- Connection monitoring is read-only.
- Codex task detection reads local lifecycle state and does not upload task content.
- The Mobile Dashboard is served only on the local network, exposes a read-only status surface, and masks account names by default.
- Mobile task progress text is omitted unless manual pairing is enabled and the user separately opts in to sharing it.
- Cloud sync is opt-in and never uploads provider credentials, but it does upload the quota metadata listed above. Public Codex Watch is a separate opt-in sharing channel: anyone who knows a shared email can query its quota.
- Reset alerts fetch public announcements directly from two third-party sites; they do not send your Codex credentials or check whether your individual account has reset.
- Closed-lid changes require explicit administrator approval and are automatically restored by the helper.

## Codex local usage and member reporting

The menu and Usage settings show local tokens, usage records, weighted cache hit rates and estimated costs with configurable prices. Optional reporting groups usage by team member and device, independently of account quota. Reporting starts when you create or join a team and can be paused independently. See the [setup, deployment and verification guide](docs/codex-local-usage.md).

## Build from source

See [`docs/README.md`](./docs/README.md) for the architecture and maintenance documentation index.

The Swift package currently expects CodexBar as a sibling checkout:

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

Build requirements:

- Xcode Command Line Tools with Swift 5.9 or later.
- macOS 14 SDK or later.
- `hdiutil`, `iconutil`, `sips`, `pkgbuild`, `productbuild`, and `codesign`, which ship with macOS/Xcode tools.

Useful commands:

```bash
swift test       # run the test suite
make build       # release binaries
make app         # assemble dist/AIQuotaBar.app
make install     # replace /Applications/AIQuotaBar.app and relaunch
make pkg         # create dist/AIQuotaBar.pkg (the release artifact)
make dmg         # optional fallback: create dist/AIQuotaBar.dmg
```

`make pkg` uses ad-hoc signing by default. Set `CODESIGN_IDENTITY` to a suitable Developer ID identity if you maintain a signed/notarized distribution pipeline, and `PKG_CODESIGN_IDENTITY` to a Developer ID Installer identity to sign the installer package itself.

## Troubleshooting

### Clash routes are unavailable

- Confirm Clash/Mihomo is running.
- Enable its external controller.
- Bind the controller to a loopback address.
- Ensure the active rules for `openai.com` or `chatgpt.com` lead to a switchable strategy group.

### Automatic recovery does not switch

- Both public domains must fail twice.
- The auto-recovery switch must be on.
- The route filter must be non-empty and valid.
- At least one matching route must complete a latency test.

### Codex protection says no task is active

- Confirm Codex is currently executing, not waiting for input.
- Keep the Codex state directory at the default `~/.codex`, or set `CODEX_HOME` consistently.
- Restart AI Quota Bar once after upgrading so its bundled lifecycle hook can be registered.

### Closed-lid mode is unavailable

Use the feature switch once while the app is in the foreground and approve the administrator prompt. Installing a new app build changes the helper fingerprint, so the helper may require a one-time update.

## Acknowledgements

- [`CodexBar`](https://github.com/steipete/CodexBar) for `CodexBarCore`.
- Clash, Mihomo, and Clash Verge Rev for the local controller APIs used by route and connection monitoring.

## License

AI Quota Bar is released under the [MIT License](./LICENSE).
