import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../services/settings_gate.dart';
import '../services/storage_service.dart';
import '../utils/formatting.dart';
import '../widgets/settings_challenge.dart';
import '../widgets/settings_section.dart';

/// The reward economy: what a wait is worth, and how long the wait is.
///
/// These two are one page because they are one bargain. Splitting them made the
/// index look shorter while making the trade impossible to see: "1m per 30s
/// wait" is a ratio, and a ratio cut in half reads as two unrelated numbers.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({Key? key}) : super(key: key);

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen>
    with SettingsChallenge {
  final StorageService _storage = StorageService();

  late int _bonusRewardSeconds;
  late int _waitSeconds;

  @override
  void initState() {
    super.initState();
    _bonusRewardSeconds = _storage.bonusRewardSeconds;
    _waitSeconds = _storage.waitSeconds;
  }

  Future<void> _editReward() async {
    final options = StorageService.bonusRewardOptions();
    final before = _bonusRewardSeconds;
    var selectedIndex = options.indexOf(_bonusRewardSeconds);
    if (selectedIndex < 0) {
      selectedIndex = options.indexOf(StorageService.defaultBonusRewardSeconds);
      if (selectedIndex < 0) selectedIndex = 0;
    }

    final value = await showCupertinoModalPopup<int>(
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
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const Text('Cancel',
                        style: TextStyle(color: Colors.white54)),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text(
                    'Reward per Wait',
                    style: TextStyle(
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
                    onPressed: () =>
                        Navigator.pop(popupContext, options[selectedIndex]),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            const Text('Time granted per wait',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            // The last entry is the ceiling, not a scroll target: bonus time is
            // never drawn back down, so this value permanently raises the day's
            // limit by that much for everyone who completes a wait.
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text(
                'Maximum 20m',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ),
            Expanded(
              // Bounded list from StorageService.bonusRewardOptions(), so it
              // cannot be scrolled past the cap.
              child: CupertinoPicker(
                itemExtent: 40,
                scrollController:
                    FixedExtentScrollController(initialItem: selectedIndex),
                onSelectedItemChanged: (i) => selectedIndex = i,
                children: options
                    .map((s) => Center(
                          child: Text(
                            formatSeconds(s),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 20),
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );

    if (value == null) return;

    // More time per wait is more free screen time for the same effort, so it
    // is the direction that loosens. Asking a price for *shortening* a wait
    // would be the mirror of the limit rule and just as wrong: the user would
    // not be able to make earning reward harder without permission.
    await applyLoosening(() async {
      setState(() => _bonusRewardSeconds = value);
      await _storage.saveBonusRewardSeconds(value);
    }, loosens: loosensBudget(before, value));
  }

  Future<void> _editWaitDuration() async {
    final before = _waitSeconds;

    final value = await showCupertinoModalPopup<int>(
      context: context,
      builder: (popupContext) => _WaitDurationSheet(
        initialSeconds: before,
        onCancel: () => Navigator.pop(popupContext),
        onSave: (value) => Navigator.pop(popupContext, value),
      ),
    );

    if (value == null) return;

    // The wait is a cost, so its direction is the other way round from a limit.
    // Making it longer is the user tightening the deal on themselves — same
    // effort, less reward — and that is free. Making it shorter buys the same
    // reward for less effort, which loosens the deal and asks the wait.
    await applyLoosening(() async {
      setState(() => _waitSeconds = value);
      await _storage.saveWaitSeconds(value);
    }, loosens: loosensCost(before, value));
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Rewards', style: TextStyle(color: Colors.white)),
        previousPageTitle: 'Settings',
        backgroundColor: const Color(0xFF0F0F0F).withOpacity(0.9),
        border: null,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const SizedBox(height: 12),
            SettingsSection(
              header: 'REWARD-TO-TIME RATIO',
              footer: 'A completed wait grants this much time on top of the '
                  "group's daily limit. More reward for the same effort, or a "
                  'shorter wait, is the permissive direction and asks for the '
                  'challenge. Tightening the deal is always free.',
              children: [
                SettingsTile(
                  icon: CupertinoIcons.play_rectangle_fill,
                  iconColor: const Color(0xFFFF9F0A),
                  title: 'Reward per Wait',
                  value: formatSeconds(_bonusRewardSeconds),
                  // Not behind a tap-level challenge: the direction is only
                  // known once a value has been picked, so the challenge is
                  // decided on save — see _editReward.
                  onTap: _editReward,
                ),
                SettingsTile(
                  icon: CupertinoIcons.clock_fill,
                  title: 'Wait Duration',
                  subtitle: '30s to 3m 59s',
                  value: formatSeconds(_waitSeconds),
                  onTap: _editWaitDuration,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Minute/second wheels for the bonus wait.
///
/// Styled to match the Daily Time Limit wheel exactly — same item extent, same
/// magnified type, same "min"/"sec" suffixes beside each number. Two pickers
/// side by side rather than CupertinoTimerPicker, whose `ms` mode builds a
/// 0–59 minute wheel with no way to bound it; the ceiling here is 3:59, so the
/// minute wheel has to stop at 3.
///
/// The floor and ceiling are enforced by snapping the wheels back rather than
/// by withholding options. Letting a user settle on 0:05 and only finding out
/// on save is worse than a wheel that refuses to sit there — this setting is
/// the user expressing how much friction they want, so a value the app will
/// not honour should not be selectable at all.
class _WaitDurationSheet extends StatefulWidget {
  final int initialSeconds;
  final VoidCallback onCancel;
  final ValueChanged<int> onSave;

  const _WaitDurationSheet({
    required this.initialSeconds,
    required this.onCancel,
    required this.onSave,
  });

  @override
  State<_WaitDurationSheet> createState() => _WaitDurationSheetState();
}

class _WaitDurationSheetState extends State<_WaitDurationSheet> {
  static const int _floor = StorageService.minWaitSeconds;
  static const int _ceiling = StorageService.maxWaitSeconds;

  /// CupertinoTimerPicker constants, mirrored so the two wheels in Settings
  /// are visually identical. Changing these desynchronises the wait picker
  /// from the Daily Time Limit picker.
  static const double _itemExtent = 32.0;
  static const double _magnification = 34 / 32;
  static const double _fontSize = 21.0;
  static const double _labelFontSize = 17.0;
  static const double _labelGap = 6.0;

  int _minutes = 0;
  int _seconds = 0;
  String? _warning;

  /// Re-created whenever a selection is rejected, so the wheels jump back
  /// rather than resting on a value that was refused.
  FixedExtentScrollController? _minuteCtl;
  FixedExtentScrollController? _secondCtl;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSeconds.clamp(_floor, _ceiling);
    _minutes = initial ~/ 60;
    _seconds = initial % 60;
    _minuteCtl = FixedExtentScrollController(initialItem: _minutes);
    _secondCtl = FixedExtentScrollController(initialItem: _seconds);
  }

  @override
  void dispose() {
    _minuteCtl?.dispose();
    _secondCtl?.dispose();
    super.dispose();
  }

  int get _total => _minutes * 60 + _seconds;

  void _onWheelChanged() {
    final total = _total;
    if (total < _floor || total > _ceiling) {
      // Recompute both wheels from the corrected total, because e.g. 0m05 and
      // 3m65 are both reachable and only one of them is the offending wheel.
      final corrected = total < _floor ? _floor : _ceiling;
      final oldMinuteCtl = _minuteCtl;
      final oldSecondCtl = _secondCtl;
      setState(() {
        _minutes = corrected ~/ 60;
        _seconds = corrected % 60;
        _warning = total < _floor
            ? 'Minimum wait is 30 seconds'
            : 'Maximum wait is 3 minutes 59 seconds';
        _minuteCtl = FixedExtentScrollController(initialItem: _minutes);
        _secondCtl = FixedExtentScrollController(initialItem: _seconds);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldMinuteCtl?.dispose();
        oldSecondCtl?.dispose();
      });
      return;
    }
    if (_warning != null) setState(() => _warning = null);
  }

  @override
  Widget build(BuildContext context) {
    // The selected row's type is scaled the way the limit picker scales it.
    final selectedStyle = TextStyle(
      color: CupertinoTheme.of(context).primaryColor,
      fontSize: _fontSize * _magnification,
    );
    final normalStyle = TextStyle(
      color: CupertinoTheme.of(context).textTheme.pickerTextStyle.color ??
          CupertinoColors.white,
      fontSize: _fontSize * _magnification,
    );
    final mutedStyle = normalStyle.copyWith(
      color: normalStyle.color!.withOpacity(0.5),
    );

    return Container(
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
                  onPressed: widget.onCancel,
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white54)),
                ),
                const Text('Wait Duration',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () =>
                      widget.onSave(_total.clamp(_floor, _ceiling)),
                  child: const Text('Save',
                      style: TextStyle(
                          color: Color(0xFF0A84FF),
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 4),
          const Text('Wait Duration',
              style: TextStyle(color: Colors.white54, fontSize: 13)),
          // Reserved height so the wheels do not shift when the message
          // appears and disappears.
          SizedBox(
            height: 18,
            child: Center(
              child: _warning == null
                  ? null
                  : Text(_warning!,
                      style: const TextStyle(
                          color: Color(0xFFFF9F0A), fontSize: 12)),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _wheel(
                    max: _ceiling ~/ 60,
                    unit: 'min',
                    value: _minutes,
                    controller: _minuteCtl!,
                    selectedStyle: selectedStyle,
                    mutedStyle: mutedStyle,
                    onChanged: (i) {
                      _minutes = i;
                      _onWheelChanged();
                    },
                  ),
                ),
                Expanded(
                  child: _wheel(
                    max: 59,
                    unit: 'sec',
                    value: _seconds,
                    controller: _secondCtl!,
                    selectedStyle: selectedStyle,
                    mutedStyle: mutedStyle,
                    onChanged: (i) {
                      _seconds = i;
                      _onWheelChanged();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One number wheel with its unit label beside every entry, laid out the
  /// way CupertinoTimerPicker does it — number, gap, unit — so "2 min" reads
  /// correctly at every row rather than only on the selected one.
  Widget _wheel({
    required int max,
    required String unit,
    required int value,
    required FixedExtentScrollController controller,
    required TextStyle selectedStyle,
    required TextStyle mutedStyle,
    required ValueChanged<int> onChanged,
  }) {
    return CupertinoPicker(
      itemExtent: _itemExtent,
      scrollController: controller,
      onSelectedItemChanged: onChanged,
      children: [
        for (int i = 0; i <= max; i++)
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(i < 10 ? '0$i' : '$i',
                    style: i == value ? selectedStyle : mutedStyle),
                const SizedBox(width: _labelGap),
                Text(unit,
                    style: (i == value ? selectedStyle : mutedStyle)
                        .copyWith(fontSize: _labelFontSize)),
              ],
            ),
          ),
      ],
    );
  }
}
