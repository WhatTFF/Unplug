import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../donate_screen.dart';
import '../services/donation_links.dart';
import '../services/statistics_service.dart';
import '../services/storage_service.dart';
import '../services/usage_tracker.dart';
import '../utils/formatting.dart';
import '../widgets/github_star_link.dart';
import '../widgets/settings_section.dart';

/// Screen time history, read from this device and nowhere else.
///
/// Every number on this page comes from `SharedPreferences`: the dashboard
/// writes a total and a per-group breakdown once a day (and again whenever it
/// refreshes), and this page only aggregates what is already on disk. There is
/// no account, no sync and no request behind it, which is what the notice at
/// the top promises in plain words.
class StatisticsScreen extends StatefulWidget {
  /// Bumped by the tab shell when this tab becomes visible again, so a limit
  /// changed in settings is reflected the next time the user looks.
  final ValueListenable<int>? refresh;

  const StatisticsScreen({Key? key, this.refresh}) : super(key: key);

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final StorageService _storage = StorageService();
  final UsageTracker _tracker = UsageTracker();

  StatisticsSnapshot? _snapshot;
  bool _loading = true;
  bool _usageUnavailable = false;
  int _range = 7;

  /// Guards against a slow usage query landing after a newer one and putting
  /// yesterday's numbers back on screen.
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    widget.refresh?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refresh?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    if (_snapshot == null) {
      setState(() => _loading = true);
    }

    final groups = _storage.loadGroups();
    final usage = <String, int>{};
    var total = 0;
    var unavailable = false;

    final uniquePackages = <String>{};
    for (final group in groups) {
      try {
        final minutes = await _tracker.getGroupUsage(group.packageNames);
        usage[group.name] = minutes;
        uniquePackages.addAll(group.packageNames.map((p) => p.trim()));
      } catch (_) {
        // Usage access can be revoked while the app is open. The history on
        // disk is still valid, so show that rather than an error page.
        unavailable = true;
      }
    }
    if (!unavailable && uniquePackages.isNotEmpty) {
      try {
        total = await _tracker.getGroupUsage(uniquePackages.toList());
      } catch (_) {
        unavailable = true;
      }
    }

    // One event query for every group's packages powers the "peak time" tile.
    // Best effort: if events are unavailable the hourly history already on
    // disk is still aggregated.
    List<int>? hourlySeconds;
    try {
      final allPackages = <String>[
        for (final group in groups) ...group.packageNames,
      ];
      hourlySeconds = await _tracker.getHourlyUsageSeconds(allPackages);
    } catch (_) {
      // The event stream is an optional extra for the peak-time tile. The
      // aggregated usage call above is the one that decides whether usage
      // access is actually missing.
    }

    if (!mounted || token != _loadToken) return;

    final today = _storage.dayKey(DateTime.now());
    if (usage.isNotEmpty) {
      await _storage.saveGroupDailyEntry(today, usage);
    }
    if (!unavailable) {
      await _storage.saveDailyEntry(today, total);
    }
    if (hourlySeconds != null) {
      await _storage.saveHourlyEntry(today, hourlySeconds);
    }

    if (!mounted || token != _loadToken) return;
    setState(() {
      _usageUnavailable = unavailable;
      _snapshot = StatisticsService().build(groups: groups);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final hasData = snapshot != null && snapshot.hasData;

    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle:
                const Text('Statistics', style: TextStyle(color: Colors.white)),
            backgroundColor: const Color(0xFF0F0F0F).withOpacity(0.9),
            border: null,
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _load,
              child: const Icon(CupertinoIcons.arrow_clockwise,
                  color: Colors.white54, size: 20),
            ),
          ),
          SliverSafeArea(
            top: false,
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const _LocalOnlyNotice(),
                if (_usageUnavailable) const _UsageAccessNotice(),
                if (_loading && snapshot == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(
                      child: CupertinoActivityIndicator(
                          radius: 14, color: Colors.white54),
                    ),
                  )
                else if (!hasData)
                  const _NoDataCard()
                else ...[
                  _Overview(snapshot: snapshot),
                  _DailyChartCard(
                    snapshot: snapshot,
                    range: _range,
                    onRangeChanged: (value) => setState(() => _range = value),
                  ),
                  _WeeklyChartCard(snapshot: snapshot),
                  _GroupsCard(snapshot: snapshot),
                  _DayByDayCard(snapshot: snapshot),
                ],
                if (DonationLinks.isConfigured) const _DonateCard(),
                // Room for the floating bar over the last card.
                const SizedBox(height: 120),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Cards ──────────────────────────────────────────────────────────────────

const List<Color> _groupPalette = [
  Color(0xFF0A84FF),
  Color(0xFF30D158),
  Color(0xFFFF9F0A),
  Color(0xFFFF375F),
  Color(0xFFBF5AF2),
  Color(0xFF64D2FF),
  Color(0xFFFFD60A),
  Color(0xFF5E5CE6),
];

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const _Card({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: settingsSurface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: child,
      ),
    );
  }
}

class _DonateCard extends StatelessWidget {
  const _DonateCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(CupertinoIcons.heart_fill,
                  color: Color(0xFFFF5E5B), size: 18),
              SizedBox(width: 8),
              Text(
                'Support Unplug',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Unplug is free, has no ads and no accounts. Built by one '
            'developer — an 18-year-old. Donations are optional and change '
            'nothing about the app.',
            style: TextStyle(color: Colors.white54, fontSize: 12.5, height: 1.35),
          ),
          const SizedBox(height: 12),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            color: const Color(0xFF0A84FF),
            borderRadius: BorderRadius.circular(10),
            onPressed: () => Navigator.of(context).push(
              CupertinoPageRoute(builder: (_) => const DonateScreen()),
            ),
            child: const Text(
              'Donate',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 4),
          const GithubStarLink(
            color: Color(0xFF64D2FF),
            padding: EdgeInsets.only(top: 4),
          ),
        ],
      ),
    );
  }
}

class _LocalOnlyNotice extends StatelessWidget {
  const _LocalOnlyNotice();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF14251A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF30D158).withOpacity(0.35)),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(CupertinoIcons.lock_shield_fill,
                color: Color(0xFF30D158), size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'These statistics are stored locally on this device and are '
                'never uploaded anywhere.',
                style: TextStyle(
                  color: Color(0xFFB7E4C7),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UsageAccessNotice extends StatelessWidget {
  const _UsageAccessNotice();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CupertinoIcons.exclamationmark_triangle,
              color: Color(0xFFFF9F0A), size: 16),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              "Usage access is off, so today's reading could not be taken. "
              'The history already on this device is still shown.',
              style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoDataCard extends StatelessWidget {
  const _NoDataCard();

  @override
  Widget build(BuildContext context) {
    return const _Card(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      child: Column(
        children: [
          Icon(CupertinoIcons.chart_bar_alt_fill,
              size: 40, color: Colors.white24),
          SizedBox(height: 14),
          Text(
            'No data yet',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Unplug starts recording screen time the day it is installed. '
            'Use your phone for a while and the daily totals, weekly averages '
            'and per-group breakdowns will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  final StatisticsSnapshot snapshot;

  const _Overview({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final trend = snapshot.weekChangePercent;
    final top = snapshot.topGroupToday;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Overview',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Today',
                  value: formatMinutes(snapshot.todayMinutes),
                  footnote: top == null ? 'nothing yet' : top.name,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: '7-day average',
                  value: _average(snapshot.average7),
                  footnote: trend == null
                      ? 'no previous week'
                      : '${trend >= 0 ? '+' : '−'}'
                          '${trend.abs().round()}% vs last week',
                  footnoteColor: trend == null
                      ? null
                      : trend > 0
                          ? const Color(0xFFFF9F0A)
                          : const Color(0xFF30D158),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: '30-day average',
                  value: _average(snapshot.average30),
                  footnote: 'per recorded day',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'Peak time',
                  value: snapshot.peakWindow?.label ?? '—',
                  footnote: snapshot.peakWindow == null
                      ? 'needs usage history'
                      : 'busiest 2-hour window',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Worst day',
                  value: _average(snapshot.worstDayMinutes?.toDouble()),
                  footnote: snapshot.worstDay == null
                      ? '—'
                      : _shortDate(snapshot.worstDay!),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'All time',
                  value: formatMinutes(snapshot.totalMinutes),
                  footnote: '${snapshot.trackedDays} days tracked',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _average(double? value) {
    if (value == null) return '—';
    return formatMinutes(value.round());
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String? footnote;
  final Color? footnoteColor;

  const _StatTile({
    required this.label,
    required this.value,
    this.footnote,
    this.footnoteColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (footnote != null) ...[
            const SizedBox(height: 3),
            Text(
              footnote!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: footnoteColor ?? Colors.white38,
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyChartCard extends StatelessWidget {
  final StatisticsSnapshot snapshot;
  final int range;
  final ValueChanged<int> onRangeChanged;

  const _DailyChartCard({
    required this.snapshot,
    required this.range,
    required this.onRangeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final days = range == 7 ? snapshot.last7 : snapshot.days;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daily screen time',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              CupertinoSlidingSegmentedControl<int>(
                groupValue: range,
                backgroundColor: Colors.white10,
                thumbColor: const Color(0xFF0A84FF),
                children: const {
                  7: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text('7 days',
                        style: TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                  30: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text('30 days',
                        style: TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                },
                onValueChanged: (value) {
                  if (value != null) onRangeChanged(value);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          _DailyChart(key: ValueKey(range), days: days),
          const SizedBox(height: 10),
          Text(
            'Today is the right-most bar. Tap a bar for that day. Days with no '
            'record are drawn as a faint line, not a zero.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.28),
              fontSize: 10.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// The daily bar chart, with readable dates instead of clipped day numbers
/// and a tap-to-inspect popup for each day.
class _DailyChart extends StatefulWidget {
  final List<DayRecord> days;

  const _DailyChart({Key? key, required this.days}) : super(key: key);

  @override
  State<_DailyChart> createState() => _DailyChartState();
}

class _DailyChartState extends State<_DailyChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    final count = days.length;
    final maxValue = days.fold<int>(
      0,
      (current, day) => day.total > current ? day.total : current,
    );
    final selected = _selected;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final slotWidth = count == 0 ? 0.0 : width / count;
        final tooltipWidth = math.min(210.0, width);
        final double? tooltipLeft = selected == null
            ? null
            : ((selected + 0.5) * slotWidth - tooltipWidth / 2)
                .clamp(0.0, math.max(0.0, width - tooltipWidth));

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 118,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(
                          child: GestureDetector(
                            key: ValueKey('daily-bar-$i'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() {
                              _selected = _selected == i ? null : i;
                            }),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: count > 10 ? 1.0 : 3.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (count <= 7)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        _compactMinutes(days[i].total),
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: selected == i
                                              ? Colors.white
                                              : Colors.white54,
                                          fontSize: 9,
                                        ),
                                      ),
                                    )
                                  else
                                    const SizedBox(height: 12),
                                  Container(
                                    height: _dailyBarHeight(
                                        days[i].total, maxValue, 86),
                                    decoration: BoxDecoration(
                                      color: selected == i
                                          ? const Color(0xFF64D2FF)
                                          : days[i].total == 0
                                              ? Colors.white12
                                              : const Color(0xFF0A84FF),
                                      borderRadius:
                                          const BorderRadius.vertical(
                                              top: Radius.circular(3)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                _DayAxisLabels(days: days),
              ],
            ),
            if (selected != null && tooltipLeft != null)
              Positioned(
                left: tooltipLeft,
                top: 0,
                width: tooltipWidth,
                child: _DayTooltip(
                  day: days[selected],
                  onClose: () => setState(() => _selected = null),
                ),
              ),
          ],
        );
      },
    );
  }

  double _dailyBarHeight(int value, int maxValue, double maxHeight) {
    if (maxValue <= 0 || value <= 0) return 3;
    return math.max(3, value / maxValue * maxHeight);
  }
}

/// Dates under the daily chart. Seven days get one label per bar; thirty days
/// get roughly weekly labels with the day and month spelled out, so the axis
/// never degenerates into clipped single digits like "2".
class _DayAxisLabels extends StatelessWidget {
  final List<DayRecord> days;

  const _DayAxisLabels({required this.days});

  @override
  Widget build(BuildContext context) {
    if (days.length <= 7) {
      return Row(
        children: [
          for (final day in days)
            Expanded(
              child: Text(
                _weekdayShort(day.date),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: const TextStyle(color: Colors.white38, fontSize: 9.5),
              ),
            ),
        ],
      );
    }

    final indices = <int>[];
    for (var i = 0; i < days.length; i += 7) {
      indices.add(i);
    }
    final last = days.length - 1;
    if (indices.isNotEmpty && indices.last != last) {
      if (last - indices.last >= 4) {
        indices.add(last);
      } else {
        indices[indices.length - 1] = last;
      }
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final index in indices)
          Text(
            _shortDate(days[index].date),
            maxLines: 1,
            style: const TextStyle(color: Colors.white38, fontSize: 9.5),
          ),
      ],
    );
  }
}

class _DayTooltip extends StatelessWidget {
  final DayRecord day;
  final VoidCallback onClose;

  const _DayTooltip({required this.day, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final breakdown = day.groups.entries
        .where((entry) => entry.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _fullDate(day.date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(CupertinoIcons.xmark,
                      size: 12, color: Colors.white38),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            formatMinutes(day.total),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          if (breakdown.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 2,
              children: [
                for (final entry in breakdown)
                  Text(
                    '${entry.key} ${formatMinutes(entry.value)}',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 10),
                  ),
              ],
            )
          else if (day.total > 0 && day.legacyTotal != null)
            const Text(
              'Total only — recorded before per-group history',
              style: TextStyle(color: Colors.white38, fontSize: 9.5),
            )
          else
            const Text(
              'No usage recorded on this day',
              style: TextStyle(color: Colors.white38, fontSize: 9.5),
            ),
        ],
      ),
    );
  }
}

class _WeeklyChartCard extends StatelessWidget {
  final StatisticsSnapshot snapshot;

  const _WeeklyChartCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final weeks = snapshot.weeks;
    final values = [for (final week in weeks) week.averageMinutes];
    final labels = [for (final week in weeks) _shortDate(week.start)];

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Weekly average',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Average screen time per day, last eight weeks',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
          const SizedBox(height: 16),
          _BarChart(
            values: values,
            labels: labels,
            showValues: true,
            color: const Color(0xFF30D158),
            barAreaHeight: 80,
          ),
          const SizedBox(height: 10),
          Text(
            'The last bar is this week so far. A week with no recorded days '
            'is left blank rather than averaged to zero.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.28),
              fontSize: 10.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupsCard extends StatelessWidget {
  final StatisticsSnapshot snapshot;

  const _GroupsCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final visible = snapshot.groups.where((group) {
      return group.totalMinutes > 0 ||
          group.todayMinutes > 0 ||
          group.last7.any((minutes) => minutes > 0);
    }).toList();

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'By group',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            visible.isEmpty
                ? 'No group has recorded screen time yet.'
                : 'Today, the averages and the last seven days, per group',
            style: const TextStyle(color: Colors.white38, fontSize: 12),
          ),
          for (var i = 0; i < visible.length; i++) ...[
            const SizedBox(height: 14),
            _GroupBlock(
              group: visible[i],
              days: snapshot.last7,
              color: _groupPalette[
                  snapshot.groups.indexOf(visible[i]) % _groupPalette.length],
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupBlock extends StatelessWidget {
  final GroupStatistics group;
  final List<DayRecord> days;
  final Color color;

  const _GroupBlock({
    required this.group,
    required this.days,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final limit = group.limitMinutes;
    final over = limit > 0 && group.todayMinutes > limit;
    final fraction =
        limit <= 0 ? 0.0 : (group.todayMinutes / limit).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                group.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              formatMinutes(group.todayMinutes),
              style: TextStyle(
                color: over ? const Color(0xFFFF3B30) : color,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Stack(
            children: [
              Container(height: 5, color: Colors.white10),
              FractionallySizedBox(
                widthFactor: fraction,
                child: Container(
                  height: 5,
                  color: over ? const Color(0xFFFF3B30) : color,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _MiniStat(
                label: '7-day avg',
                value: group.average7 == null
                    ? '—'
                    : formatMinutes(group.average7!.round()),
              ),
            ),
            Expanded(
              child: _MiniStat(
                label: '30-day avg',
                value: group.average30 == null
                    ? '—'
                    : formatMinutes(group.average30!.round()),
              ),
            ),
            Expanded(
              child: _MiniStat(
                label: 'Worst day',
                value: group.worstDayMinutes == null
                    ? '—'
                    : formatMinutes(group.worstDayMinutes!),
              ),
            ),
            Expanded(
              child: _MiniStat(
                label: 'All time',
                value: formatMinutes(group.totalMinutes),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _BarChart(
          values: [for (final minutes in group.last7) minutes.toDouble()],
          labels: [
            for (final day in days) _weekdayShort(day.date).substring(0, 1)
          ],
          showValues: false,
          color: color,
          barAreaHeight: 26,
        ),
        const SizedBox(height: 2),
        Text(
          limit > 0
              ? '${formatMinutes(group.todayMinutes)} of '
                  '${formatMinutes(limit)} daily limit'
              : 'No daily limit',
          style: TextStyle(
            color: over ? const Color(0xFFFF3B30) : Colors.white38,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white38, fontSize: 9.5)),
        const SizedBox(height: 2),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _DayByDayCard extends StatelessWidget {
  final StatisticsSnapshot snapshot;

  const _DayByDayCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final days = snapshot.last7.reversed.toList();
    final colors = <String, Color>{};
    for (var i = 0; i < snapshot.groups.length; i++) {
      colors[snapshot.groups[i].name] =
          _groupPalette[i % _groupPalette.length];
    }

    // Only groups that actually appear in the window get a legend entry,
    // otherwise a new install lists every group beside a blank chart.
    final legend = <String>[];
    for (final day in days) {
      for (final entry in day.groups.entries) {
        if (entry.value > 0 && !legend.contains(entry.key)) {
          legend.add(entry.key);
        }
      }
    }

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Day by day',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'The last seven days, split by group',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
          const SizedBox(height: 14),
          for (final day in days) ...[
            _DayRow(day: day, colors: colors),
            const SizedBox(height: 10),
          ],
          if (legend.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final name in legend)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: colors[name] ?? _groupPalette.first,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        name,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 10.5),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final DayRecord day;
  final Map<String, Color> colors;

  const _DayRow({required this.day, required this.colors});

  @override
  Widget build(BuildContext context) {
    final segments = day.groups.entries
        .where((entry) => entry.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Row(
      children: [
        SizedBox(
          width: 46,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _weekdayShort(day.date),
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
              ),
              Text(
                _shortDate(day.date),
                style: const TextStyle(color: Colors.white38, fontSize: 10),
              ),
            ],
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 10,
              child: day.total == 0
                  ? Container(color: Colors.white10)
                  : Row(
                      children: [
                        for (final entry in segments)
                          Expanded(
                            flex: entry.value,
                            child: Container(
                              color: colors[entry.key] ?? _groupPalette.first,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 46,
          child: Text(
            formatMinutes(day.total),
            textAlign: TextAlign.right,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

// ─── Chart ──────────────────────────────────────────────────────────────────

/// A row of bars drawn with plain widgets rather than a painter.
///
/// The bars are proportional to the largest value in [values]. A null value
/// (a week with no recorded days) is drawn as a faint line, which is the whole
/// point: "no data" must not look like "zero minutes".
class _BarChart extends StatelessWidget {
  final List<double?> values;
  final List<String> labels;
  final bool showValues;
  final Color color;
  final double barAreaHeight;

  const _BarChart({
    required this.values,
    required this.labels,
    required this.showValues,
    required this.color,
    required this.barAreaHeight,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold<double>(
      0,
      (current, value) =>
          value != null && value > current ? value : current,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: values.length > 10 ? 1.0 : 3.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showValues)
                    Text(
                      values[i] == null
                          ? '—'
                          : _compactMinutes(values[i]!.round()),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: const TextStyle(
                          color: Colors.white54, fontSize: 9),
                    )
                  else
                    const SizedBox(height: 11),
                  const SizedBox(height: 4),
                  Container(
                    height: _height(maxValue, values[i]),
                    decoration: BoxDecoration(
                      color: values[i] == null || values[i] == 0
                          ? Colors.white12
                          : color,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 9),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  double _height(double maxValue, double? value) {
    if (maxValue <= 0 || value == null || value <= 0) return 3;
    return math.max(3, value / maxValue * barAreaHeight);
  }
}

// ─── Formatting helpers ─────────────────────────────────────────────────────

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _weekdays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

String _shortDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]}';

String _weekdayShort(DateTime date) => _weekdays[date.weekday - 1];

String _fullDate(DateTime date) =>
    '${_weekdayShort(date)}, ${date.day} ${_months[date.month - 1]} ${date.year}';

String _compactMinutes(int minutes) {
  if (minutes <= 0) return '0';
  if (minutes < 60) return '${minutes}m';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '${hours}h' : '${hours}h${rest.toString().padLeft(2, '0')}';
}
