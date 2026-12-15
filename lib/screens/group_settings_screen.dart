import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/app_group.dart';
import '../services/notification_permission.dart';
import '../services/settings_gate.dart';
import '../services/storage_service.dart';
import '../services/usage_tracker.dart';
import '../utils/formatting.dart';
import '../widgets/settings_challenge.dart';
import '../widgets/settings_section.dart';
import 'app_picker_screen.dart';

/// Everything that belongs to one group, on a page of its own.
///
/// This used to be a `CupertinoActionSheet` with seven rows. An action sheet
/// was the right shape while a group had two settings; it stopped being one
/// when the interstitials, the alerts and the bonus arrived, because it can
/// show neither a value nor a switch, and every new feature made the list
/// longer instead of the screen clearer.
class GroupSettingsScreen extends StatefulWidget {
  /// Groups are addressed by name: it is unique — the add-group dialog refuses
  /// duplicates and nothing renames a group — and a page must not hold an index
  /// into a list the user can reorder on the screen behind it.
  final String groupName;

  const GroupSettingsScreen({Key? key, required this.groupName})
      : super(key: key);

  @override
  State<GroupSettingsScreen> createState() => _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends State<GroupSettingsScreen>
    with SettingsChallenge {
  final StorageService _storage = StorageService();

  late List<AppGroup> _groups;
  late AppGroup _group;

  /// Reading for this group alone. The index no longer queries usage for every
  /// group just to draw a subtitle, so this page is where the number lives.
  int _usageMinutes = 0;

  /// True once a reading has come back. Before that the header shows dashes
  /// rather than a confident "0m used", which is the same lie the dashboard
  /// avoids while loading.
  bool _usageLoaded = false;

  @override
  void initState() {
    super.initState();
    _groups = _storage.loadGroups();
    final index = _groups.indexWhere((g) => g.name == widget.groupName);
    if (index >= 0) {
      _group = _groups[index];
    } else {
      // Only reachable if the group was deleted from somewhere else between
      // the tap and this build. Keep the page usable rather than throwing.
      _group = AppGroup(
        name: widget.groupName,
        packageNames: const [],
        timeLimitMinutes: 30,
      );
      _groups.add(_group);
    }
    _loadUsage();
  }

  Future<void> _loadUsage() async {
    int used = 0;
    try {
      used = await UsageTracker().getGroupUsage(_group.packageNames);
    } catch (_) {
      // Usage access revoked, or the query failed. Zero is the reading the
      // dashboard also falls back to, so the two screens still agree.
    }
    if (!mounted) return;
    setState(() {
      _usageMinutes = used;
      _usageLoaded = true;
    });
  }

  Future<void> _save() => _storage.saveGroups(_groups);

  int get _bonusSeconds =>
      _storage.remainingBonusSeconds(_group.name, _usageMinutes);

  int get _effectiveLimit => _storage.effectiveLimitMinutes(
        _group.name,
        _group.timeLimitMinutes,
        _usageMinutes,
      );

  // ─── Header ───────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    final int used = _usageMinutes;
    final int effective = _effectiveLimit;
    final int remaining =
        effective == 0 ? 0 : (effective - used).clamp(0, effective);
    final bool exhausted = effective == 0 || used >= effective;
    final double progress =
        effective == 0 ? 1.0 : (used / effective).clamp(0.0, 1.0);
    final Color accent = exhausted
        ? const Color(0xFFFF3B30)
        : progress > 0.75
            ? const Color(0xFFFFD60A)
            : const Color(0xFF0A84FF);
    final int bonusMinutes = _bonusSeconds ~/ 60;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: settingsSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withOpacity(0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _usageLoaded ? '${formatMinutes(used)} used' : '— used',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        effective == 0
                            ? 'Blocked — always at the limit'
                            : 'of ${formatMinutes(effective)} daily limit'
                                '${bonusMinutes > 0 ? '  ·  incl. ${formatMinutes(bonusMinutes)} bonus' : ''}',
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  exhausted ? 'DONE' : '${formatMinutes(remaining)} left',
                  style: TextStyle(
                    color: accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    shadows: [
                      Shadow(color: accent.withOpacity(0.4), blurRadius: 8),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: const Color(0xFF2C2C2E),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
                minHeight: 5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Limit ────────────────────────────────────────────────────────────────

  Future<void> _editLimit() async {
    final int before = _group.timeLimitMinutes;
    int tempMinutes = before % 60;
    int tempHours = before ~/ 60;

    final totalMinutes = await showCupertinoModalPopup<int>(
      context: context,
      builder: (popupContext) => Container(
        height: 340,
        decoration: const BoxDecoration(
          color: Color(0xFF1C1C1E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const Text('Cancel',
                        style: TextStyle(color: Colors.white54)),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Text(
                    _group.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const Text('Save',
                        style: TextStyle(
                            color: Color(0xFF0A84FF),
                            fontWeight: FontWeight.bold)),
                    // Returns the chosen total rather than applying it, so the
                    // direction can be compared against the old value with the
                    // picker already closed.
                    onPressed: () => Navigator.pop(
                        popupContext, tempHours * 60 + tempMinutes),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            const SizedBox(height: 4),
            const Text('Daily Time Limit',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            Expanded(
              child: CupertinoTimerPicker(
                mode: CupertinoTimerPickerMode.hm,
                initialTimerDuration: Duration(minutes: before),
                onTimerDurationChanged: (d) {
                  tempHours = d.inHours;
                  tempMinutes = d.inMinutes % 60;
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (totalMinutes == null) return;

    // More time is a looser limit and costs a wait; less time is the user
    // tightening their own guard, which is free. Re-saving the number that was
    // already there is not a change at all and must not charge for one.
    await applyLoosening(() async {
      setState(() => _group.timeLimitMinutes = totalMinutes);
      await _save();
    }, loosens: loosensBudget(before, totalMinutes));
  }

  Future<void> _editGroupApps() async {
    final group = _group;
    final selected = await Navigator.of(context).push<List<String>>(
      CupertinoPageRoute(
        builder: (_) => AppPickerScreen(
          initialSelection: group.packageNames,
          groupName: group.name,
        ),
      ),
    );
    if (selected == null) return;
    setState(() => group.packageNames = selected);
    await _save();
    await _loadUsage();
  }

  // ─── Guards ───────────────────────────────────────────────────────────────

  Future<void> _setOpenGate(bool value) async {
    setState(() => _group.openGateEnabled = value);
    await _save();
  }

  Future<void> _toggleOpenGate(bool value) async {
    // On free, off challenged: switching a guard on is the user arming it, and
    // charging for that is a setting they cannot arm without permission.
    if (value) {
      await _setOpenGate(true);
    } else {
      confirmChange(() => _setOpenGate(false));
    }
  }

  Future<void> _editBreakReminder() async {
    final group = _group;
    final bool wasEnabled = group.breakReminderEnabled;
    final int beforeMinutes = group.breakReminderMinutes;

    final result = await showCupertinoModalPopup<_BreakReminderResult>(
      context: context,
      builder: (popupContext) => _BreakReminderSheet(
        initialEnabled: wasEnabled,
        initialMinutes: group.breakReminderMinutes,
        onCancel: () => Navigator.pop(popupContext),
        onSave: (enabled, minutes) =>
            Navigator.pop(popupContext, _BreakReminderResult(enabled, minutes)),
      ),
    );
    if (result == null) return;

    Future<void> apply() async {
      setState(() {
        group.breakReminderEnabled = result.enabled;
        group.breakReminderMinutes = result.minutes;
      });
      await _save();
    }

    // Nothing actually changed — saving the sheet untouched is not a change
    // and must not open a challenge for one.
    if (result.enabled == wasEnabled && result.minutes == beforeMinutes) {
      return;
    }

    // Switching it on is free, and so is picking the interval in the same
    // pass: that is arming the guard, not weakening it.
    if (!wasEnabled && result.enabled) {
      await apply();
      return;
    }

    // Turning it off takes the guard away, whichever interval is stored
    // alongside it.
    if (wasEnabled && !result.enabled) {
      confirmChange(apply);
      return;
    }

    // Retuning a live reminder. Shorter interrupts sooner, which is the user
    // tightening their own guard and free; only a longer interval asks.
    await applyLoosening(
      apply,
      loosens: loosensBudget(beforeMinutes, result.minutes),
    );
  }

  Future<void> _editTimeAlerts() async {
    final group = _group;
    final beforeMinutes = group.timeAlertMinutes.toSet();
    final beforePercentages = group.timeAlertPercentages.toSet();
    final minutes = Set<int>.from(beforeMinutes);
    final percentages = Set<int>.from(beforePercentages);

    final selection = await showCupertinoModalPopup<_TimeAlertsSelection>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => CupertinoActionSheet(
          title: Text('${group.name} time alerts'),
          message: const Text(
            'A notification when this group is down to the time you pick. '
            'Adding one is free; removing one asks for a challenge.',
          ),
          actions: [
            for (final value in [60, 30, 15, 5])
              CupertinoActionSheetAction(
                onPressed: () => setSheetState(() {
                  if (!minutes.add(value)) minutes.remove(value);
                }),
                child: Text(
                    '${minutes.contains(value) ? '✓ ' : ''}$value minutes left'),
              ),
            for (final value in [75, 50, 25, 10])
              CupertinoActionSheetAction(
                onPressed: () => setSheetState(() {
                  if (!percentages.add(value)) percentages.remove(value);
                }),
                child: Text(
                    '${percentages.contains(value) ? '✓ ' : ''}$value% of time left'),
              ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(
                sheetContext,
                _TimeAlertsSelection(
                    Set<int>.from(minutes), Set<int>.from(percentages)),
              ),
              child: const Text('Done',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheetContext),
            child: const Text('Cancel'),
          ),
        ),
      ),
    );
    if (selection == null) return;

    final selectedMinutes = selection.minutes.toList()..sort();
    final selectedPercentages = selection.percentages.toList()
      ..sort((a, b) => b.compareTo(a));
    final enabled =
        selectedMinutes.isNotEmpty || selectedPercentages.isNotEmpty;

    // Opening the sheet and closing it with Done changes nothing, and must not
    // open a challenge for it.
    if (_sameInts(selectedMinutes, group.timeAlertMinutes) &&
        _sameInts(selectedPercentages, group.timeAlertPercentages)) {
      return;
    }

    // An alert only interrupts the user sooner: adding one is arming a guard,
    // so it is free. Removing one takes a warning away, which is the loosening
    // direction and asks for the challenge.
    final removesWarning =
        beforeMinutes.difference(selection.minutes).isNotEmpty ||
            beforePercentages.difference(selection.percentages).isNotEmpty;

    Future<void> apply() async {
      setState(() {
        group.timeAlertMinutes = selectedMinutes;
        group.timeAlertPercentages = selectedPercentages;
        group.timeAlertEnabled = enabled;
      });
      await _save();
      if (enabled) await _ensureNotificationPermission();
    }

    if (removesWarning) {
      confirmChange(() => apply());
    } else {
      await apply();
    }
  }

  static bool _sameInts(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Android 13+ drops every notification until the runtime permission is
  /// granted. Saving is independent of the answer: the alert is configured
  /// either way, and the dialog says where to allow it.
  Future<void> _ensureNotificationPermission() async {
    if (await NotificationPermission.isGranted()) return;
    final granted = await NotificationPermission.request();
    if (granted || !mounted) return;
    await showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Notifications are off'),
        content: const Text(
          'Android will not show time alerts until notifications are allowed '
          'for Unplug. The alert is saved either way.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Not now'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            child: const Text('Open settings'),
            onPressed: () {
              Navigator.pop(ctx);
              NotificationPermission.openSettings();
            },
          ),
        ],
      ),
    );
  }

  // ─── Bonus and deletion ───────────────────────────────────────────────────

  void _removeBonus() {
    final int bonus = _bonusSeconds;
    confirmChange(() {
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Remove Bonus Time'),
          content: Text(
              'Remove ${formatSeconds(bonus)} bonus time from "${_group.name}"?'),
          actions: [
            CupertinoDialogAction(
              child: const Text('Cancel'),
              onPressed: () => Navigator.pop(ctx),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              child: const Text('Remove'),
              onPressed: () async {
                await _storage.resetBonusSeconds(_group.name);
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadUsage();
              },
            ),
          ],
        ),
      );
    });
  }

  void _deleteGroup() async {
    final confirm = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Delete Group'),
        content: Text('Are you sure you want to delete "${_group.name}"?'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Delete'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    _groups.removeWhere((g) => g.name == _group.name);
    await _save();
    if (mounted) Navigator.of(context).pop();
  }

  String get _alertSummary {
    final parts = <String>[];
    if (_group.timeAlertMinutes.isNotEmpty) {
      parts.add(_group.timeAlertMinutes.map((m) => '${m}m').join(' '));
    }
    if (_group.timeAlertPercentages.isNotEmpty) {
      parts.add(_group.timeAlertPercentages.map((p) => '$p%').join(' '));
    }
    return parts.isEmpty ? 'Off' : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final int bonusSeconds = _bonusSeconds;

    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      navigationBar: CupertinoNavigationBar(
        middle: Text(_group.name, style: const TextStyle(color: Colors.white)),
        previousPageTitle: 'Settings',
        backgroundColor: const Color(0xFF0F0F0F).withOpacity(0.9),
        border: null,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const SizedBox(height: 12),
            _buildHeader(),
            SettingsSection(
              header: 'LIMIT',
              children: [
                SettingsTile(
                  icon: CupertinoIcons.timer,
                  title: 'Daily Time Limit',
                  value: formatMinutes(_group.timeLimitMinutes),
                  onTap: _editLimit,
                ),
                SettingsTile(
                  icon: CupertinoIcons.square_grid_2x2,
                  title: 'Apps in Group',
                  subtitle: 'Adding apps gives the group more to spend time in',
                  value: '${_group.packageNames.length}',
                  onTap: () => confirmChange(() => _editGroupApps()),
                ),
              ],
            ),
            SettingsSection(
              header: 'GUARDS',
              footer: 'Switching a guard on is free. Turning it off takes the '
                  'wait or the typing challenge — the direction that removes '
                  'friction is always the one that asks.',
              children: [
                SettingsSwitchTile(
                  icon: CupertinoIcons.lock_shield_fill,
                  title: 'Open Gate',
                  subtitle: _group.openGateEnabled
                      ? 'Asks before every launch'
                      : 'Apps open directly',
                  subtitleColor:
                      _group.openGateEnabled ? const Color(0xFF30D158) : null,
                  value: _group.openGateEnabled,
                  onChanged: _toggleOpenGate,
                ),
                SettingsTile(
                  icon: CupertinoIcons.pause_circle_fill,
                  title: 'Break Reminder',
                  subtitle: 'Ask after continuous use',
                  value: _group.breakReminderEnabled
                      ? 'On · ${formatMinutes(_group.breakReminderMinutes)}'
                      : 'Off',
                  onTap: _editBreakReminder,
                ),
                SettingsTile(
                  icon: CupertinoIcons.bell_fill,
                  title: 'Time Alerts',
                  subtitle: 'A warning before the limit runs out',
                  value: _alertSummary,
                  onTap: _editTimeAlerts,
                ),
              ],
            ),
            if (bonusSeconds > 0)
              SettingsSection(
                header: 'BONUS',
                footer: 'Bonus time is added on top of the daily limit and is '
                    'spent as the group is used.',
                children: [
                  SettingsTile(
                    icon: CupertinoIcons.gift_fill,
                    iconColor: const Color(0xFF30D158),
                    title: 'Bonus Time Remaining',
                    value: formatSeconds(bonusSeconds),
                  ),
                  SettingsTile(
                    icon: CupertinoIcons.minus_circle,
                    destructive: true,
                    title: 'Remove Bonus Time',
                    onTap: _removeBonus,
                  ),
                ],
              ),
            SettingsSection(
              header: 'DANGER ZONE',
              children: [
                SettingsTile(
                  icon: CupertinoIcons.trash,
                  destructive: true,
                  title: 'Delete Group',
                  subtitle: 'Removes the group and its limits. The apps stay '
                      'installed.',
                  onTap: () => confirmChange(() => _deleteGroup()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What the break reminder sheet returns.
///
/// A named type rather than two positional values because the save handler has
/// to distinguish "off" from "on with an unchanged interval", and reading that
/// off a bare `(true, 10)` is guesswork.
class _BreakReminderResult {
  final bool enabled;
  final int minutes;

  const _BreakReminderResult(this.enabled, this.minutes);
}

/// What the time-alerts sheet was left with. Both sets are returned whole so
/// the caller can tell an added warning (free) from a removed one (gated)
/// instead of guessing from the final "on" flag.
class _TimeAlertsSelection {
  final Set<int> minutes;
  final Set<int> percentages;

  const _TimeAlertsSelection(this.minutes, this.percentages);
}

/// Sets the per-group break reminder: whether it is on, and how long
/// continuous use has to last before it asks.
///
/// One sheet for both, because the duration is meaningless while the switch is
/// off and turning the reminder on is the moment the number starts mattering —
/// splitting them across two screens is how a number gets set and then never
/// switched on.
class _BreakReminderSheet extends StatefulWidget {
  final bool initialEnabled;
  final int initialMinutes;
  final VoidCallback onCancel;

  /// Returns the requested values and closes. Whether the change costs a
  /// challenge is decided by the caller, which is the only place that knows
  /// whether the reminder was already on.
  final void Function(bool enabled, int minutes) onSave;

  const _BreakReminderSheet({
    required this.initialEnabled,
    required this.initialMinutes,
    required this.onCancel,
    required this.onSave,
  });

  @override
  State<_BreakReminderSheet> createState() => _BreakReminderSheetState();
}

class _BreakReminderSheetState extends State<_BreakReminderSheet> {
  static const int _floor = AppGroup.minBreakReminderMinutes;
  static const int _ceiling = AppGroup.maxBreakReminderMinutes;

  late bool _enabled;
  late int _minutes;
  late FixedExtentScrollController _ctl;

  @override
  void initState() {
    super.initState();
    _enabled = widget.initialEnabled;
    _minutes = widget.initialMinutes.clamp(_floor, _ceiling);
    _ctl = FixedExtentScrollController(initialItem: _minutes - _floor);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedStyle = TextStyle(
      color: CupertinoTheme.of(context).primaryColor,
      fontSize: 21.0 * (34 / 32),
    );
    final normalStyle = TextStyle(
      color: CupertinoTheme.of(context).textTheme.pickerTextStyle.color ??
          CupertinoColors.white,
      fontSize: 21.0 * (34 / 32),
    );
    final mutedStyle =
        normalStyle.copyWith(color: normalStyle.color!.withValues(alpha: 0.5));

    return Container(
      height: _enabled ? 340 : 190,
      decoration: const BoxDecoration(
        color: Color(0xFF1C1C1E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: widget.onCancel,
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white54)),
                ),
                const Text('Break Reminder',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  child: const Text('Save',
                      style: TextStyle(
                          color: Color(0xFF0A84FF),
                          fontWeight: FontWeight.bold)),
                  onPressed: () => widget.onSave(_enabled, _minutes),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text('Ask after continuous use',
                      style: TextStyle(color: Colors.white, fontSize: 15)),
                ),
                CupertinoSwitch(
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
              ],
            ),
          ),
          // The picker is only meaningful while the reminder is on, so it is
          // built out of the tree entirely when off rather than shown disabled.
          if (_enabled) ...[
            const SizedBox(height: 4),
            const Text('Continuous use before the reminder',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            Expanded(
              child: CupertinoPicker(
                itemExtent: 32.0,
                scrollController: _ctl,
                onSelectedItemChanged: (i) => _minutes = i + _floor,
                children: [
                  for (int i = _floor; i <= _ceiling; i++)
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(i < 10 ? '0$i' : '$i',
                              style: i == _minutes
                                  ? selectedStyle
                                  : mutedStyle),
                          const SizedBox(width: 6.0),
                          Text('min',
                              style: (i == _minutes
                                      ? selectedStyle
                                      : mutedStyle)
                                  .copyWith(fontSize: 17.0)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
