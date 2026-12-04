# Unplug — agent rules

## Tag history: two v1.x series, then v2

The repository carries **two overlapping `v1.x` tag series** on the same
repository, plus a `v0.x.y-beta` one. This is why numbering here has been
error-prone, and it is worth understanding before cutting a release.

**Series 1 — pre-1.0.0 development (July–Oct 2026), never published.**
Roughly 40 lightweight tags, mostly with no release entry:

```
v1.2.0+2  v1.2.0-beta  v1.2.1  v1.3.1  v1.3.2  v1.3.3
v1.4.0  v1.4.1  v1.5.0  v1.5.1  v1.6.0  v1.6.1
v1.7.0  v1.7.1  v1.7.2  v1.7.3  v1.7.4  v1.8.0
v1.8.2-beta … v1.8.7-beta
```

**Series 2 — the real releases (Oct 2026 onward).** The only `v1.x` tags that
were actually published:

```
v1.0.0  v1.1.0  v1.1.1 … v1.1.9  v1.2.0
```

**Series 3 — `v0.x.y-beta`**, the pre-1.0.0 beta line, already retired.

The two v1.x series collide on the same namespace. Concretely, this has
happened:

- `v1.2.1` **already exists** as an unpublished July tag, so it cannot be cut
  again even though no release was ever published under it.
- Publishing `v1.8.9` to test the banner comparison left every `1.1.x` release
  numerically older than the published `latest`, so the entire 1.1.x series
  could no longer trigger the update banner. It had to be renamed to `v1.1.9`.
- `v1.8.2-beta` … `v1.8.7-beta` are easy to mistake for current 1.8.x work.

**Consequence: releases move to the `v2` series from here.** `v2.0.0` is the
first. The v1 tags stay on the remote untouched — they are history, and
rewriting published tags breaks anyone who bookmarked them.

Check for a collision before cutting any tag:

```bash
git ls-remote --tags origin | grep -E 'refs/tags/v2'
```

## Version scheme

`MAJOR.MINOR.PATCH`, and the two lower numbers mean different things:

- **MAJOR** — a breaking change to how the app behaves or is configured.
- **MINOR** — a breaking-ish or notable change.
- **PATCH** — everything else: fixes, small changes, security patches.

**Which number a change gets is the owner's call.** Nothing here is
mechanical. There is no rule that ties a release to a particular digit.

### Pre-releases are marked `(beta)` in the name

A release is a pre-release **iff `(beta)` appears in its name**. Tag
`v2.0.2-beta`, title `v2.0.2 (beta)`. It is always something the owner still
needs to try on a device.

Anything without `(beta)` is a shipped release.

When cutting a pre-release, also pass `--prerelease` to `gh release create`:

```bash
gh release create v2.0.2-beta app-release.apk --prerelease \
  --title "v2.0.2 (beta) — <what changed>"
```

That flag is what keeps GitHub's `releases/latest` endpoint from pointing at
it. The name is what a human reads. Both are needed; neither does the other's
job.

Note that `VERSION`, the `pubspec.yaml` version line, and the generated
`app_version.dart` carry the bare `2.0.2`, without `-beta` — a pre-release is
a distribution label, not a different build. Keep it that way or the version
comparison in the update checker will see a string it cannot parse.

### The minor number must climb, never dip

The update checker compares numerically, component by component. A release
numbered *below* the current latest can never be seen by anyone on that
latest, so its banner never appears and the release is invisible to users who
do not find it by hand.

Never publish a version number below the current latest, and never burn a
version number to test the banner. `test/version_test.dart` and
`test/update_detection_test.dart` cover the comparison against the real
sources; a release-day banner test needs an on-device person, not a version
number.

### Pre-releases are invisible to the checker

GitHub's `releases/latest` **excludes pre-releases**, and that is the endpoint
the in-app checker reads. A pre-release is never offered to anyone, however
new its number is. This is not a comparison failure — the checker simply never
learns the release exists.

So while `v2.0.2-beta` is out, users still see the last shipped release.
Intended: pre-release users install by hand, and everyone else is not offered
something unfinished.

Check what the checker will actually see:

```bash
gh api repos/WhatTFF/Unplug/releases/latest --jq .tag_name
```

## Release rule: the README and the website are part of every release

When cutting a version bump, tagging, or publishing a release to GitHub, the
README and the site in `docs/` must be updated in the same change. A release
that ships with a stale README or a site that describes the previous version is
not finished.

Checklist before tagging:

- [ ] `VERSION` and the `version:` line in `pubspec.yaml` agree, and match the tag
- [ ] `lib/generated/app_version.dart` regenerated via `./tool/gen_version.sh`
- [ ] No tag collision — `git ls-remote --tags origin | grep -E 'refs/tags/v2'`
- [ ] README "Version" line near the top matches the new version
- [ ] README **Download** section points at the new release, with the real APK
      size and the current minSdk — not the previous release's numbers
- [ ] Every stale version reference swept: `grep -n "v1\.[0-9]*\.[0-9]*" README.md`
      and check each hit is either current or deliberately historical
- [ ] Anything user-visible that changed since the last release is described
- [ ] The site at `docs/index.html` describes the shipped app, not the previous
      one — same sweep, same rules (see below)
- [ ] Release notes state what to spot-check on device
- [ ] Pre-release or not, decided per the version scheme above

`releases/latest` is what the in-app update checker reads, so the tag is the
user-visible version. If the README and the tag disagree, the README is wrong.

### The website ships with the release

https://whattff.github.io/Unplug/ is `docs/index.html` on `main`, served by
GitHub Pages. There is no separate deploy step and no build: **pushing `main`
publishes it**, usually within a minute. So a release commit that forgets the
site is a live site describing an older app.

Some of the page maintains itself and some of it does not:

- **Automatic — leave alone.** The version label, the download button text and
  the APK size come from `releases/latest` at page load. Do not hardcode a
  version or size into the HTML; the script at the bottom of the file already
  does it, and a hardcoded fallback that drifts is worse than none.
- **Manual — check every release.** The prose: what the app does, the install
  steps, the FAQ answers, and anything a user-visible change contradicts. The
  FAQ is where behaviour is explained ("How do updates work?" had to gain the
  Orion Store button in 2.3.1), and it goes stale the fastest.
- **Manual, when the UI moved.** `docs/screenshots/` and `docs/SCREENSHOTS.md`,
  which names the version the shots were taken against. If the release changes
  anything visible on the dashboard, lock screen, gate or settings, the shots
  are out of date even though nothing errors.
- **Manual, when the floor moved.** "Android 7.0+" and "minSdk 24" appear in
  the page body; verify them against the built APK, not the Gradle file.

Sweep the site the same way as the README:

```bash
grep -n "v[12]\.[0-9]*\.[0-9]*\|Android [0-9]\|minSdk" docs/index.html
```

Every hit must be current or deliberately historical. A feature described in
the README but missing from the site (or the reverse) is a bug in the release,
not a cosmetic difference — both are read as documentation of what shipped.

### Changes to the native limiter have to be run on a device

The checklist above is all things a machine can check. It is not enough on its
own for anything touching `UsageAccessibilityService`, because that code has no
test harness at all and a plausible-looking diff can still be wrong in a way no
analyzer sees.

v2.0.2 and v2.1.0 both shipped broken enforcement from exactly that: a
`Handler.postDelayed` call given seconds where milliseconds were expected. A
17-minute deadline armed at 1020ms, which became a self-rearming once-a-second
loop doing a synchronous usage query on the very looper accessibility events
are delivered on. The app stopped blocking anything. `flutter analyze` was
clean, all 88 tests passed, and the diff looked fine.

So: **install the APK on a real device and watch `adb logcat -s UsageService`**
before tagging any change to the limiter. The log already prints every
enforcement decision, and this bug was obvious in the first sixty lines of it.
For a periodic or timed behaviour specifically, watch the *intervals* — the
message said "17m" while the lines arrived once a second, and that mismatch is
the entire bug.

Also mind the units of anything handed to an Android timing or sizing API.
`postDelayed` is milliseconds, `setRepeating` is milliseconds,
`WindowManager.LayoutParams` durations are milliseconds. These calls take
`Long`, so passing the wrong unit compiles silently and produces a number that
is wrong by a factor of a thousand rather than an error.

### `FlutterSharedPreferences` is Flutter's file: never store a `StringSet` in it

The native service reads and writes the same prefs file the shared_preferences
plugin owns. A `Set` written from Kotlin is treated by the plugin as a legacy
`setStringList` value: the next `SharedPreferences.getInstance()` — i.e. the
next launch of Unplug — rewrites that key to an encoded String, and the next
`getStringSet` in Kotlin throws `ClassCastException`.

v2.3.1 shipped exactly that. The throwing read was `checkTimeAlerts`, called
from `checkAndBlock` one line above the block decision, so **every**
accessibility event threw before reaching the limit: no block, no open gate, no
break reminder, no deadline. It was day-scoped, so it only bit windows whose key
had already been written and rewritten — midnight until the reset hour — which
is why a reset hour of 12:00 gave "unlimited screen time until noon, and again
from midnight", while 06:00 looked fine because the user was asleep. Clean
analyzer, all Dart tests green, and nothing in them touches native prefs.

So: store Strings, ints or booleans, and keep notification bookkeeping out of
the enforcement path's critical flow with a try/catch. A feature that only
produces a notification must never be able to disable blocking.

## Verify claims against the built artifact, not the source

Anything the README asserts about the shipped APK must be checked against a
built artifact, not inferred from the source tree. Manifest permissions are the
recurring trap: a permission declared only in `debug/` or `profile/` does **not**
reach a release build, so the source looks correct while the shipped APK is
missing it.

```bash
flutter build apk --release
~/Android/Sdk/build-tools/36.0.0/aapt2 dump badging \
  build/app/outputs/flutter-apk/app-release.apk | grep -i uses-permission
```

Prefer this over reasoning about what the manifest "obviously" contains. The
missing-`INTERNET` bug in v1.1.0–v1.1.7 shipped for seven releases because the
source read correctly, and v1.1.0–v1.2.0 all lack `bonus_anchor_` handling that
the v2 limiter expects.

## Known pre-existing test failures

Two tests in `test/version_test.dart` fail with HTTP 403 against the GitHub
Releases API:

- `update sources / both sources are reachable and report a parseable version`
- `update sources / the VERSION file at the release tag matches the release tag`

These hit the live unauthenticated API, which allows 60 requests per hour per IP.
They are not throttled like the app is, so they exhaust the shared budget and
then fail on their own once the window resets — they have passed and failed
across runs on an identical tree. Do not treat them as a regression, and do not
try to "fix" them as part of an unrelated task. Verify against a stashed tree if
in doubt.

## Building

```bash
flutter pub get
./tool/gen_version.sh     # after any pubspec version change
flutter build apk --release
```

Requires Gradle ≥ 8.14, AGP ≥ 8.11.1, Kotlin ≥ 2.2.20, NDK 28.x. Built and
released against Flutter 3.47.7.

The JDK matters here. Fedora 45 ships Java 25, which Gradle 8.14.3 refuses to
run, and the failure is a confusing `Error resolving plugin` from
`settings.gradle` rather than anything mentioning Java. Build with a JDK 21:

```bash
flutter config --jdk-dir=$HOME/.local/jdk21
```

Flutter reads `$XDG_CONFIG_HOME/settings` (i.e. `~/.config/settings`) when
`XDG_CONFIG_HOME` is set, **not** `~/.config/flutter/settings`. A `jdk-dir`
written into the latter is silently ignored, and the build falls back to
`JAVA_HOME` — which is how the wrong JDK gets used with no warning. Confirm
with `cat ~/.config/settings`, and check the result with
`flutter build apk --release` without a `JAVA_HOME` override.