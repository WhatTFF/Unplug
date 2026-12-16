import '../models/app_group.dart';
import 'storage_service.dart';

/// One usage day, broken down by group.
///
/// [groups] is empty for days recorded before this build existed: those only
/// have a total, and the per-group charts cannot invent a breakdown for them.
class DayRecord {
  final DateTime date;
  final Map<String, int> groups;
  final int? legacyTotal;
  final bool recorded;

  const DayRecord({
    required this.date,
    required this.groups,
    this.legacyTotal,
    this.recorded = true,
  });

  /// Minutes for the whole day. The group breakdown is authoritative when it
  /// exists; the legacy total is the fallback for older days.
  int get total => groups.isEmpty
      ? (legacyTotal ?? 0)
      : groups.values.fold(0, (sum, minutes) => sum + minutes);

  bool get hasBreakdown => groups.isNotEmpty;

  int minutesFor(String group) => groups[group] ?? 0;
}

/// One calendar week's daily average.
class WeekAverage {
  final DateTime start;
  final DateTime end;

  /// Average minutes per recorded day, or null when the week has no data at
  /// all. Null is drawn as a gap rather than as a zero-height bar, because
  /// "no data" and "used nothing" are different statements.
  final double? averageMinutes;
  final int totalMinutes;
  final int daysTracked;

  const WeekAverage({
    required this.start,
    required this.end,
    required this.averageMinutes,
    required this.totalMinutes,
    required this.daysTracked,
  });
}

/// Everything the statistics page shows for one group.
class GroupStatistics {
  final String name;
  final int limitMinutes;
  final int todayMinutes;
  final int yesterdayMinutes;
  final double? average7;
  final double? average30;
  final int? bestDayMinutes;
  final DateTime? bestDay;
  final int totalMinutes;
  final int daysTracked;

  /// Oldest first, seven entries, zeros included. The sparkline under each
  /// group's numbers reads this directly.
  final List<int> last7;

  const GroupStatistics({
    required this.name,
    required this.limitMinutes,
    required this.todayMinutes,
    required this.yesterdayMinutes,
    required this.average7,
    required this.average30,
    required this.bestDayMinutes,
    required this.bestDay,
    required this.totalMinutes,
    required this.daysTracked,
    required this.last7,
  });
}

/// The whole page, computed once per load.
class StatisticsSnapshot {
  final bool hasData;

  /// Last 30 usage days, oldest first, zeros included. The chart slices this
  /// down to seven when the week view is selected.
  final List<DayRecord> days;

  /// Last eight calendar weeks, oldest first.
  final List<WeekAverage> weeks;

  final List<GroupStatistics> groups;

  final int todayMinutes;
  final double? average7;
  final double? average30;
  final double? previousWeekAverage;
  final int? bestDayMinutes;
  final DateTime? bestDay;
  final int streakDays;
  final int trackedDays;
  final int totalMinutes;

  const StatisticsSnapshot({
    required this.hasData,
    required this.days,
    required this.weeks,
    required this.groups,
    required this.todayMinutes,
    required this.average7,
    required this.average30,
    required this.previousWeekAverage,
    required this.bestDayMinutes,
    required this.bestDay,
    required this.streakDays,
    required this.trackedDays,
    required this.totalMinutes,
  });

  List<DayRecord> get last7 => days.length <= 7
      ? days
      : days.sublist(days.length - 7);

  /// Percent change from the previous seven days, or null when there is no
  /// previous week to compare against.
  double? get weekChangePercent {
    final current = average7;
    final previous = previousWeekAverage;
    if (current == null || previous == null || previous <= 0) return null;
    return (current - previous) / previous * 100;
  }

  GroupStatistics? get topGroupToday {
    for (final group in groups) {
      if (group.todayMinutes > 0) return group;
    }
    return null;
  }
}

/// Builds the statistics page from the local history.
///
/// Pure aggregation over [StorageService]'s two history maps. No network, no
/// background work: opening the page is the only thing that makes it read.
class StatisticsService {
  final StorageService _storage;

  StatisticsService({StorageService? storage})
      : _storage = storage ?? StorageService();

  /// How many days the charts can look back on. Eight weeks of weekly
  /// averages need 56 days, and the 30-day view fits inside that.
  static const int windowDays = 56;

  StatisticsSnapshot build({List<AppGroup>? groups, DateTime? now}) {
    final clock = now ?? DateTime.now();
    final groupList = groups ?? _storage.loadGroups();
    final history = _storage.loadGroupDailyHistory();
    final legacyTotals = _storage.loadDailyHistory();

    final byKey = <String, DayRecord>{};
    for (final entry in history.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed == null) continue;
      byKey[entry.key] = DayRecord(date: parsed, groups: entry.value);
    }
    for (final entry in legacyTotals.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed == null) continue;
      final existing = byKey[entry.key];
      byKey[entry.key] = DayRecord(
        date: parsed,
        groups: existing?.groups ?? const {},
        legacyTotal: entry.value,
      );
    }

    // Walk backwards a day at a time and ask storage for that usage day's key.
    // Recomputing `dayKey(now - i days)` instead would double-subtract for a
    // user opening the app before the reset hour, and subtracting a Duration
    // would drift an hour across a DST change. Calendar arithmetic on the date
    // keeps the time-of-day fixed.
    final keys = <String>[];
    for (var i = 0; i < windowDays; i++) {
      final day = DateTime(
          clock.year, clock.month, clock.day - i, clock.hour, clock.minute);
      keys.add(_storage.dayKey(day));
    }
    final allDays = [
      for (final key in keys.reversed)
        byKey[key] ??
            DayRecord(
              date: DateTime.tryParse(key) ?? clock,
              groups: const {},
              recorded: false,
            ),
    ];
    final last30 = allDays.sublist(allDays.length - 30);
    final last7 = allDays.sublist(allDays.length - 7);
    final previous7 = allDays.sublist(allDays.length - 14, allDays.length - 7);

    final hasData = byKey.values.any((day) => day.total > 0);

    final best = byKey.values.where((day) => day.total > 0).fold<DayRecord?>(
          null,
          (current, day) =>
              current == null || day.total > current.total ? day : current,
        );

    final groupStats = <GroupStatistics>[];
    for (final group in groupList) {
      final groupDays =
          byKey.values.where((day) => day.groups.containsKey(group.name));
      int total = 0;
      int tracked = 0;
      var bestMinutes = 0;
      DateTime? bestDate;
      for (final day in groupDays) {
        final minutes = day.minutesFor(group.name);
        total += minutes;
        if (minutes > 0) tracked++;
        if (minutes > bestMinutes) {
          bestMinutes = minutes;
          bestDate = day.date;
        }
      }

      groupStats.add(
        GroupStatistics(
          name: group.name,
          limitMinutes: group.timeLimitMinutes,
          todayMinutes: allDays.last.minutesFor(group.name),
          yesterdayMinutes:
              allDays[allDays.length - 2].minutesFor(group.name),
          average7: _averageFor(group.name, last7),
          average30: _averageFor(group.name, last30),
          bestDayMinutes: bestDate == null ? null : bestMinutes,
          bestDay: bestDate,
          totalMinutes: total,
          daysTracked: tracked,
          last7: [for (final day in last7) day.minutesFor(group.name)],
        ),
      );
    }
    groupStats.sort((a, b) {
      final byToday = b.todayMinutes.compareTo(a.todayMinutes);
      if (byToday != 0) return byToday;
      final byTotal = b.totalMinutes.compareTo(a.totalMinutes);
      if (byTotal != 0) return byTotal;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    final weeks = _weeks(clock, byKey);
    final totalMinutes =
        byKey.values.fold<int>(0, (sum, day) => sum + day.total);
    final trackedDays = byKey.values.where((day) => day.total > 0).length;

    return StatisticsSnapshot(
      hasData: hasData,
      days: last30,
      weeks: weeks,
      groups: groupStats,
      todayMinutes: allDays.last.total,
      average7: _averageOf(last7),
      average30: _averageOf(last30),
      previousWeekAverage: _averageOf(previous7),
      bestDayMinutes: best?.total,
      bestDay: best?.date,
      streakDays: _streak(clock, byKey),
      trackedDays: trackedDays,
      totalMinutes: totalMinutes,
    );
  }

  /// Average per recorded day, not per calendar day. Days before the install
  /// have no record and must not drag the average down towards zero.
  double? _averageOf(List<DayRecord> days) {
    final recorded = days.where((day) => day.recorded).toList();
    if (recorded.isEmpty) return null;
    final total = recorded.fold<int>(0, (sum, day) => sum + day.total);
    return total / recorded.length;
  }

  /// Same rule per group: only days where that group had a record count, so a
  /// group added yesterday is not averaged over the week before it existed.
  double? _averageFor(String name, List<DayRecord> days) {
    final recorded =
        days.where((day) => day.groups.containsKey(name)).toList();
    if (recorded.isEmpty) return null;
    final total =
        recorded.fold<int>(0, (sum, day) => sum + day.minutesFor(name));
    return total / recorded.length;
  }

  /// Last eight calendar weeks, Monday to Sunday, oldest first.
  ///
  /// Calendar weeks rather than rolling seven-day blocks so "this week" means
  /// what a user reads on a calendar, and a Monday changeover is visible.
  List<WeekAverage> _weeks(DateTime now, Map<String, DayRecord> byKey) {
    final currentWeekStart = DateTime(
        now.year, now.month, now.day - (now.weekday - 1));

    final weeks = <WeekAverage>[];
    for (var offset = 7; offset >= 0; offset--) {
      final start = DateTime(currentWeekStart.year, currentWeekStart.month,
          currentWeekStart.day - 7 * offset);
      final end = DateTime(start.year, start.month, start.day + 6);
      final days = <DayRecord>[];
      for (var i = 0; i < 7; i++) {
        final day = DateTime(start.year, start.month, start.day + i);
        final record = byKey[_dateKey(day)];
        if (record != null) days.add(record);
      }
      final total = days.fold<int>(0, (sum, day) => sum + day.total);
      weeks.add(
        WeekAverage(
          start: start,
          end: end,
          averageMinutes: days.isEmpty ? null : total / days.length,
          totalMinutes: total,
          daysTracked: days.length,
        ),
      );
    }
    return weeks;
  }

  /// Consecutive days with any screen time, ending today. A day that has not
  /// been used yet is skipped rather than breaking the streak, so the number
  /// does not drop to zero every morning before the first unlock.
  int _streak(DateTime now, Map<String, DayRecord> byKey) {
    var streak = 0;
    for (var i = 0; i < StorageService.maxHistoryDays; i++) {
      final day =
          DateTime(now.year, now.month, now.day - i, now.hour, now.minute);
      final record = byKey[_storage.dayKey(day)];
      final used = record != null && record.total > 0;
      if (used) {
        streak++;
      } else if (i > 0) {
        break;
      }
    }
    return streak;
  }

  /// Date part of a usage-day key. [StorageService.dayKey] shifts the hour
  /// before formatting, which is wrong when the date is already the key.
  String _dateKey(DateTime date) =>
      date.toIso8601String().substring(0, 10);
}
