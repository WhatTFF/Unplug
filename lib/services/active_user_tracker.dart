import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../generated/app_version.dart';
import 'storage_service.dart';

typedef DeviceIdReader = Future<String?> Function();
typedef PingSender = Future<bool> Function(
  Uri endpoint,
  Map<String, Object?> payload,
  Duration timeout,
);

/// Anonymous "still active" ping, at most once per day, plus one immediately
/// after an app version update.
///
/// The server keeps one row per scrambled device ID and updates its last-seen
/// time. Reopening the app ten times, or reinstalling it on the same phone,
/// updates the same row instead of creating a second user. A deleted app simply
/// stops pinging, so the server drops it from the active count after seven days
/// without a ping.
///
/// Opt-out in Settings, on by default, and never blocks the UI. Only the
/// scrambled device ID, app version name and version code are sent — no usage
/// stats, groups, blocked apps or writing challenges.
class ActiveUserTracker {
  static final ActiveUserTracker _instance = ActiveUserTracker._internal();
  factory ActiveUserTracker() => _instance;
  ActiveUserTracker._internal();

  /// Override at build time with
  /// `--dart-define=UNPLUG_TRACKER_URL=https://<worker>/ping`.
  static const String configuredEndpoint = String.fromEnvironment(
    'UNPLUG_TRACKER_URL',
    defaultValue: 'https://unplug-tracker.emin-by.workers.dev/ping',
  );

  static const Duration requestTimeout = Duration(seconds: 5);

  /// After a failed attempt, do not retry on every resume in the same minute.
  static const Duration retryInterval = Duration(hours: 1);

  static const MethodChannel _channel = MethodChannel('app_closure');

  static DateTime? _lastAttemptAt;
  static bool _inFlight = false;

  @visibleForTesting
  static DeviceIdReader? debugDeviceIdReader;

  @visibleForTesting
  static PingSender? debugPingSender;

  @visibleForTesting
  static String? debugEndpoint;

  @visibleForTesting
  static DateTime Function() debugNow = DateTime.now;

  @visibleForTesting
  static void resetForTest() {
    _lastAttemptAt = null;
    _inFlight = false;
    debugDeviceIdReader = null;
    debugPingSender = null;
    debugEndpoint = null;
    debugNow = DateTime.now;
  }

  /// Records that the user is actively using Unplug right now.
  ///
  /// Safe to call from every action: launch, resume, a block screen, an open
  /// gate. It returns immediately once the opt-out, notice gate or once-a-day
  /// check says no, and any failure is swallowed.
  Future<void> recordActivity() async {
    final storage = StorageService();
    if (!storage.activeTrackerEnabled) return;
    if (!storage.activeTrackerNoticeShown) return;

    final now = debugNow();
    final day = localDay(now);
    if (storage.activeTrackerLastPingDay == day &&
        storage.activeTrackerLastPingVersion == AppVersion.full) {
      return;
    }
    if (_inFlight) return;

    final endpoint = (debugEndpoint ?? configuredEndpoint).trim();
    if (endpoint.isEmpty) return;
    final uri = Uri.tryParse(endpoint);
    if (uri == null || !uri.hasScheme) return;

    final lastAttempt = _lastAttemptAt;
    if (lastAttempt != null && now.difference(lastAttempt) < retryInterval) {
      return;
    }

    _inFlight = true;
    _lastAttemptAt = now;
    try {
      final readId = debugDeviceIdReader ?? _readAndroidId;
      final androidId = (await readId())?.trim();
      if (androidId == null || androidId.isEmpty) return;

      final payload = <String, Object?>{
        'android_id': androidId,
        'version': AppVersion.name,
        'version_code': AppVersion.buildNumber,
      };
      final send = debugPingSender ?? _postPing;
      final ok = await send(uri, payload, requestTimeout);
      if (ok) {
        await storage.markActiveTrackerPinged(day, AppVersion.full);
      }
    } catch (e) {
      // The ping is best-effort by design. A dead network must never affect
      // the app or show an error to the user.
      debugPrint('ActiveUserTracker: ping failed: $e');
    } finally {
      _inFlight = false;
    }
  }

  static String localDay(DateTime now) {
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static Future<String?> _readAndroidId() async {
    try {
      final id = await _channel.invokeMethod<String>('getAndroidId');
      return id?.trim();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> _postPing(
    Uri endpoint,
    Map<String, Object?> payload,
    Duration timeout,
  ) async {
    final client = HttpClient();
    try {
      client.connectionTimeout = timeout;
      client.userAgent = 'Unplug/${AppVersion.full}';
      final request = await client.postUrl(endpoint).timeout(timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      request.write(jsonEncode(payload));
      final response = await request.close().timeout(timeout);
      await response.drain<void>().timeout(timeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    } finally {
      client.close(force: true);
    }
  }
}
