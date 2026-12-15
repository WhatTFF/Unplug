# Screenshots

Captured on a real device against 2.3.0. Seven screens are in; the ones still
listed as placeholders are waiting on a GIF or a second pass. Nothing on this
page is a mock-up — every image below is a screenshot of the shipped app.

<p align="center">
  <img src="screenshots/dashboard.png" width="240" alt="Unplug dashboard">
</p>

---

## What's here, and what's still missing

| Screen | Format | File | Status |
|---|---|---|---|
| Dashboard | PNG | `screenshots/dashboard.png` | ✅ captured |
| The lock screen, five-second hold | PNG | `screenshots/lock-screen-countdown.png` | ✅ captured |
| The lock screen, wait or write | PNG | `screenshots/lock-screen-options.png` | ✅ captured |
| The 50-word challenge | PNG | `screenshots/writing-challenge.png` | ✅ captured |
| Open gate countdown | PNG | `screenshots/open-gate.png` | ✅ captured |
| Break reminder | PNG | `screenshots/break-reminder.png` | ✅ captured |
| Locked settings | PNG | `screenshots/settings.png` | ✅ captured |
| First run and permissions | PNG | `screenshots/onboarding.png` | ⬜ pending |
| Groups and daily limits | PNG | `screenshots/groups.png` | ⬜ pending |
| Picking apps for a group | PNG | `screenshots/app-picker.png` | ⬜ pending |
| Blocked tabs per app | PNG | `screenshots/tab-blockers.png` | ⬜ pending |
| The wait timer wheel | GIF | `screenshots/wait-timer.gif` | ⬜ pending |
| Update banner | PNG | `screenshots/update-banner.png` | ⬜ pending |

---

## Dashboard

The ring chart of today's screen time against the weekly average, the group and
status counters, and per-group progress. A group that has spent its limit shows
**DONE** and offers **+time**; one still running shows minutes left.

<p align="center">
  <img src="screenshots/dashboard.png" width="280" alt="Dashboard">
</p>

---

## The lock screen — five-second hold

What you get the moment the limit is spent. Nothing is tappable yet: the
countdown runs first, so continuing is a decision and not a reflex.

<p align="center">
  <img src="screenshots/lock-screen-countdown.png" width="280" alt="Lock screen, five-second countdown">
</p>

---

## The lock screen — wait, or write

Once the countdown lands, two ways through: **wait** the configured duration,
or **type the passage** exactly. Each one is worth the configured reward, shown
at the top. **No thanks, go back** leaves the app alone.

<p align="center">
  <img src="screenshots/lock-screen-options.png" width="280" alt="Lock screen, wait or type options">
</p>

---

## The 50-word challenge

The passage is shown above the field and checked word for word, case and
spacing included. No copy-paste — the field takes keyboard input only. The word
counter underneath fills as you type.

<p align="center">
  <img src="screenshots/writing-challenge.png" width="280" alt="50-word writing challenge">
</p>

---

## Open gate

The countdown on app launch, before anything opens. **Go back** returns you
home, not to the app you came from.

<p align="center">
  <img src="screenshots/open-gate.png" width="280" alt="Open gate countdown">
</p>

---

## Break reminder

The interruption after a set number of continuous minutes, and the question it
asks. **Close** appears once the prompt has had five seconds to land.

<p align="center">
  <img src="screenshots/break-reminder.png" width="280" alt="Break reminder">
</p>

---

## Settings

The settings index: groups, the in-app tab blockers, the reward-to-time ratio,
the daily reset hour and the settings lock. Tap a group and its own page opens —
limit, apps, open gate, break reminder, time alerts, bonus time. Tightening is
free; loosening asks for the wait or the challenge.

<p align="center">
  <img src="screenshots/settings.png" width="280" alt="Settings">
</p>

---

## Still to capture

### First run and permissions

Three permissions, each explained on its own card before the system dialog
appears. Usage Access, Accessibility Service, Display over other apps.

<img src="screenshots/coming-soon.svg" width="280" alt="Onboarding — screenshot coming soon">

### Groups and daily limits

A group's own page: its daily limit, the apps inside it, and the optional
catches — open gate, break reminder, time alerts.

<img src="screenshots/coming-soon.svg" width="280" alt="Groups and limits — screenshot coming soon">

### Picking apps for a group

The installed-app list, with search and multi-select. Groups are not limited to
social apps; the limit works on anything Android counts usage for.

<img src="screenshots/coming-soon.svg" width="280" alt="App picker — screenshot coming soon">

### Blocked tabs per app

Per-app switches for Shorts, Reels, Spotlight, Stories, For You and the rest.
Each one is off until you turn it on. Also shows custom keywords. (The global
blocker list is visible in [locked settings](#locked-settings); this is the
per-app page.)

<img src="screenshots/coming-soon.svg" width="280" alt="Tab blockers — screenshot coming soon">

### The wait timer wheel

The min / sec wheel, 30 seconds to 3:59. The timer stops if you leave the app or
shrink the window.

<img src="screenshots/coming-soon.svg" width="280" alt="Wait timer — GIF coming soon">

### Update banner

The in-app update prompt: download the APK, hand it to Android's installer,
stay in the app. The fallback link appears only if the download fails.

<img src="screenshots/coming-soon.svg" width="280" alt="Update banner — screenshot coming soon">

---

## Contributing a screenshot

Device screenshots are welcome and will be credited. Before adding one:

- Use a release build on a real device, not an emulator or a mock-up.
- Portrait, PNG or GIF, long edge at least 1080px.
- Clear any personal data: group names, app lists, notification shadows.
- Keep the status bar readable — the time and battery are useful context.
- Drop the file into `docs/screenshots/` using the name from the table above,
  then replace the matching `<img src="screenshots/coming-soon.svg">` on this
  page with the real file. Leave everything else alone.

README screenshots are linked from the main [README](../README.md), so a new
image shows up in two places.
