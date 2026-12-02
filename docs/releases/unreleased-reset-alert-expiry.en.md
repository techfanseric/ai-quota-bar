# Included in v1.39.9 · Codex reset reminders expire after 24 hours

- The macOS menu bar, inbox and system notifications use the same 24-hour window. Older unread announcements stop flashing and triggering notifications. When the last visible unread update expires, the app clears the delivered notification at startup or on the next refresh, including when the feeds are offline.
- The app retains older announcement revisions locally for deduplication. New unread announcements within the window still flash and send a notification every five minutes until acknowledged or expired.
