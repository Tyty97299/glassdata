# GlassData

A private data-usage tracker for one iPhone. It reads the iPhone's own network
interface counters, shows the mobile data left in the current plan period, and
learns your usual data patterns on the device. No VPN, no carrier login, no
account, no server.

## What it does

- Live mobile and Wi-Fi usage for the current plan period, read with
  `getifaddrs()` and `ifa_data` (`en0` and `en1` for Wi-Fi, the whole `pdp_ip*`
  family for cellular), with a `sysctl` `NET_RT_IFLIST2` retry when that returns
  nothing. Settings → Diagnostics shows the raw counts, live.
- Plan setup: cap in GB or Unlimited, monthly renewal day, or a fixed number of
  days for a travel eSIM. The carrier's own figure can be entered once to
  correct the running total.
- Forecast: projected period total, the day the cap is reached, and the
  remaining budget per day. Unlimited plans get analytics instead.
- History: day bars and a running-total line for this period, plus past periods.
- Insights tab: daily and weekly briefs, today against usual, predictions for
  today, the next 7 days and this month, unusual days, pattern charts and a
  learning status. The full daily brief lives here only; Stats has a compact
  one-line link that opens Insights.
- On-device patterns (`UsagePatterns`): weekday baselines with sample counts and
  confidence, weekday vs weekend, an hour-of-day profile, month comparison, and
  unusual days. Sources are the stored daily totals and five weeks of hourly
  samples.
- Apple Intelligence briefs through Apple Foundation Models on iOS 26 (on-device
  model only). The model rephrases figures GlassData already counted; it never
  supplies numbers. When Apple Intelligence is off, not supported or fails, the
  app shows a deterministic summary with the same figures. A switch in Settings
  turns AI off. There are no cloud AI calls, no network calls for AI and no API
  keys.
- Alerts at chosen percentages, renewal day, a forecast warning, an unusual-use
  alert (1.5×, 2× or 3× your usual by this time) and an optional daily mobile
  budget, all as local notifications.
- Home Screen widgets: Data left, Today vs usual, and Lock Screen widgets, fed
  by an App Group shared snapshot.

## Build

Requires Xcode 26 and the iOS 26 SDK (the Liquid Glass and Foundation Models
APIs need it; the deployment target is iOS 18).

The app icon and alert sounds are drawn by scripts, so the repository stays
text-only:

```sh
python3 Tools/make_icon.py
python3 Tools/make_sounds.py
```

Then build:

```sh
xcodebuild -project GlassData.xcodeproj -scheme GlassData \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

Run the unit tests on a simulator:

```sh
xcodebuild test -project GlassData.xcodeproj -scheme GlassData \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## CI

`.github/workflows/build-ipa.yml` runs on `macos-26` and has four jobs:

1. **test** — builds the app and runs `GlassDataTests` on an available iPhone
   simulator.
2. **build** — builds an unsigned device app and packs `Payload/GlassData.app`
   inside `GlassData_v2.0.1.ipa`.
3. **screenshots** — builds the app for the simulator, launches it with the
   simulator-only demo data, and takes screenshots of Data, Stats, Insights,
   Settings, Notifications, the Patterns card, the bottom of Notifications, and
   the Today vs usual widget in small and medium sizes.
4. **release** — only on `main` after the first three pass. It attaches
   `GlassData_v2.0.1.ipa` and the screenshots to the `v2.0.1` GitHub release.
   The earlier v2.0.0 and v1.6.0 releases are left as they were.

The demo launch arguments (`-glassdata.demo 1`, `-glassdata.tab …`,
`-glassdata.open notifications`, `-glassdata.scroll patterns|bottom`,
`-glassdata.widget small|medium`) are read only by the screenshot job. The demo
state is only built on the simulator. The widget screenshots show the real
widget view with sample data, because a simulator cannot add a widget to the
Home Screen from the command line.

## Install

The IPA is unsigned by Apple. Install it with Sideloadly or AltStore from a
computer, signed with a personal Apple ID, and re-sign it every 7 days. A free
Apple ID cannot use App Groups, so the widgets show their "open the app" state
until the app is signed with a developer account that allows App Groups.

Apple Intelligence briefs need iOS 26, an iPhone that supports Apple
Intelligence (for example iPhone 15 Pro or newer), and Apple Intelligence turned
on. On any other phone, or with the Settings switch off, the briefs use the
plain template and the rest of the app works in the same way.

## Layout

```
GlassData/            app (SwiftUI, Swift 6)
  Model/              state, counters, usage math, patterns, demo data
  Services/           notifications, Apple Intelligence briefs, background work
  Views/              screens, glass cards, charts
  Design/             theme, glass style, shared controls
GlassDataWidget/      WidgetKit extension (Data left, Today vs usual, Lock Screen)
GlassDataTests/       unit tests for the app
Shared/               types compiled into both app and widget targets
Config/               entitlements and Info.plist files
.github/workflows/    CI (tests, IPA, screenshots, release)
Tools/                icon and sound generators
```

## Limits that are real

- iOS gives apps no carrier-side usage number, and no background network
  metering. The total is corrected against the carrier once, and it is
  refreshed while the app runs and when it comes back to the foreground.
- Interface counters restart when the phone reboots. Each interface is compared
  on its own: if its number drops, only the new value is added to the stored
  total, never a negative delta.
- Patterns start as "learning". A weekday baseline needs at least one past day,
  alerts need at least three past days with hourly samples, and the hourly
  profile only covers the last 35 days.
- Apple Intelligence cannot be run in a simulator, so CI checks the fallback
  template, not model output.
