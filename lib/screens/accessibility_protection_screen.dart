import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../services/settings_gate.dart';
import '../services/storage_service.dart';
import '../widgets/settings_challenge.dart';
import '../widgets/settings_section.dart';

/// Settings for the guard over Android's Accessibility settings page.
///
/// Guarded mode makes turning Unplug's Accessibility service off cost a wait or
/// a typing challenge, scaled by the chosen multiplier. Passing it opens the
/// guard for 3 minutes, then it re-locks automatically. Complete Lockdown has
/// no unlock at all and cannot be turned off from inside the app.
class AccessibilityProtectionScreen extends StatefulWidget {
  const AccessibilityProtectionScreen({Key? key}) : super(key: key);

  @override
  State<AccessibilityProtectionScreen> createState() =>
      _AccessibilityProtectionScreenState();
}

class _AccessibilityProtectionScreenState
    extends State<AccessibilityProtectionScreen>
    with SettingsChallenge {
  final StorageService _storage = StorageService();

  late bool _guard;
  late bool _lockdown;
  late int _multiplierTenths;

  static const Map<int, String> _multiplierLabels = {
    15: '1.5x',
    20: '2x',
    30: '3x',
    50: '5x',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _guard = _storage.accessibilityGuardEnabled;
    _lockdown = _storage.accessibilityLockdownEnabled;
    _multiplierTenths = _storage.accessibilityGuardMultiplierTenths;
  }

  int _waitFor(int tenths) => (_storage.waitSeconds * tenths + 9) ~/ 10;
  int _wordsFor(int tenths) => (50 * tenths) ~/ 10;
  String _labelFor(int tenths) => _multiplierLabels[tenths] ?? '1x';

  Future<void> _setGuard(bool value) async {
    if (value) {
      setState(() => _guard = true);
      await _storage.setAccessibilityGuardEnabled(true);
      return;
    }
    if (_lockdown) {
      await _showLockdownPermanent();
      return;
    }
    confirmChange(() async {
      setState(() => _guard = false);
      await _storage.setAccessibilityGuardEnabled(false);
    }, force: true, multiplierTenths: _multiplierTenths);
  }

  Future<void> _showLockdownPermanent() async {
    if (!mounted) return;
    await showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Complete Lockdown is on'),
        content: const Text(
          'Accessibility Protection and Complete Lockdown cannot be turned '
          'off inside Unplug. Uninstalling Unplug or clearing its app data '
          'resets everything.',
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('OK'),
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  Future<void> _setLockdown(bool value) async {
    if (!value) {
      await _showLockdownPermanent();
      return;
    }
    final confirm = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Enable Complete Lockdown?'),
        content: const Text(
          'Accessibility Protection and Complete Lockdown can never be turned '
          'off inside Unplug afterwards.\n\n'
          'The only way out is uninstalling Unplug or clearing its app data, '
          'which resets all settings. Android can still force-stop the app. '
          'Unplug cannot prevent that.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Lock Everything'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() {
      _guard = true;
      _lockdown = true;
    });
    await _storage.setAccessibilityLockdownEnabled(true);
  }

  Future<void> _editMultiplier() async {
    if (_lockdown) {
      await _showLockdownPermanent();
      return;
    }
    final selected = await showCupertinoModalPopup<int>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Unlock Multiplier'),
        message: const Text(
          'Multiplies both halves of the unlock challenge. The 3-minute '
          'unlock pass itself does not change.',
        ),
        actions: [
          for (final tenths in StorageService.accessibilityGuardMultiplierOptions)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, tenths),
              child: Column(
                children: [
                  Text(
                    _labelFor(tenths),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatWaitLabel(_waitFor(tenths))} wait · '
                    '${_wordsFor(tenths)} words',
                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                ],
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDestructiveAction: true,
          child: const Text('Cancel'),
          onPressed: () => Navigator.pop(ctx),
        ),
      ),
    );
    if (selected == null || selected == _multiplierTenths) return;

    final before = _multiplierTenths;
    Future<void> apply() async {
      setState(() => _multiplierTenths = selected);
      await _storage.saveAccessibilityGuardMultiplierTenths(selected);
    }

    // Higher multiplier = longer challenge = stricter = free. Lowering it is
    // the permissive direction, so while the guard is armed it costs the
    // current multiplied challenge. With the guard off there is no active
    // protection to loosen.
    if (_guard && loosensCost(before, selected)) {
      confirmChange(apply, force: true, multiplierTenths: before);
    } else {
      await apply();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String label = _labelFor(_multiplierTenths);
    final String cost = '${_labelFor(_multiplierTenths)} · '
        '${formatWaitLabel(_waitFor(_multiplierTenths))} / '
        '${_wordsFor(_multiplierTenths)} words';
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      navigationBar: CupertinoNavigationBar(
        middle: const Text(
          'Accessibility Protection',
          style: TextStyle(color: Colors.white),
        ),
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
              header: 'ACCESSIBILITY PROTECTION',
              footer: 'While on, Unplug covers Android\'s Accessibility '
                  'settings page for Unplug. Turning the service off needs a '
                  'challenge using the chosen multiplier, then opens the guard '
                  'for 3 minutes before re-locking automatically.\n\n'
                  'Android still allows force-stop, clearing app data or '
                  'uninstalling — Unplug cannot prevent those. Complete '
                  'Lockdown removes every in-app off path, but those escape '
                  'hatches stay free.',
              children: [
                SettingsSwitchTile(
                  icon: CupertinoIcons.lock_fill,
                  iconColor: _guard
                      ? const Color(0xFF30D158)
                      : const Color(0xFFFF3B30),
                  title: 'Prevent Turning Off Accessibility',
                  subtitle: _lockdown
                      ? 'Complete Lockdown is on — cannot be turned off'
                      : _guard
                          ? 'Unlock with a $label challenge for a 3-minute pass'
                          : 'Off — Accessibility can be turned off freely',
                  subtitleColor:
                      _lockdown || _guard ? const Color(0xFF30D158) : null,
                  value: _guard,
                  onChanged: _setGuard,
                ),
                SettingsTile(
                  icon: CupertinoIcons.clock_fill,
                  iconColor: const Color(0xFFFF9F0A),
                  title: 'Unlock Multiplier',
                  subtitle: _lockdown
                      ? 'Complete Lockdown has no unlock'
                      : 'Longer multiplier is free; lowering it asks',
                  value: _lockdown ? '—' : cost,
                  onTap: _lockdown ? _showLockdownPermanent : _editMultiplier,
                ),
                SettingsSwitchTile(
                  icon: CupertinoIcons.lock_fill,
                  iconColor: _lockdown
                      ? const Color(0xFF30D158)
                      : const Color(0xFFFF3B30),
                  title: 'Complete Lockdown',
                  subtitle: _lockdown
                      ? 'Permanent. Only uninstall or clearing app data resets it'
                      : 'Never turn off Accessibility Protection from inside '
                          'Unplug — no challenge can bypass it',
                  subtitleColor:
                      _lockdown ? const Color(0xFF30D158) : null,
                  value: _lockdown,
                  onChanged: _setLockdown,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
