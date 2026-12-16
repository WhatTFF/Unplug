<p align="center">
  <img src="assets/ic_launcher.png" alt="Unplug" width="120">
</p>

<h1 align="center">Unplug</h1>

<p align="center">
  <strong>Take back your time. One mindful decision at a time.</strong>
</p>

<p align="center">
<a href="https://rookieenough.github.io/Orion-Data/app/?id=unplug"><img src="https://raw.githubusercontent.com/RookieEnough/Orion-Store/main/assets/orion-badge.png" alt="Get it on Orion Store" width="180"></a>
  <a href="https://github.com/WhatTFF/Unplug/releases/latest">
    <img src="https://img.shields.io/badge/Download-APK-brightgreen?style=for-the-badge&logo=android" alt="Download APK">
  </a>
  <a href="https://whattff.github.io/Unplug/">
    <img src="https://img.shields.io/badge/Website-whattff.github.io%2FUnplug-blue?style=for-the-badge" alt="Website">
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-GPL--3.0-blue?style=for-the-badge&logo=gnu" alt="License: GPL-3.0">
  </a>
  <a href="https://hub.xerj.org/contributors/WhatTFF">
    <img src="https://hub.xerj.org/contributors/WhatTFF/badge.svg" alt="XERJ Corpus Hub contributor">
  </a>
</p>

<p align="center">
  <strong>Version 3.0.0</strong> · Android 7.0+ · Free · Open source · No accounts
</p>

---

## What it does

You have 40 minutes of Instagram a day. Unplug holds you to it.

It does that in a way that doesn't make you uninstall it. When you're out, you get a full-screen lock with two ways through: **wait**, or **write**. Both are deliberately a bit annoying. That's the feature.

The difference from apps like this that you hate: it doesn't delete anything, and it doesn't nuke an app for being open. It blocks the *tab* that actually eats your life — Shorts, Reels, Spotlight, Stories — and leaves the rest of the app alone.

**Everything stays on your phone.** No account, no sign-up, no cloud, no analytics. The only thing it ever sends anywhere is a check for whether a newer version exists.

---

## See it

<p align="center">
  <a href="docs/screenshots/home-page.jpg"><img src="docs/screenshots/home-page.jpg" width="160" alt="Home dashboard"></a>
  <a href="docs/screenshots/statistics-page.jpg"><img src="docs/screenshots/statistics-page.jpg" width="160" alt="Statistics"></a>
  <a href="docs/screenshots/settings-page.jpg"><img src="docs/screenshots/settings-page.jpg" width="160" alt="Settings"></a>
  <a href="docs/screenshots/group-settings-page.jpg"><img src="docs/screenshots/group-settings-page.jpg" width="160" alt="Group settings"></a>
</p>

Home, Statistics, Settings and a group's own page. **[The gallery page](docs/SCREENSHOTS.md)**
has all ten screenshots at full resolution, from the lock screen to the wait
dialog.

---

## Install it

There's no Play Store listing. Get the APK from the
[releases page](https://github.com/WhatTFF/Unplug/releases/latest), or install it from the
[Orion Store](https://rookieenough.github.io/Orion-Data/app/?id=unplug).

**3.0.0 is the current release, and the in-app banner will offer it.** The
update banner has two extra buttons besides tap-to-update:

- **Update via Orion Store** opens the
  [Orion Store listing](https://rookieenough.github.io/Orion-Data/app/?id=unplug)
  in your browser — the same APK, for anyone who would rather let the store they
  installed from handle the update. Orion has to ingest each release before it
  lists it, so its copy of a brand-new version is normally a little behind the
  banner. The banner is the first place a release appears.
- **Install manually from web** opens the release page in your browser. It is
  there all the time, for the occasional device where in-app installs are
  blocked outright.

The in-app downloader is still the default. The first time you use it, Android
sends you to the **"Install unknown apps"** screen for Unplug — grant it there
and come back, and the app picks the install back up with the APK it already
downloaded. Nothing needs downloading twice. If the install genuinely fails,
the banner says so and offers a retry rather than quietly sending you to a
browser.

**3.0.0 is a UI/UX refresh.** The app now centres on a floating three-tab bar —
**Statistics | Home | Settings** — with Home in the middle as the default
screen. Tapping a tab slides the page in step with the blue bubble, and
dragging the bubble drags the page with it. Settings is an index now: a group
opens its own page for its limit, apps, open gate, break reminder, time alerts,
bonus time and delete, while tab blockers, rewards, daily reset, settings lock,
About & Support and Contribute live on their own rows. Statistics shows a
local-only notice, an overview (today, 7-day average, 30-day average, peak
time, worst day, all time), a daily bar chart with a 7/30-day toggle and
tap-for-detail popups, eight-week averages, per-group cards and a day-by-day
breakdown, plus a Support Unplug card. About & Support has separate Donate,
Contribute and About rows; About adds Orion Store and About me links alongside
Open Source, Contact & Feedback and Version. Donation copy everywhere notes the
lone 17-year-old developer. Screenshots in the README and on the website are
refreshed for this release.
Everything from 2.5.4 is included.

**2.5.4 drags the page with the bubble.** Dragging the floating bubble along
the bar now drags the tab page animation with it: the incoming page follows the
finger continuously, and releasing snaps both the bubble and the page to the
nearest tab. Releasing on the same tab animates the partially dragged page back.
Everything from 2.5.3 is included.

**2.5.3 moves Contribute out of the donate page.** The **Contribute** row —
code and issues on GitHub — is now its own button in **Settings → About &
Support**, alongside Donate and About, instead of a section under the donation
links. The Donate page is just donations now. Everything from 2.5.2 is
included.

**2.5.2 tidies settings and support.** The settings **ABOUT & SUPPORT** section
now has separate **Donate** and **About** rows. The About page gains an **Orion
Store** button and an **About me** row that opens the developer's GitHub page,
beside the existing source, contact and version rows. The donate copy across
the app — Settings, About, the Statistics page, the wait screen and the
one-week prompt — now notes that Unplug is built by one 17-year-old solo
developer. The Statistics page also has a **Support Unplug** card with a Donate
button at the bottom. Everything from 2.5.1 is included.

**2.5.1 polishes the Statistics tab.** The tabs now read **Statistics | Home |
Settings**, with Home still the middle tab and the default screen, and switching
tabs slides the page across in step with the floating bubble instead of swapping
instantly. "Best day" is renamed **Worst day** — it is the day with the highest
screen time, not the lowest — and the streak tile is replaced with **Peak
time**, the busiest two-hour window across recorded days (for example
14:00–16:00), read from Android's usage events. The daily chart's 30-day axis
prints real dates instead of clipped day numbers, and tapping any bar opens a
popup with that day's exact date, total screen time and per-group breakdown.
Everything from 2.5.0 is included.

**2.5.0 adds a Statistics tab.** A third destination now sits between **Home**
and **Settings**: Home is still the default screen and works as before. The
Statistics page reads the screen-time history stored on the phone — nothing is
uploaded anywhere, as the notice at the top says — and shows today's total, the
7-day and 30-day averages, the current streak, the best day, the all-time
total and days tracked. Below those are a daily bar chart with a 7-day/30-day
toggle, an eight-week daily-average chart, a card per group with its limit,
averages, best day and last-seven-day sparkline, and a day-by-day breakdown
split by group. When no usage has been recorded yet, the page says **No data
yet** instead of drawing an empty graph. The floating bar now has three tabs,
and its blue selection bubble slides between them; it can also be dragged along
the bar and snaps to whichever tab it is dropped on. The new per-group history
starts recording with this build, so days from before it only carry the total.
Everything from 2.4.0 is included.

**2.4.0 rebuilds the settings flow.** The "Manage App Groups" button at the
bottom of the dashboard is gone; a floating bar switches between **Home** and
**Settings** instead. Settings is an index now — app groups, in-app tab
blockers, rewards, daily reset, settings lock, about — and tapping a group opens
its own page with its limit, its apps, the open gate, the break reminder, the
time alerts, its bonus time and delete. Every change saves the moment it is
made, so the Save button is gone with it. The wait-or-type gate is unchanged and
still guards only the direction that loosens something.
Everything from 2.3.4 is included.

**2.3.4 fixed the first-update flow.** Before this, granting that "install
unknown apps" permission and coming back was reported as a failed install, with
a link to the release page as the only way out. Now the app notices the grant,
continues the install it was already holding, and keeps the download instead of
starting it again. A real failure says "install failed — tap to try again" and
sits next to **Install manually from web**, so the browser is a choice rather
than a dead end. The wait dialog's watch-shop promo is gone; the only link on it
is the [Ko-fi donation page](https://ko-fi.com/whattff). A week after the first
launch, Unplug asks once whether it has helped — one prompt, never again.
Everything from 2.3.3 is included.

**2.3.3 fixed:** Snapchat opening a chat no longer gets blocked as Spotlight.
Snapchat added a "Spotlight" button in the top chat bar, and the blocker was
matching its text even though it isn't the active tab. Blockers only match the
selected/active tab, so chats stay open while the real Spotlight tab still gets
blocked.

- Android 7.0 or newer
- ~52 MB
- You'll need to allow your browser to "install unknown apps"

**Your phone will warn you. That's expected, and it's about the app, not you.** Google Play Protect flags any app it hasn't seen before — Unplug is new and has almost no installs, so it has no reputation with Google. The warning means *"I don't know this app"*, **not** *"I found something bad"*.

If that makes you uneasy, don't install it. That's a reasonable call. But know that the entire app is on [this page](https://github.com/WhatTFF/Unplug) — the Flutter UI in `lib/`, the enforcement code in `android/`, all of it. If you'd rather read it than trust it, that's the better order.

When you open it, it asks for three things. Here's what each one actually does:

| Permission | What Unplug does with it |
|---|---|
| **Usage Access** | Reads how long you've used each app today, so it can count against your limit |
| **Accessibility Service** | Sees which app is in front, and closes the app or drops the lock screen when you're out |
| **Display over other apps** | Draws that lock screen on top of whatever you were using |

Android shows a genuinely alarming warning when you enable an accessibility service — *"can read all screen content and perform actions"*. It shows that exact text for every accessibility app ever made, including screen readers and password managers. Unplug uses it to see which app is open and to press Back. It does not record your screen, read your keystrokes, or send content anywhere. There's no server to send it to.

You can revoke all three, any time, in Android Settings.

**One more, later:** on your first in-app update the phone will offer Unplug permission to *"install unknown apps"*. Unplug asks for that only when you tap an update, never at setup, and uses it for exactly one thing — installing the next version of itself, which you confirm in Android's own installer. It cannot install anything else, and it won't ask again once you've decided.

---

## Setting it up

Make a group, put some apps in it, pick a limit. `0` means blocked immediately — useful for the app you keep saying you'll stop opening.

Then allow restricted settings, on Android 13 or newer. Android hides the accessibility toggle for any app it didn't install from a store, so the switch you need looks greyed out. Open **Settings → Apps → Unplug**, tap the three-dot menu, and choose **Allow restricted settings** — it may ask for your PIN, pattern or fingerprint. Skip this and the next step looks impossible, which reads exactly like a broken app rather than a locked switch.

Then enable the accessibility service. **Unplug does nothing without it.** This is the part most people skip, and then wonder why nothing happens.

<details>
<summary><strong>On OxygenOS, ColorOS, or MIUI</strong></summary>

These manufacturers bury the accessibility list somewhere different, and their battery savers are aggressive about killing it.

- Settings → Accessibility → Downloaded apps → Unplug
- Also add it to your auto-start / battery optimisation allowlist
- If enforcement stops working after a reboot or a nap, this is why
</details>

---

## Three more ways to catch yourself

All three are **off by default** and set **per group**, so you can gate a messaging app and leave a two-tap calculator alone. Settings → tap a group → its own page has the limit, the apps, and the three guards.

**Open gate.** Every time you open one of that group's apps, a full-screen countdown runs with no way through. After five seconds two buttons appear: **Open Instagram**, or **Go back**. The app isn't closed or paused behind it — the gate is just a question, asked on top of an app that already launched. Leaving the screen dismisses it. **Go back** takes you to your home screen, not to whatever app you tapped the icon in — if you came from TikTok, it doesn't hand you TikTok. **Open** counts as an answer: leave and come back within 30 seconds and that app opens straight through, because asking the same question twice in half a minute isn't a decision. After 30 seconds the gate asks again. Only one gate can be on screen at a time, and tapping a search bar or opening the keyboard no longer dismisses and reopens it in a loop.

**Break reminder.** After you've been in one of that group's apps *continuously* for a set number of minutes (10 by default, 1–60 if you prefer), it asks whether this was meant to be a long sit or a quick check. It doesn't dismiss itself and it doesn't close anything — after five seconds a **Close** button appears, and it's waiting for you.

**Time alerts.** A notification when this group is down to a time you choose — **15 minutes left**, **50% of its limit**, or several at once. Each threshold fires once a day, while you're actually using the group, and the notification names the group and what's left. On Android 13+ you'll be asked for notification permission the first time you turn one on; without it Android drops the alert silently.

The open gate and the break reminder work the same way the lock screen does: a real system-level overlay, drawn over everything including the launcher. And both lose to the time limit — if you're out, you get the lock screen, not a gentler version of it.

Switching one **on** is free — same as the tab blockers, where turning Snapchat Spotlight on never asks anything. You're arming a guard on yourself, and that shouldn't cost you a wait. Switching one **off** asks the challenge, because that's the direction that takes the guard away. Time alerts follow the same rule one level down: adding an alert is free, because it warns you sooner, and removing one asks, because it takes a warning away.

The **break reminder**'s interval follows the same rule, because it is a budget too: it's how long you can use the app before it interrupts. Shortening it — 10m down to 5m — interrupts you sooner, so it's free. Lengthening it buys more uninterrupted time, so that's the direction that asks. Choosing the interval in the same pass that switches the reminder on is free either way, since that's part of arming it.

Creating a group is free as well. A new group starts at the default limit with all three off, so it can't loosen anything.

The same rule governs the numbers — the daily limit, the reward per wait, the wait itself. Only the direction that makes things easier asks; see [Making settings stick](#making-settings-stick).

---

## When you run out

**Wait.** A timer. You choose the length on a **min / sec wheel** — anything from **30 seconds to 3 minutes 59 seconds** — because how much friction you're willing to accept is your call, not the app's. Spin below 30 seconds and it springs back. The timer restarts if you leave the app or shrink the window, so it can't tick away in the background while you're doing something else.

**Or write.** A 50-word challenge, matched exactly. No copy-paste, no "close enough".

Whatever you pick, you get the same thing: a set amount of extra screen time, **starting from wherever you already are**. If you're 50 minutes into a 40-minute limit and you complete a wait worth 5 minutes, you get 55 — not 45, which is still under what you've used and would feel like nothing happened. You don't have to earn your way back to the limit first. Then the bonus is spent, and it's gone.

Both lengths are adjustable, independently. Same payout either way — a longer wait just costs you more.

<details>
<summary><strong>About the wait screen</strong></summary>

It's a plain timer, not an ad. There's no ad SDK in this app and no ad network it talks to. The dialog asks **"Want to donate?"** and links to [Ko-fi](https://ko-fi.com/whattff). It makes no network requests until you tap it, and the countdown freezes while that page is open and resumes where it stopped — reading it costs you nothing.

If that bothers you: it's there because the wait has to be worth something to us, and this was the honest version of that. The alternative was an ad SDK, and we decided that was worse.
</details>

---

## Blocking the tabs, not the apps

This is the part that makes Unplug survivable.

| App | Blocked | Still works |
|---|---|---|
| YouTube | Shorts | Everything else |
| Instagram | Reels | Feed, DMs, stories |
| Snapchat | Spotlight, Stories | Camera, chat, map |
| TikTok | For You | Profile, inbox |
| Facebook | Reels & Watch | Feed, groups, messenger |
| Reddit | Popular / Watch / Shorts | Your subreddits |

Unplug exits the tab and leaves you where you were. You came to check a DM; you can still check the DM.

These ship switched off — turn on the ones you actually want blocked, in **Settings → In-App Tab Blockers**. You can add your own keywords per app too.

---

## Making settings stick

Limits, groups and blockers all sit behind a lock. Loosening one costs the same wait or writing challenge as everything else — including turning the lock off.

It's aimed at the 11pm version of you who is genuinely convinced that "just 5 more minutes" is a reasonable request. It's not security: those values live in ordinary storage on your phone, and someone deliberately trying to get past it on a rooted device can. It stops an impulse, not an attacker. Nothing stops you uninstalling.

**Tightening is always free.** The challenge is only ever on the direction that makes the app more permissive, and never on the one that makes it stricter — so you can always make yourself *harder* to fool without paying for it. Charging a price for tightening would mean you couldn't arm your own guard without permission, which is the same as not letting you arm it at all.

Concretely:

| Change | Asks? |
| --- | --- |
| Daily limit 40m → 30m | No — stricter |
| Daily limit 30m → 40m | Yes — more time for the same effort |
| Reward per wait 5m → 3m | No — stricter |
| Reward per wait 3m → 5m | Yes — more free time for the same wait |
| Wait duration 30s → 60s | No — you made the deal harder on yourself |
| Wait duration 60s → 30s | Yes — same reward, less effort |
| Break reminder 10m → 5m | No — it interrupts you sooner |
| Break reminder 5m → 10m | Yes — more time before it asks |
| Time alert added (none → 15m) | No — it warns you sooner |
| Time alert removed (15m → none) | Yes — it removes a warning |

The wait is the one that reads backwards, and deliberately: it's the price of a reward rather than a budget, so its permissive end is the lower one. Making it longer costs you more for the same thing, which is you tightening it.

Re-saving a number you didn't change isn't a change either — it never asks.

---

## Your data

It's on your phone. That's the whole story, but concretely:

- Groups, limits, usage history and bonus time live in local storage on the device
- Enforcement runs entirely on-device and reads those same local values
- **The only things it ever fetches** are the GitHub Releases API and the raw `VERSION` file, to check whether a newer version exists — and, once, the release APK itself when you tap the update banner. Nothing about your usage, your groups, or you is ever in any of those requests.
- No accounts, no analytics, no crash reporting, no tracking

If you don't believe that, it's searchable: grep the repo for `HttpClient`, `http`, and `WebView` and follow every call. There are two files that do network I/O — one checks for a new version, one downloads it — and neither sends anything outward.

---

## Updating

Unplug checks for new versions on its own. When there's one, a blue banner appears on the dashboard.

Tap it and Unplug downloads the APK itself and hands it to Android's installer. You stay in the app, confirm the install, and that's it — no browser, no release page, no hunting through a file manager.

The first time you do this, Android will ask permission for Unplug to install apps. That's the one permission this release adds. Grant it once, from the screen it sends you to, and every later update is a single tap.

If the download fails — bad connection, captive wifi, the release pulled — the banner says so and offers to open the release page in your browser instead. The old way still works; it's just no longer the way.

The banner only shows when there's genuinely something newer, and you can dismiss it. It comes back for the next release.

<details>
<summary><strong>If updates aren't appearing</strong></summary>

- **On v2.2.4 or older:** **the time limit could not stop you while you were inside the app.** Android doesn't count an app's screen time until you leave it, and the check that was supposed to cover that gap never fired. You were only ever blocked when you closed the app and came back — which meant the limit did not actually hold. 2.2.5 fixes it. If you've been relying on a daily limit, upgrade by hand.
- **On v2.1.0:** **don't stay on it.** It has a bug that stops the app blocker working until you force-close Unplug. Upgrade to 2.1.1 or later by hand. Details below.
- **On v2.0.2 or older:** those builds send you to the browser instead of downloading in-app. Everything still works, it's just the longer route.
- **On v1.1.7 or older:** those builds are missing a permission they need to reach the network at all. They can't detect any update, including the one that fixes it. Download the latest release by hand.
- **On v1.1.9:** also by hand. That release is a pre-release, and pre-releases aren't offered to anyone.
- **Otherwise:** the check is throttled to once every 30 minutes, and a fresh app start always checks straight away. Force-close and reopen, then give it a few seconds.
- Still nothing? `adb logcat -s Unplug: UpdateChecker` prints every HTTP response the checker gets, including rate-limit errors.
</details>

---

## Support it

Unplug is free, GPL-3.0, and has no ads, no account and no paid tier. It is
built by one 17-year-old developer. If it has helped, you can chip in any
amount at **[ko-fi.com/whattff](https://ko-fi.com/whattff)**.

That link is offered in four places, all of them dismissible and none of them a
gate:

- **Settings → About & Support → Donate**
- **The bottom of the Statistics page**, as a Support Unplug card
- **The wait screen**, as "Want to donate?" — the countdown freezes while you
  read the page and resumes where it left off, so looking costs you nothing
- **Once, a week after you first launch it** — "A week with Unplug". The flag is
  written before the dialog opens, so it cannot become a recurring nag

Nothing is unlocked by donating and nothing is taken away for skipping it.

---

## Building it

```bash
git clone https://github.com/WhatTFF/Unplug.git
cd Unplug
flutter pub get
flutter build apk --release
```

Flutter 3.47.7, Gradle 8.14+, AGP 8.11.1+, Kotlin 2.2.20, NDK 28.x. Android minSdk 24.

The version lives in one place, the `version:` line in `pubspec.yaml`; `lib/generated/app_version.dart` is generated from it by `./tool/gen_version.sh`. Everything else follows.

### Layout

```
lib/
├── main.dart                       Entry point, MethodChannel
├── home_screen.dart                Dashboard: ring chart, stats, update banner
├── settings_screen.dart            Settings index: groups, blockers, rewards
├── lock_screen_popup.dart          The lock screen and its two ways out
├── screens/
│   ├── root_screen.dart            Home/Statistics/Settings tabs behind the bar
│   ├── statistics_screen.dart      Daily totals, weekly averages, per-group charts
│   ├── group_settings_screen.dart  One group: limit, apps, guards, bonus
│   ├── tab_blockers_screen.dart    In-app tab blocker switches
│   ├── rewards_screen.dart         Reward per wait, wait duration
│   ├── about_screen.dart           Privacy, source, contact, donate, version
│   └── app_picker_screen.dart      App selection for a group
├── widgets/
│   ├── floating_nav_bar.dart       Three-tab floating bar with a sliding bubble
│   ├── settings_section.dart       Section and row styling used by every page
│   └── settings_challenge.dart     Wait-or-type gate, shared by all pages
├── generated/app_version.dart      Generated — don't edit
├── services/
│   ├── storage_service.dart        Local storage, bonus and limit maths
│   ├── statistics_service.dart     Aggregates the local screen-time history
│   ├── update_checker.dart         GitHub check, throttle, cache, fallback
│   ├── usage_tracker.dart          Usage stats for the dashboard numbers
│   ├── reward_gate.dart            The wait timer
│   ├── settings_gate.dart          Which direction of a change needs a challenge
│   └── message_verification.dart   The writing challenge
└── android/app/src/main/kotlin/com/egbytest/unplug/
    ├── MainActivity.kt             Flutter bridge
    └── UsageAccessibilityService.kt   Foreground watch and enforcement
```

Enforcement lives entirely in the Kotlin service. It reads the same preferences
the Dart side writes, and never asks Dart for anything — which is why it keeps
working while the app is closed.

### Verifying a release

1. The tag and the published `VERSION` file agree.
2. `aapt2 dump badging` on the built APK, to confirm the permissions are
   actually in the binary. Not the source — the binary.
3. Network audit: every outbound request should be in
   `lib/services/update_checker.dart`. There is no ad SDK and no analytics SDK
   to find.

---

## License

Unplug is free software under the **GNU General Public License, version 3.0
only**. See [LICENSE](LICENSE) for the full text.

You can read it, build it, change it, and share it. If you distribute a changed
version, it has to stay under the same licence, with the source available. That
is deliberate: the whole point of this app is that you can check what it does to
your phone, and a closed fork of it would defeat that. It also means nobody can
take this code, add ads and an account system, and ship it as the same app.

The name and icon are not part of that grant — a modified build is not Unplug
and should not be presented as it.

## Contributing

Bug reports, device reports, and small pull requests are welcome. Read
[CONTRIBUTING.md](CONTRIBUTING.md) first — especially if you plan to touch the
Kotlin enforcement code, which has no test harness and needs a real device.
Participation is covered by [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

For a security problem, use the private advisory form in
[SECURITY.md](SECURITY.md), not a public issue.
