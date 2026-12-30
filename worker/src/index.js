// Cloudflare Worker for Unplug's anonymous active-user ping.
//
// POST /ping  { android_id, version, version_code }
// GET  /stats (Authorization: Bearer <STATS_TOKEN>) -> aggregate counts only
// GET  /public-stats -> same aggregate counts for the unlisted stats page
//
// The raw Android ID is never stored. It is HMAC-SHA256'd with TRACKER_SECRET
// and only the digest is written to D1. One row per digest keeps a device
// counted once across app opens, updates and reinstallations. A deleted app
// stops pinging, so it leaves the active count after ACTIVE_WINDOW_DAYS (7).
// unique_devices keeps the same digest for the all-time unique device count.

const ACTIVE_WINDOW_DAYS = 7;
const DAY_MS = 24 * 60 * 60 * 1000;
const MAX_BODY_BYTES = 1024;
const PUBLIC_STATS_DAYS = 30;

const VERSION_RE = /^\d+\.\d+\.\d+$/;
const ANDROID_ID_RE = /^[A-Za-z0-9_-]{4,128}$/;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === 'POST' && url.pathname === '/ping') {
      return handlePing(request, env);
    }
    if (request.method === 'GET' && url.pathname === '/stats') {
      return handleStats(request, env);
    }
    if (request.method === 'GET' && url.pathname === '/public-stats') {
      return handlePublicStats(env);
    }
    if (request.method === 'GET' && url.pathname === '/') {
      return json({ ok: true, service: 'unplug-active-tracker' }, 200);
    }
    return new Response('Not found', { status: 404 });
  },

  async scheduled(event, env, ctx) {
    ctx.waitUntil(prune(env));
  },
};

async function handlePing(request, env) {
  if (!env.TRACKER_SECRET) {
    return new Response('Tracker secret not configured', { status: 500 });
  }
  if (!env.DB) {
    return new Response('Database not configured', { status: 500 });
  }

  const declaredLength = Number(request.headers.get('content-length') || 0);
  if (declaredLength > MAX_BODY_BYTES) {
    return new Response('Payload too large', { status: 413 });
  }

  let body;
  try {
    const text = await request.text();
    if (text.length > MAX_BODY_BYTES) {
      return new Response('Payload too large', { status: 413 });
    }
    body = JSON.parse(text);
  } catch (_) {
    return new Response('Invalid JSON', { status: 400 });
  }
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    return new Response('Invalid payload', { status: 400 });
  }

  const androidId =
    typeof body.android_id === 'string' ? body.android_id.trim() : '';
  const version = typeof body.version === 'string' ? body.version.trim() : '';
  const versionCode = body.version_code;
  if (!ANDROID_ID_RE.test(androidId)) {
    return new Response('Invalid android_id', { status: 400 });
  }
  if (!VERSION_RE.test(version)) {
    return new Response('Invalid version', { status: 400 });
  }
  if (
    !Number.isInteger(versionCode) ||
    versionCode < 1 ||
    versionCode > 2147483647
  ) {
    return new Response('Invalid version_code', { status: 400 });
  }

  // Optional Cloudflare rate-limit binding. The IP is used only as a rate
  // limit key and is never written to D1 or logged by this Worker.
  if (env.RATE_LIMITER) {
    const ip = request.headers.get('CF-Connecting-IP');
    if (ip) {
      try {
        const { success } = await env.RATE_LIMITER.limit({ key: ip });
        if (!success) {
          return new Response('Too many requests', { status: 429 });
        }
      } catch (_) {
        // A limiter outage must not stop active-user counting.
      }
    }
  }

  const deviceHash = await hmacHex(env.TRACKER_SECRET, androidId);
  const now = Date.now();
  const day = new Date(now).toISOString().slice(0, 10);

  try {
    await env.DB.batch([
      env.DB.prepare(
        `INSERT INTO devices (device_hash, first_seen, last_seen, version, version_code)
         VALUES (?1, ?2, ?3, ?4, ?5)
         ON CONFLICT(device_hash) DO UPDATE SET
           last_seen = excluded.last_seen,
           version = excluded.version,
           version_code = excluded.version_code`,
      ).bind(deviceHash, now, now, version, versionCode),
      env.DB.prepare(
        `INSERT INTO unique_devices (device_hash, first_seen)
         VALUES (?1, ?2)
         ON CONFLICT(device_hash) DO NOTHING`,
      ).bind(deviceHash, now),
      env.DB.prepare(
        `INSERT INTO device_daily (device_hash, day, version, version_code)
         VALUES (?1, ?2, ?3, ?4)
         ON CONFLICT(device_hash, day) DO UPDATE SET
           version = excluded.version,
           version_code = excluded.version_code`,
      ).bind(deviceHash, day, version, versionCode),
    ]);
  } catch (e) {
    // Never log the payload or the ID.
    console.error('ping database error', e instanceof Error ? e.message : 'unknown');
    return new Response('Database error', { status: 500 });
  }

  return new Response(null, { status: 204 });
}

async function handleStats(request, env) {
  if (!env.STATS_TOKEN) {
    return new Response('Stats token not configured', { status: 503 });
  }
  if (!env.DB) {
    return new Response('Database not configured', { status: 500 });
  }
  const auth = request.headers.get('authorization') || '';
  if (auth !== `Bearer ${env.STATS_TOKEN}`) {
    return json({ error: 'unauthorized' }, 401);
  }

  const url = new URL(request.url);
  const requestedDays = Number(url.searchParams.get('days') || 30);
  const days = Number.isFinite(requestedDays)
    ? Math.min(90, Math.max(1, Math.trunc(requestedDays)))
    : 30;

  const result = await buildStats(env, days);
  if (!result.ok) {
    return json({ error: result.error }, result.status);
  }
  return json(result.payload, 200, { 'cache-control': 'no-store' });
}

async function handlePublicStats(env) {
  if (!env.DB) {
    return publicJson({ error: 'database not configured' }, 500);
  }

  const result = await buildStats(env, PUBLIC_STATS_DAYS);
  if (!result.ok) {
    return publicJson({ error: result.error }, result.status);
  }
  return publicJson(result.payload, 200, {
    'cache-control': 'public, max-age=300',
  });
}

async function buildStats(env, days) {
  const now = Date.now();
  const since = now - ACTIVE_WINDOW_DAYS * DAY_MS;
  const dailySince = new Date(now - days * DAY_MS).toISOString().slice(0, 10);

  try {
    const active = await env.DB.prepare(
      'SELECT COUNT(*) AS active FROM devices WHERE last_seen >= ?1',
    )
      .bind(since)
      .first();
    const allTime = await env.DB.prepare(
      'SELECT COUNT(*) AS total FROM unique_devices',
    ).first();
    const versions = await env.DB.prepare(
      `SELECT version, version_code, COUNT(*) AS users
       FROM devices
       WHERE last_seen >= ?1
       GROUP BY version, version_code
       ORDER BY users DESC, version_code DESC`,
    )
      .bind(since)
      .all();
    const daily = await env.DB.prepare(
      `SELECT day, COUNT(*) AS active
       FROM device_daily
       WHERE day >= ?1
       GROUP BY day
       ORDER BY day DESC`,
    )
      .bind(dailySince)
      .all();

    return {
      ok: true,
      payload: {
        activeWindowDays: ACTIVE_WINDOW_DAYS,
        activeUsers: Number(active?.active ?? 0),
        allTimeUsers: Number(allTime?.total ?? 0),
        versions: versions.results ?? [],
        daily: daily.results ?? [],
        generatedAt: new Date(now).toISOString(),
      },
    };
  } catch (e) {
    console.error('stats database error', e instanceof Error ? e.message : 'unknown');
    return { ok: false, status: 500, error: 'database error' };
  }
}

function publicJson(body, status = 200, headers = {}) {
  return json(body, status, {
    'access-control-allow-origin': '*',
    ...headers,
  });
}

async function prune(env) {
  if (!env.DB) return;
  const now = Date.now();
  // Keep the hashed device row for 30 days so a returning device keeps its
  // identity while active, but don't retain it forever. Daily rollups stay
  // compact and are only used in aggregate. unique_devices is intentionally
  // not pruned: its only purpose is the all-time unique device count.
  const deviceCutoff = now - 30 * DAY_MS;
  const dailyCutoff = new Date(now - 60 * DAY_MS).toISOString().slice(0, 10);
  try {
    await env.DB.batch([
      env.DB.prepare('DELETE FROM devices WHERE last_seen < ?1').bind(
        deviceCutoff,
      ),
      env.DB.prepare('DELETE FROM device_daily WHERE day < ?1').bind(
        dailyCutoff,
      ),
    ]);
  } catch (e) {
    console.error('prune error', e instanceof Error ? e.message : 'unknown');
  }
}

async function hmacHex(secret, value) {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'HMAC',
    key,
    encoder.encode(value),
  );
  return Array.from(new Uint8Array(signature))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function json(body, status = 200, headers = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      ...headers,
    },
  });
}
