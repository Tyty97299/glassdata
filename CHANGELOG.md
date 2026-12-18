# Changelog

## 2.0.0 - 2026-12-18

### Added

- **Insights tab** with a daily brief, a weekly report, today against usual, predictions,
  unusual days, pattern charts and learning status.
- **On-device pattern engine** (`UsagePatterns`): weekday baselines with sample counts and
  confidence, weekday vs weekend averages, an hour-of-day profile, month comparison, today
  and month forecasts, and unusual days. It reads stored data only.
- **Apple Intelligence briefs** through Apple Foundation Models on iOS 26. The model gets only
  the figures GlassData already counted and returns a structured brief (`headline`, `summary`,
  `suggestion`). When Apple Intelligence is off, not supported or fails, the app shows a plain
  deterministic summary with the same figures. Nothing leaves the iPhone.
- **Settings → Apple Intelligence** with a switch, the real availability status and a
  "What the AI sees" note.
- **Unusual-use alert** (default on, 1.5×, 2× or 3× your usual amount by this time). It needs
  at least three past days with hourly samples, 50 MB by this time, and fires once a day
  outside quiet hours.
- **Daily mobile budget alert** (off by default, default 1 GB). One soft reminder per day
  outside quiet hours.
- **New charts** on Statistics: weekly rhythm with the all-day average line, time of day,
  last 30 days with a 7-day average, and the month pattern.
- **Today vs usual Home Screen widget** (small and medium). It reads optional new snapshot
  fields, so old snapshots still load.
- **`GlassDataTests` unit-test target** with tests for patterns, predictions, unusual rules,
  notification settings, old-data decoding, brief facts and usage maths.
- **CI**: unit tests on an iOS simulator, unsigned IPA build, simulator screenshots from demo
  data, and a gated v2.0.0 release on `main` with `GlassData_v2.0.0.ipa` and screenshots.

### Changed

- Hourly samples are kept for 35 days (up from 14) and capped at 1,000 (up from 400).
- The Statistics top card now shows the structured daily brief (headline, summary, suggestion)
  and uses the new on-device model path. The daily cache key is `glassdata.ai.daily.v2`; the
  weekly cache is `glassdata.ai.weekly.v1`.
- `TrackerState` gains `aiEnabled` (default `true`). All new fields are optional on decode, so
  data saved by 1.6.0 loads without migration.
- App and widget version: `2.0.0` (build `8`).
- The v1.6.0 release is not changed or removed.

### Kept from 1.6.0

- Notification permission flow and the status card on Notifications and Settings.
- Limit warnings, forecast warning, renewal and new-period notes, daily and weekly summaries,
  spike and low-daily checks, quiet hours.
- Liquid Glass design, the existing tabs and notification tap routing to Stats.
- Counter reading, background refresh, CSV export, carrier anchor, reset handling, and the
  existing Data left and Lock Screen widgets.
