# Upcoming macOS update · Codex account rings

The menu bar keeps a ring for each Codex account in the order reported by local Magpie, even when idle. Dots and moving waves show requests in progress. With Magpie’s weekly surplus strategy, likely candidates for the next similar request stay bright while other rings fade.

Hover over a ring to see its account, quota and forecast. Account labels follow menu masking preferences. Both Always visible and Work-aware keep the rings together. An account with only a 30-day quota uses that window.

For `codex-pace/surplus`, the app takes eligible accounts from the latest local Magpie Codex route. Cached quota and reset times show how much each account has left above an even weekly pace. Tied leaders stay bright together because Magpie handles weighted rotation. Model restrictions, session affinity and quota changes can affect the actual choice. All rings have equal brightness when the strategy is unknown, candidate data is incomplete or either the route or quota is at least 30 minutes old.

The forecast reads local gateway metadata only. It leaves account selection and routing to Magpie and sends no prediction requests to model providers. This change is pending for macOS only.
