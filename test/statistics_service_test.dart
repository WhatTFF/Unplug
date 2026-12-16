import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unplug/models/app_group.dart';
import 'package:unplug/services/statistics_service.dart';
import 'package:unplug/services/storage_service.dart';

/// The statistics page is only as good as this aggregation. These tests pin
/// the rules that are easy to get wrong: a missing day is not a zero day, a
/// day before the install is not in the average, and a legacy total still
/// counts even though it has no per-group breakdown.
void main() {
  final storage = StorageService();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await storage.init();
  });

  String keyDaysAgo(DateTime now, int days) =>
      storage.dayKey(now.subtract(Duration(days: days)));

  List<AppGroup> twoGroups() => [
        AppGroup(
          name: 'Social Media',
          packageNames: const ['com.instagram.android'],
          timeLimitMinutes: 30,
        ),
        AppGroup(
          name: 'Games',
          packageNames: const ['com.example.game'],
          timeLimitMinutes: 60,
        ),
      ];

  group('empty history', () {
    test('reports no data rather than an empty chart', () {
      final now = DateTime.now();
      final snapshot =
          StatisticsService(storage: storage).build(groups: twoGroups(), now: now);

      expect(snapshot.hasData, isFalse);
      expect(snapshot.todayMinutes, 0);
      expect(snapshot.average7, isNull);
      expect(snapshot.average30, isNull);
      expect(snapshot.worstDayMinutes, isNull);
      expect(snapshot.peakWindow, isNull);
      expect(snapshot.trackedDays, 0);
      expect(snapshot.weeks.every((week) => week.averageMinutes == null), isTrue);
      expect(snapshot.last7.every((day) => day.total == 0), isTrue);
    });

    test('a recorded day of zero usage is still no data', () async {
      final now = DateTime.now();
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 0),
        {'Social Media': 0, 'Games': 0},
      );
      await storage.saveDailyEntry(keyDaysAgo(now, 0), 0);

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      expect(snapshot.hasData, isFalse,
          reason: 'the page must not draw a chart of zeros for a fresh install');
    });
  });

  group('per-group history', () {
    test('sums today, averages recorded days and finds the worst day',
        () async {
      final now = DateTime.now();
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 0),
        {'Social Media': 40, 'Games': 10},
      );
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 1),
        {'Social Media': 20, 'Games': 0},
      );
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 2),
        {'Social Media': 30, 'Games': 5},
      );

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      expect(snapshot.hasData, isTrue);
      expect(snapshot.todayMinutes, 50);
      expect(snapshot.worstDayMinutes, 50,
          reason: '"worst day" is the day with the most screen time');
      expect(snapshot.trackedDays, 3);
      expect(snapshot.totalMinutes, 105);

      // Three recorded days in the window: (50 + 20 + 35) / 3.
      expect(snapshot.average7, closeTo(105 / 3, 0.001));
      expect(snapshot.last7.length, 7);
      expect(snapshot.last7.last.total, 50);

      final social = snapshot.groups.firstWhere((g) => g.name == 'Social Media');
      expect(social.todayMinutes, 40);
      expect(social.yesterdayMinutes, 20);
      expect(social.average7, closeTo(30, 0.001));
      expect(social.worstDayMinutes, 40);
      expect(social.totalMinutes, 90);
      expect(social.last7, [0, 0, 0, 0, 30, 20, 40]);
    });

    test('groups are ordered by today, then by all-time total', () async {
      final now = DateTime.now();
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 0),
        {'Social Media': 10, 'Games': 50},
      );

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      expect(snapshot.groups.first.name, 'Games');
      expect(snapshot.topGroupToday?.name, 'Games');
    });

    test('a lower reading never overwrites a day already stored', () async {
      final now = DateTime.now();
      final key = keyDaysAgo(now, 0);
      await storage.saveGroupDailyEntry(key, {'Social Media': 40});
      await storage.saveGroupDailyEntry(key, {'Social Media': 12});

      expect(storage.loadGroupDailyHistory()[key]!['Social Media'], 40);
    });

    test('a group added later is averaged only over days it existed', () async {
      final now = DateTime.now();
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 0),
        {'Social Media': 20, 'Games': 10},
      );
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 1),
        {'Social Media': 40},
      );

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);
      final games = snapshot.groups.firstWhere((g) => g.name == 'Games');

      expect(games.average7, 10,
          reason: 'the day before Games existed must not count as a zero');
    });
  });

  group('legacy totals', () {
    test('count towards the total chart without inventing group rows',
        () async {
      final now = DateTime.now();
      await storage.saveDailyEntry(keyDaysAgo(now, 0), 45);

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      expect(snapshot.hasData, isTrue);
      expect(snapshot.todayMinutes, 45);
      expect(snapshot.days.last.hasBreakdown, isFalse);
      expect(snapshot.groups.every((g) => g.todayMinutes == 0), isTrue);
    });

    test('the per-group record wins when both exist for a day', () async {
      final now = DateTime.now();
      final key = keyDaysAgo(now, 0);
      await storage.saveDailyEntry(key, 999);
      await storage.saveGroupDailyEntry(key, {'Social Media': 20, 'Games': 5});

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      expect(snapshot.todayMinutes, 25);
    });
  });

  group('peak window', () {
    test('is null until hourly history exists', () async {
      final now = DateTime.now();
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 0),
        {'Social Media': 20},
      );

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      expect(snapshot.peakWindow, isNull);
    });

    test('aggregates hours across days and picks the busiest two-hour window',
        () async {
      final now = DateTime.now();
      final dayOne = List<int>.filled(24, 0);
      dayOne[14] = 10 * 60;
      dayOne[15] = 20 * 60;
      final dayTwo = List<int>.filled(24, 0);
      dayTwo[14] = 5 * 60;
      await storage.saveHourlyEntry(keyDaysAgo(now, 1), dayOne);
      await storage.saveHourlyEntry(keyDaysAgo(now, 0), dayTwo);

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      // Hours 14 + 15 total 35 minutes; no other two-hour pair comes close.
      expect(snapshot.peakWindow, isNotNull);
      expect(snapshot.peakWindow!.label, '14:00–16:00');
      expect(snapshot.peakWindow!.totalSeconds, 35 * 60);
    });

    test('a later lower reading never erases an hour already recorded',
        () async {
      final now = DateTime.now();
      final key = keyDaysAgo(now, 0);
      final first = List<int>.filled(24, 0);
      first[9] = 600;
      final lower = List<int>.filled(24, 0);
      lower[9] = 120;
      await storage.saveHourlyEntry(key, first);
      await storage.saveHourlyEntry(key, lower);

      expect(storage.loadHourlyHistory()[key]![9], 600);
    });
  });

  group('weekly averages', () {
    test('there is one entry per week and the recorded day lands in one',
        () async {
      final now = DateTime.now();
      await storage.saveGroupDailyEntry(
        keyDaysAgo(now, 0),
        {'Social Media': 60},
      );

      final snapshot = StatisticsService(storage: storage)
          .build(groups: twoGroups(), now: now);

      expect(snapshot.weeks.length, 8);
      final withData =
          snapshot.weeks.where((week) => week.averageMinutes != null).toList();
      expect(withData.length, 1);
      expect(withData.single.averageMinutes, 60,
          reason: 'one recorded day at 60 minutes averages to 60, not 60/7');
      expect(withData.single.daysTracked, 1);
    });
  });
}
