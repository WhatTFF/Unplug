import 'dart:developer' show log;
import 'package:usage_stats/usage_stats.dart';
import 'storage_service.dart';

/// Reads foreground usage from Android's UsageStats API.
///
/// This class is display-only. It powers the dashboard numbers and nothing
/// else — enforcement lives entirely in the native AccessibilityService,
/// which reads the same limits straight out of SharedPreferences and acts on
/// them without any Dart involvement.
///
/// This distinction used to be blurred: a Dart Timer polled limits here and
/// fired a "force close" MethodChannel call when a group was over budget. That
/// path could not do its job. It redirected to the launcher without checking
/// which app was in the foreground, so a stale timer firing while the user was
/// reading email would throw them to the home screen. It also never ran in
/// practice — every block relaunches Dart with FLAG_ACTIVITY_CLEAR_TASK, which
/// destroys the isolate and restarts the timer before it could reach five
/// minutes. The result was a mechanism that could only misfire, and silently
/// did nothing otherwise.
///
/// ─── One reading, not the first bucket ────────────────────────────────────
///
/// The API returns a *list of buckets*, not one total per package. Asking for
/// the range since the reset hour and taking the first entry per package —
/// which is what this did — therefore reported the oldest bucket and ignored
/// every later one.
///
/// That is why Refresh on the dashboard could look stuck. The first bucket for a
/// package is a slice that has already closed, so its `totalTimeInForeground`
/// never moves again for the rest of the day: the tile said "18m left" at noon
/// and the exact same thing at midnight, while the native limiter — which sums
/// every bucket, see `groupUsageMinutes` in UsageAccessibilityService — had long
/// since blocked the group. The dashboard and the limiter were not disagreeing
/// about the limit; they were reading two different numbers and calling both
/// "usage today".
///
/// [UsageStats.queryAndAggregateUsageStats] is the same query with the summing
/// done by the platform, so this now agrees with the limiter by construction
/// rather than by two implementations happening to match. It is also one channel
/// call per group instead of one per package.
///
/// It still cannot see the app that is in the foreground *right now* — Android
/// commits that interval only once it closes. The dashboard is only ever read
/// while Unplug itself is in front, so the restricted app being measured is
/// always backgrounded and already committed. The in-flight estimate the limiter
/// needs is therefore not needed here; if this ever starts reporting from a
/// foreground service, it will be.
class UsageTracker {
  static final UsageTracker _instance = UsageTracker._internal();
  factory UsageTracker() => _instance;
  UsageTracker._internal();

  /// Start of the current usage day — midnight of the configured reset hour.
  DateTime _dayStart() {
    final h = StorageService().resetHour;
    final now = DateTime.now();
    return now.hour < h
        ? DateTime(now.year, now.month, now.day - 1, h)
        : DateTime(now.year, now.month, now.day, h);
  }

  /// Every package's foreground time since the reset hour, in milliseconds as
  /// strings — the shape the plugin hands back.
  Future<Map<String, UsageInfo>> _today() async {
    final startDate = _dayStart();
    final endDate = DateTime.now();
    log('UsageTracker: start=${startDate.toIso8601String()} '
        'end=${endDate.toIso8601String()}');
    return UsageStats.queryAndAggregateUsageStats(startDate, endDate);
  }

  /// Milliseconds-as-string to whole minutes, tolerating a missing or
  /// unparseable value rather than throwing the dashboard away over one entry.
  int _toMinutes(String? totalTimeInForeground) =>
      (int.tryParse(totalTimeInForeground ?? '') ?? 0) ~/ 60000;

  /// Returns usage time in minutes for a specific package today (reset hour
  /// configurable).
  Future<int> getUsageTime(String packageName) async {
    final stats = await _today();
    return _toMinutes(stats[packageName.trim()]?.totalTimeInForeground);
  }

  /// Returns cumulative usage for a group in minutes.
  Future<int> getGroupUsage(List<String> packageNames) async {
    final stats = await _today();
    var totalMs = 0;
    for (final pkg in packageNames) {
      totalMs += int.tryParse(stats[pkg.trim()]?.totalTimeInForeground ?? '') ?? 0;
    }
    return totalMs ~/ 60000;
  }

  /// Foreground seconds per hour of the local clock (index 0 = 00:00–01:00)
  /// for [packageNames], over the current usage day or an explicit range.
  ///
  /// The aggregated stats API hands back one total per package; only the
  /// event stream knows when in the day that time was spent. Activity resume
  /// (1) opens an interval, pause/background (2) or stop (23) closes it, and
  /// an interval that crosses an hour boundary is split across both buckets.
  ///
  /// The event log is best-effort: Android keeps only a few days of events,
  /// and a package that never appears simply contributes zero. The caller
  /// decides whether a failed query should be treated as unavailable.
  Future<List<int>> getHourlyUsageSeconds(
    List<String> packageNames, {
    DateTime? start,
    DateTime? end,
  }) async {
    final buckets = List<int>.filled(24, 0);
    final tracked = packageNames
        .map((pkg) => pkg.trim())
        .where((pkg) => pkg.isNotEmpty)
        .toSet();
    if (tracked.isEmpty) return buckets;

    final startDate = start ?? _dayStart();
    final endDate = end ?? DateTime.now();
    final events = await UsageStats.queryEvents(startDate, endDate);

    void addInterval(int fromMs, int toMs) {
      final startMs = fromMs < startDate.millisecondsSinceEpoch
          ? startDate.millisecondsSinceEpoch
          : fromMs;
      final endMs = toMs > endDate.millisecondsSinceEpoch
          ? endDate.millisecondsSinceEpoch
          : toMs;
      var cursor = startMs;
      while (cursor < endMs) {
        final time = DateTime.fromMillisecondsSinceEpoch(cursor);
        final nextHour = DateTime(
          time.year,
          time.month,
          time.day,
          time.hour + 1,
        ).millisecondsSinceEpoch;
        final segmentEnd = endMs < nextHour ? endMs : nextHour;
        if (segmentEnd <= cursor) break;
        buckets[time.hour] += (segmentEnd - cursor) ~/ 1000;
        cursor = segmentEnd;
      }
    }

    final open = <String, int>{};
    for (final event in events) {
      final pkg = event.packageName?.trim() ?? '';
      if (!tracked.contains(pkg)) continue;
      final timestamp = int.tryParse(event.timeStamp ?? '');
      if (timestamp == null) continue;
      final cls = event.className?.trim() ?? '';
      final key = cls.isEmpty ? pkg : '$pkg|$cls';
      final type = event.eventType;
      if (type == '1') {
        final previous = open[key];
        if (previous != null) addInterval(previous, timestamp);
        open[key] = timestamp;
      } else if (type == '2' || type == '23') {
        final previous = open[key];
        if (previous != null) {
          addInterval(previous, timestamp);
          open.remove(key);
        }
      }
    }

    // Any interval still open at the end of the query is counted up to now.
    for (final startMs in open.values) {
      addInterval(startMs, endDate.millisecondsSinceEpoch);
    }
    return buckets;
  }
}
