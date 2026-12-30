import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/storage_service.dart';
import '../widgets/settings_challenge.dart';

/// Opened by the native guard when the user taps Unlock over Android's
/// Accessibility settings page.
///
/// Completing the multiplied wait/typing challenge writes a 3-minute unlock
/// timestamp that the native service reads. The guard stays armed and re-locks
/// automatically when the pass expires.
class AccessibilityUnlockScreen extends StatefulWidget {
  const AccessibilityUnlockScreen({Key? key}) : super(key: key);

  @override
  State<AccessibilityUnlockScreen> createState() =>
      _AccessibilityUnlockScreenState();
}

class _AccessibilityUnlockScreenState
    extends State<AccessibilityUnlockScreen>
    with SettingsChallenge {
  final StorageService _storage = StorageService();
  bool _unlocked = false;
  bool _promptShown = false;

  static const Map<int, String> _multiplierLabels = {
    15: '1.5x',
    20: '2x',
    30: '3x',
    50: '5x',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startChallenge());
  }

  void _startChallenge() {
    if (!mounted || _unlocked) return;
    setState(() => _promptShown = true);
    confirmChange(
      () {
        _grantPass();
      },
      force: true,
      multiplierTenths: _storage.accessibilityGuardMultiplierTenths,
    );
  }

  Future<void> _grantPass() async {
    await _storage.grantAccessibilityUnlockPass();
    if (mounted) setState(() => _unlocked = true);
  }

  void _leave() {
    // The service launched this activity from Settings; finishing returns
    // straight to the Accessibility page.
    SystemNavigator.pop();
  }

  String _costLine() {
    final tenths = _storage.accessibilityGuardMultiplierTenths;
    final label = _multiplierLabels[tenths] ?? '1x';
    final wait = (_storage.waitSeconds * tenths + 9) ~/ 10;
    final words = (50 * tenths) ~/ 10;
    return '$label challenge · ${formatWaitLabel(wait)} wait or '
        '$words words';
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: (_unlocked
                            ? const Color(0xFF30D158)
                            : const Color(0xFFFF3B30))
                        .withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _unlocked
                        ? CupertinoIcons.lock_open_fill
                        : CupertinoIcons.lock_fill,
                    size: 40,
                    color: _unlocked
                        ? const Color(0xFF30D158)
                        : const Color(0xFFFF3B30),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _unlocked
                      ? 'Unlocked for 3 minutes'
                      : 'Accessibility Protection',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _unlocked
                      ? 'Return to Accessibility settings and turn off Unplug '
                          'there if you need to. The guard re-locks itself '
                          'after 3 minutes.'
                      : 'Turning off Unplug\'s Accessibility service needs '
                          'the challenge below. Passing it unlocks the guard '
                          'for 3 minutes.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _costLine(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFFF9F0A),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 24),
                if (_unlocked)
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton.filled(
                      onPressed: _leave,
                      child: const Text('Back to Accessibility Settings'),
                    ),
                  )
                else ...[
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton.filled(
                      onPressed: _promptShown ? _startChallenge : null,
                      child: const Text('Start Challenge'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CupertinoButton(
                    onPressed: _leave,
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
