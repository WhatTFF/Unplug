import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unplug/generated/app_version.dart';
import 'package:unplug/services/active_user_tracker.dart';
import 'package:unplug/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storage = StorageService();
  final tracker = ActiveUserTracker();

  late List<({Uri uri, Map<String, Object?> payload})> requests;

  setUp(() async {
    ActiveUserTracker.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await storage.init();

    requests = [];
    ActiveUserTracker.debugEndpoint = 'https://tracker.test/ping';
    ActiveUserTracker.debugDeviceIdReader = () async => '0123456789abcdef';
    ActiveUserTracker.debugPingSender = (uri, payload, timeout) async {
      requests.add((uri: uri, payload: Map<String, Object?>.of(payload)));
      return true;
    };
  });

  tearDown(ActiveUserTracker.resetForTest);

  test('tracking is on by default', () {
    expect(storage.activeTrackerEnabled, isTrue);
  });

  test('opt-out persists', () async {
    expect(storage.activeTrackerEnabled, isTrue);
    await storage.setActiveTrackerEnabled(false);
    expect(storage.activeTrackerEnabled, isFalse);
  });

  test('nothing is sent before the user has seen the notice', () async {
    // setUp resets mock prefs, so the notice flag starts unset.
    await tracker.recordActivity();
    expect(requests, isEmpty);
    expect(storage.activeTrackerLastPingDay, isNull);
  });

  test('nothing is sent while opted out', () async {
    await storage.setActiveTrackerNoticeShown();
    await storage.setActiveTrackerEnabled(false);

    await tracker.recordActivity();

    expect(requests, isEmpty);
    expect(storage.activeTrackerLastPingDay, isNull);
  });

  test('payload carries version name and version code, nothing else',
      () async {
    await storage.setActiveTrackerNoticeShown();
    final now = DateTime(2026, 12, 20, 10);
    ActiveUserTracker.debugNow = () => now;

    await tracker.recordActivity();

    expect(requests, hasLength(1));
    expect(requests.single.uri, Uri.parse('https://tracker.test/ping'));
    expect(requests.single.payload, {
      'android_id': '0123456789abcdef',
      'version': AppVersion.name,
      'version_code': AppVersion.buildNumber,
    });
    expect(storage.activeTrackerLastPingDay, '2026-12-20');
  });

  test('at most one ping per local day, but a new day pings again', () async {
    await storage.setActiveTrackerNoticeShown();
    var now = DateTime(2026, 12, 20, 10);
    ActiveUserTracker.debugNow = () => now;

    await tracker.recordActivity();
    await tracker.recordActivity();
    await tracker.recordActivity();
    expect(requests, hasLength(1));
    expect(storage.activeTrackerLastPingDay, '2026-12-20');

    now = DateTime(2026, 12, 21, 0, 5);
    await tracker.recordActivity();
    expect(requests, hasLength(2));
    expect(storage.activeTrackerLastPingDay, '2026-12-21');
  });

  test('a new app version pings once more on the same day', () async {
    await storage.setActiveTrackerNoticeShown();
    final now = DateTime(2026, 12, 20, 10);
    ActiveUserTracker.debugNow = () => now;
    await storage.markActiveTrackerPinged('2026-12-20', '0.0.1+1');

    await tracker.recordActivity();
    await tracker.recordActivity();

    expect(requests, hasLength(1));
    expect(requests.single.payload['version'], AppVersion.name);
    expect(requests.single.payload['version_code'], AppVersion.buildNumber);
    expect(storage.activeTrackerLastPingDay, '2026-12-20');
    expect(storage.activeTrackerLastPingVersion, AppVersion.full);
  });

  test('a failed ping does not mark the day and retries after the backoff',
      () async {
    await storage.setActiveTrackerNoticeShown();
    var attempts = 0;
    ActiveUserTracker.debugPingSender = (uri, payload, timeout) async {
      attempts++;
      return attempts > 1;
    };
    var now = DateTime(2026, 12, 20, 10);
    ActiveUserTracker.debugNow = () => now;

    await tracker.recordActivity();
    expect(attempts, 1);
    expect(storage.activeTrackerLastPingDay, isNull);

    now = now.add(const Duration(minutes: 30));
    await tracker.recordActivity();
    expect(attempts, 1, reason: 'backoff avoids spamming on every resume');

    now = now.add(const Duration(hours: 1));
    await tracker.recordActivity();
    expect(attempts, 2);
    expect(storage.activeTrackerLastPingDay, '2026-12-20');
  });

  test('a missing Android ID skips the request entirely', () async {
    await storage.setActiveTrackerNoticeShown();
    ActiveUserTracker.debugDeviceIdReader = () async => null;

    await tracker.recordActivity();

    expect(requests, isEmpty);
    expect(storage.activeTrackerLastPingDay, isNull);
  });

  test('a sender that returns false leaves the day unmarked', () async {
    await storage.setActiveTrackerNoticeShown();
    ActiveUserTracker.debugPingSender = (uri, payload, timeout) async => false;

    await tracker.recordActivity();

    expect(storage.activeTrackerLastPingDay, isNull);
  });
}
