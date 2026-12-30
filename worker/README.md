# Unplug active-user tracker Worker

Anonymous daily heartbeat for Unplug. Counts distinct devices active in the
last **7 days**, plus current version distribution. Opt-out in the app
(Settings → Active User Tracking).

## What is stored

- `devices`: HMAC-SHA256 of the Android ID (secret held only by the Worker),
  first/last seen timestamps, current app version name + version code.
- `device_daily`: one row per device per UTC day, for daily active counts.
- `unique_devices`: the same device hash and first-seen timestamp, kept without
  pruning for the all-time unique-device count. One row per device hash means
  updating the app never counts the same phone twice.

The raw Android ID is never stored. No app usage, blocked apps, groups, IP
addresses, or personal data are stored or logged by the Worker. A deleted app
stops pinging and drops out of the active count after 7 days. Reinstalling on
the same phone produces the same device hash and is not counted twice.

## Deploy

Requires a Cloudflare account and `wrangler` (no dependencies to install).

```bash
cd worker
npx wrangler d1 create unplug-tracker
```

Paste the returned `database_id` into `wrangler.toml`, then:

```bash
npx wrangler d1 execute unplug-tracker --remote --file=schema.sql
npx wrangler secret put TRACKER_SECRET
npx wrangler secret put STATS_TOKEN
npx wrangler deploy
```

The app defaults to
`https://unplug-tracker.emin-by.workers.dev/ping`. If your Worker URL differs,
either change `configuredEndpoint` in
`lib/services/active_user_tracker.dart` or build with:

```bash
flutter build apk --release \
  --dart-define=UNPLUG_TRACKER_URL=https://<your-worker-url>/ping
```

Optional: bind a Cloudflare rate-limit rule / `RATE_LIMITER` binding to guard
against abuse. The Worker honours `env.RATE_LIMITER` if present.

## Read stats

```bash
curl -H "Authorization: Bearer $STATS_TOKEN" \
  https://unplug-tracker.emin-by.workers.dev/stats
```

Returns active users in the last 7 days, all-time unique devices
(`allTimeUsers`), per-version counts, and daily active counts (default last 30
days, `?days=1..90`). Only aggregates are returned.

## Public stats endpoint

`GET /public-stats` returns the same aggregate data without a token (last 30
daily rows, CORS enabled, cached for 5 minutes) for the unlisted stats page at
`docs/stats.html`. It returns no device hashes or personal data. The `/stats`
endpoint remains token-protected.

## Retention

A scheduled Worker run prunes `devices` older than 30 days and `device_daily`
older than 60 days. `unique_devices` is retained indefinitely as one HMAC
device hash per device so the all-time unique count stays accurate across
inactivity and app versions; the raw Android ID is never stored.

## Migrations

`migrations/0001_unique_devices.sql` creates `unique_devices` and backfills it
from existing `devices` and `device_daily` rows:
