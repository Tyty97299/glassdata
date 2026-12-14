# GlassData

A private data-usage tracker for one iPhone. It reads the iPhone's own network
interface counters and shows the mobile data left in the current plan period.
No VPN, no carrier login, no account, no server.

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
- Alerts at chosen percentages and on renewal day, as local notifications.
- Home Screen and Lock Screen widgets, fed by an App Group shared snapshot.
- Settings: reset, manual correction, tracking off, CSV export.

## Build

Requires Xcode 26 and the iOS 26 SDK (the Liquid Glass APIs need it; the
deployment target is iOS 18).

The app icon is drawn by a script, so the repository stays text-only:

```sh
python3 Tools/make_icon.py
```

Then build:

```sh
xcodebuild -project GlassData.xcodeproj -scheme GlassData \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

## CI

`.github/workflows/build-ipa.yml` runs on `macos-26`, builds an unsigned app,
packs it as `Payload/GlassData.app` inside `GlassData-unsigned.ipa`, uploads it
as an artifact and attaches it to a GitHub release.

## Install

The IPA is unsigned by Apple. Install it with Sideloadly or AltStore from a
computer, signed with a personal Apple ID, and re-sign it every 7 days. A free
Apple ID cannot use App Groups, so the widget shows its "open the app" state
until the app is signed with a developer account that allows App Groups.

## Layout

```
GlassData/            app (SwiftUI, Swift 6)
GlassDataWidget/      WidgetKit extension
Shared/               types compiled into both targets
Config/               entitlements and the widget Info.plist
.github/workflows/    CI
```

## Limits that are real

- iOS gives apps no carrier-side usage number, and no background network
  metering. The total is corrected against the carrier once, and it is
  refreshed while the app runs and when it comes back to the foreground.
- Interface counters restart when the phone reboots. Each interface is compared
  on its own: if its number drops, only the new value is added to the stored
  total, never a negative delta.
