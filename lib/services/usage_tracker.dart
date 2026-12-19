import 'dart:developer' show log;
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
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

  /// Native implementation in MainActivity. The usage_stats plugin runs its
  /// queries synchronously on the Android main thread, so a startup refresh
  /// (one query per group plus the total) froze the UI and swallowed touches
  /// for seconds. This channel runs the same query on a background executor;
  /// tests and other platforms fall back to the plugin channel.
  static const MethodChannel _native = MethodChannel('unplug/usage');

  static bool? _useNativeOverride;

  /// Widget tests have no native handler and an unanswered channel future
  /// hangs; production Android always takes the native path.
  static bool get _useNative {
    final override = _useNativeOverride;
    if (override != null) return override;
    return !Platform.environment.containsKey('FLUTTER_TEST');
  }

  @visibleForTesting
  static set useNativeChannelForTesting(bool? value) {
    _useNativeOverride = value;
  }

  /// Start of the current usage day — midnight of the configured reset hour.
  DateTime _dayStart() {
    final h = StorageService().resetHour;
    final now = DateTime.now();
    return now.hour < h
        ? DateTime(now.year, now.month, now.day - 1, h)
        : DateTime(now.year, now.month, now.day, h);
  }

  /// Every package's foreground time since the reset hour, in milliseconds.
  ///
  /// Asks native Android first so the query cannot block the platform main
  /// thread. When that channel is absent (tests/other platforms) falls back to
  /// the usage_stats plugin's aggregate query.
  Future<Map<String, int>> _today() async {
    final startDate = _dayStart();
    final endDate = DateTime.now();
    log('UsageTracker: start=${startDate.toIso8601String()} '
        'end=${endDate.toIso8601String()}');
    if (_useNative) {
      try {
        final raw = await _native.invokeMethod<Map<dynamic, dynamic>>(
          'queryAggregatedUsage',
          {
            'start': startDate.millisecondsSinceEpoch,
            'end': endDate.millisecondsSinceEpoch,
          },
        );
        if (raw != null) {
          final out = <String, int>{};
          raw.forEach((key, value) {
            if (key is String && key.isNotEmpty) {
              out[key] = _toMs(value);
            }
          });
          return out;
        }
      } on MissingPluginException {
        // Fall through to the plugin channel.
      }
    }

    final stats =
        await UsageStats.queryAndAggregateUsageStats(startDate, endDate);
    return stats
        .map((pkg, info) => MapEntry(pkg, _toMs(info.totalTimeInForeground)));
  }

  /// Milliseconds, tolerating a missing or unparseable value rather than
  /// throwing the dashboard away over one entry.
  int _toMs(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  /// Returns usage time in minutes for a specific package today (reset hour
  /// configurable).
  Future<int> getUsageTime(String packageName) async {
    final stats = await _today();
    return ((stats[packageName.trim()] ?? 0) ~/ 60000);
  }

  /// Returns cumulative usage for a group in minutes.
  Future<int> getGroupUsage(List<String> packageNames) async {
    final stats = await _today();
    var totalMs = 0;
    for (final pkg in packageNames) {
      totalMs += stats[pkg.trim()] ?? 0;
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
    final events = await _queryEvents(startDate, endDate, tracked);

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
      final pkg = event.packageName.trim();
      if (!tracked.contains(pkg)) continue;
      final timestamp = int.tryParse(event.timeStamp);
      if (timestamp == null) continue;
      final type = event.eventType;
      if (type == '1') {
        final previous = open[pkg];
        if (previous != null) addInterval(previous, timestamp);
        open[pkg] = timestamp;
      } else if (type == '2' || type == '23') {
        final previous = open[pkg];
        if (previous != null) {
          addInterval(previous, timestamp);
          open.remove(pkg);
        }
      }
    }

    // Any interval still open at the end of the query is counted up to now.
    for (final startMs in open.values) {
      addInterval(startMs, endDate.millisecondsSinceEpoch);
    }
    return buckets;
  }

  /// Foreground transition events, fetched off the platform main thread when
  /// the native channel is present. Only the tracked packages are returned.
  Future<List<_UsageEvent>> _queryEvents(
    DateTime startDate,
    DateTime endDate,
    Set<String> tracked,
  ) async {
    if (_useNative) {
      try {
        final raw = await _native.invokeListMethod<dynamic>('queryEvents', {
          'start': startDate.millisecondsSinceEpoch,
          'end': endDate.millisecondsSinceEpoch,
          'packages': tracked.toList(),
        });
        if (raw != null) {
          return raw.whereType<Map>().map((event) {
            return _UsageEvent(
              packageName: event['packageName']?.toString().trim() ?? '',
              eventType: event['eventType']?.toString() ?? '',
              timeStamp: event['timeStamp']?.toString() ?? '',
            );
          }).toList();
        }
      } on MissingPluginException {
        // Fall through to the plugin channel.
      }
    }

    final events = await UsageStats.queryEvents(startDate, endDate);
    return events.map((event) {
      return _UsageEvent(
        packageName: event.packageName?.trim() ?? '',
        eventType: event.eventType ?? '',
        timeStamp: event.timeStamp ?? '',
      );
    }).toList();
  }
}

class _UsageEvent {
  final String packageName;
  final String eventType;
  final String timeStamp;

  const _UsageEvent({
    required this.packageName,
    required this.eventType,
    required this.timeStamp,
  });
}
