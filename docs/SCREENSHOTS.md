# Screenshots

Captured on a real device against the current builds. Nothing on this page is a
mock-up — every image below is a screenshot of the shipped app.

<p align="center">
  <img src="screenshots/home-page.jpg" width="240" alt="Unplug Home dashboard">
</p>

---

## Every screen

| Screen | File |
|---|---|
| Home (Dashboard) | `screenshots/home-page.jpg` |
| Statistics | `screenshots/statistics-page.jpg` |
| Settings index | `screenshots/settings-page.jpg` |
| A group's own page | `screenshots/group-settings-page.jpg` |
| The wait screen, with the donate prompt | `screenshots/wait-challange.jpg` |
| The lock screen, five-second hold | `screenshots/lock-screen-countdown.png` |
| The lock screen, wait or write | `screenshots/lock-screen-options.png` |
| The 50-word challenge | `screenshots/writing-challenge.png` |
| Open gate countdown | `screenshots/open-gate.png` |
| Break reminder | `screenshots/break-reminder.png` |

---

## Home (Dashboard)

The ring chart of today's screen time against the weekly average, group and
status counters, and per-group progress. A group that has spent its limit shows
**DONE** and offers **+time**; one still running shows minutes left. The
floating bar at the bottom switches between Statistics, Home and Settings.

<p align="center">
  <img src="screenshots/home-page.jpg" width="280" alt="Home dashboard">
</p>

---

## Statistics

The local-only notice, the overview tiles (today, 7-day average, 30-day
average, peak time, worst day, all time), the daily screen-time chart with its
7/30-day toggle and tap-for-detail popups, the weekly average chart, per-group
cards and the day-by-day breakdown.

<p align="center">
  <img src="screenshots/statistics-page.jpg" width="280" alt="Statistics page">
</p>

---

## Settings

The settings index: app groups, in-app tab blockers, rewards, daily reset and
settings lock. Tap a group to open its own page. Tightening is free; loosening
asks for the wait or the challenge.

<p align="center">
  <img src="screenshots/settings-page.jpg" width="280" alt="Settings index">
</p>

---

## A group's own page

One group in full: today's usage against its daily limit, the apps inside it,
the three guards — open gate, break reminder, time alerts — and the danger
zone. Every change saves immediately; there is no Save button.

<p align="center">
  <img src="screenshots/group-settings-page.jpg" width="280" alt="Group settings page">
</p>

---

## The wait screen and donate prompt

The wait dialog with its optional "Want to donate?" prompt. The countdown
freezes while the donate page is open and resumes where it left off. The copy
notes that Unplug is built by one 17-year-old solo developer.

<p align="center">
  <img src="screenshots/wait-challange.jpg" width="280" alt="Wait screen with the donate prompt">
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

## Contributing a screenshot

Device screenshots are welcome and will be credited. Before adding one:

- Use a release build on a real device, not an emulator or a mock-up.
- Portrait, PNG or JPG, long edge at least 1080px.
- Clear any personal data: group names, app lists, notification shadows.
- Keep the status bar readable — the time and battery are useful context.
- Drop the file into `docs/screenshots/`, add it to the website carousel in
  `docs/index.html`, and add a section on this page.

README screenshots are linked from the main [README](../README.md), so a new
image shows up in both places.
