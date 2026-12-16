import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unplug/services/storage_service.dart';
import 'package:unplug/services/usage_tracker.dart';

/// The dashboard's reading of "usage today".
///
/// The bug this guards against was in the shape of the answer, not in the
/// arithmetic: the plugin hands back a *list of buckets* per package, and the
/// old code took the first entry for a package and returned only that bucket.
/// The first bucket is a slice that has already closed, so the number stopped
/// moving for the rest of the day — while the native limiter, which sums every
/// bucket, had long since blocked the group. Hence a dashboard that said "18m
/// left" over an app that would not open.
///
/// That can only be fixed by asking the platform for the aggregate, so the
/// tests here pin the call as well as the totals.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('usage_stats');
  final List<String> calls = <String>[];
  Map<String, Map<String, String>> stats = {};
  List<Map<String, String>> events = [];

  Map<String, String> entry(int foregroundMs) => {
        'totalTimeInForeground': foregroundMs.toString(),
      };

  Map<String, String> event(String type, DateTime at, String pkg) => {
        'eventType': type,
        'timeStamp': at.millisecondsSinceEpoch.toString(),
        'packageName': pkg,
        'className': '',
      };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService().init();
    calls.clear();
    stats = {};
    events = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'queryAndAggregateUsageStats') return stats;
      if (call.method == 'queryEvents') return events;
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('a group totals every app in it, in whole minutes', () async {
    stats = {
      'com.instagram.android': entry(12 * 60 * 1000 + 59000),
      'com.snapchat.android': entry(5 * 60 * 1000),
    };

    expect(
      await UsageTracker().getGroupUsage(
        const ['com.instagram.android', 'com.snapchat.android'],
      ),
      equals(17),
    );
  });

  // A package with no usage today is simply absent from the response; treating
  // that as an error would blank the whole dashboard over one unused app.
  test('a package with no usage today counts as zero', () async {
    stats = {'com.instagram.android': entry(60 * 1000)};

    expect(
      await UsageTracker().getGroupUsage(
        const ['com.instagram.android', 'com.facebook.katana'],
      ),
      equals(1),
    );
    expect(await UsageTracker().getUsageTime('com.facebook.katana'), equals(0));
  });

  test('a single package reports its own minutes', () async {
    stats = {
      'com.instagram.android': entry(9 * 60 * 1000),
      'com.snapchat.android': entry(4 * 60 * 1000),
    };

    expect(
      await UsageTracker().getUsageTime('com.snapchat.android'),
      equals(4),
    );
  });

  // One aggregated query per call, rather than one per package: the per-package
  // path was the one that could return a single bucket.
  test('the platform is asked for the aggregate, once', () async {
    stats = {'com.instagram.android': entry(60 * 1000)};

    await UsageTracker()
        .getGroupUsage(const ['com.instagram.android', 'com.snapchat.android']);

    expect(calls, equals(['queryAndAggregateUsageStats']));
  });

  // The peak-time tile needs to know when in the day usage happened, which the
  // aggregated stats API cannot answer. Events are paired into intervals,
  // split across hour boundaries, and only tracked packages count.
  test('events are summed per local hour and split across hour boundaries',
      () async {
    final start = DateTime(2026, 12, 16);
    final end = DateTime(2026, 12, 17);
    events = [
      // 15 minutes in hour 14.
      event('1', DateTime(2026, 12, 16, 14, 10), 'com.instagram.android'),
      event('2', DateTime(2026, 12, 16, 14, 25), 'com.instagram.android'),
      // 10 minutes in hour 14, then 10 minutes in hour 15.
      event('1', DateTime(2026, 12, 16, 14, 50), 'com.snapchat.android'),
      event('2', DateTime(2026, 12, 16, 15, 10), 'com.snapchat.android'),
      // Untracked app: must not contribute.
      event('1', DateTime(2026, 12, 16, 15, 0), 'com.example.other'),
      event('2', DateTime(2026, 12, 16, 16, 0), 'com.example.other'),
      // ACTIVITY_STOPPED (23) also closes an interval.
      event('1', DateTime(2026, 12, 16, 16, 0), 'com.instagram.android'),
      event('23', DateTime(2026, 12, 16, 16, 5), 'com.instagram.android'),
    ];

    final buckets = await UsageTracker().getHourlyUsageSeconds(
      const ['com.instagram.android', 'com.snapchat.android'],
      start: start,
      end: end,
    );

    expect(buckets.length, 24);
    expect(buckets[14], 15 * 60 + 10 * 60);
    expect(buckets[15], 10 * 60);
    expect(buckets[16], 5 * 60);
    expect(buckets[0], 0);
  });
}
