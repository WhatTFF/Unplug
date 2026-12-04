import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../donate_screen.dart';
import 'donation_links.dart';

/// Grants bonus time in exchange for a timed wait.
///
/// This is a local timer dialog, not an advertisement. It contains no ad
/// SDK, contacts no ad network, and makes no network requests at all. It
/// carries one optional link: the donation page when donation URLs are
/// configured ([DonationLinks]), otherwise the project's own store. Either way
/// tapping it hands off to the browser via url_launcher, and the wait is
/// unaffected by whether you look.
///
/// The wait exists to cost something. How long it costs is the user's setting
/// ([StorageService.waitSeconds], 30s to 3m59s) — this class never decides
/// it. The
/// timer resets in full whenever the app is backgrounded or the window
/// shrinks, so it cannot be run away in split-screen or a floating window
/// while doing something else.
class RewardGate {
  static final RewardGate _instance = RewardGate._internal();
  factory RewardGate() => _instance;
  RewardGate._internal();

  /// Presents the wait dialog. [onRewardGranted] fires once the wait
  /// completes; [onCancelled] fires if the user backs out.
  ///
  /// [totalSeconds] is how long the wait runs, from [StorageService.waitSeconds]
  /// — the user's setting. Callers must not hardcode it.
  void showWait(
    BuildContext context,
    VoidCallback onRewardGranted,
    VoidCallback onCancelled, {
    required int totalSeconds,
    int accumulatedSeconds = 0,
  }) {
    _presentWaitScreen(
        context, onRewardGranted, onCancelled, accumulatedSeconds, totalSeconds);
  }

  void _presentWaitScreen(
    BuildContext context,
    VoidCallback onRewardGranted,
    VoidCallback onCancelled,
    int accumulatedSeconds,
    int totalSeconds,
  ) {
    showCupertinoDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _WaitDialog(
        totalSeconds: totalSeconds,
        accumulatedSeconds: accumulatedSeconds,
        onComplete: onRewardGranted,
        onCancel: onCancelled,
      ),
    );
  }
}

class _WaitDialog extends StatefulWidget {
  final int totalSeconds;
  final int accumulatedSeconds;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  const _WaitDialog({
    required this.totalSeconds,
    required this.accumulatedSeconds,
    required this.onComplete,
    required this.onCancel,
  });

  @override
  State<_WaitDialog> createState() => _WaitDialogState();
}

class _WaitDialogState extends State<_WaitDialog> with WidgetsBindingObserver {
  late int _remaining;
  late Timer _timer;
  bool _cancelled = false;
  bool _paused = false;

  /// True while the donation page sits above this dialog.
  ///
  /// The ticker freezes rather than resets: the donation page is not the user
  /// leaving the wait, and charging them their progress for reading it would
  /// punish the exact behaviour the screen is asking for. The freeze also
  /// keeps the completion `pop` from firing while a route above this dialog
  /// owns the navigator — that pop would close the donation page instead.
  bool _inDonation = false;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  Size? _fullSize;

  static String _formatSeconds(int totalSeconds) {
    if (totalSeconds < 60) return '${totalSeconds}s';
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return s == 0 ? '${m}m' : '${m}m ${s}s';
  }

  @override
  void initState() {
    super.initState();
    _remaining = widget.totalSeconds;
    WidgetsBinding.instance.addObserver(this);
    // Capture the initial full-screen size so we can detect
    // floating / split-screen / pop-up views where the window shrinks.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fullSize = MediaQuery.sizeOf(context);
    });
    _startTicker();
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
  }

  void _startTicker() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      // Frozen, not paused: no countdown, no reset, no completion pop while
      // the donation page owns the navigator.
      if (_inDonation) return;
      final size = MediaQuery.sizeOf(context);
      final isFullscreen =
          _fullSize == null ||
          (size.width >= _fullSize!.width - 1 &&
              size.height >= _fullSize!.height - 1);
      final isActive = _lifecycleState == AppLifecycleState.resumed && isFullscreen;

      if (!isActive) {
        if (!_paused) {
          setState(() {
            _paused = true;
            _remaining = widget.totalSeconds;
          });
        }
        return;
      }

      if (_paused) {
        setState(() {
          _paused = false;
          _remaining = widget.totalSeconds;
        });
        return;
      }

      if (_remaining > 0) {
        setState(() => _remaining--);
      } else {
        _timer.cancel();
        if (mounted && !_cancelled) {
          Navigator.of(context).pop();
          widget.onComplete();
        }
      }
    });
  }

  void _cancel() {
    _cancelled = true;
    _timer.cancel();
    Navigator.of(context).pop();
    widget.onCancel();
  }

  Future<void> _openDonations() async {
    setState(() => _inDonation = true);
    await Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => const DonateScreen()),
    );
    if (mounted) setState(() => _inDonation = false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: CupertinoAlertDialog(
        title: Text(DonationLinks.isConfigured ? 'Want to donate?' : 'Sponsor'),
        content: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: (DonationLinks.isConfigured
                        ? const Color(0xFFFF5E5B)
                        : const Color(0xFF0A84FF))
                    .withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                DonationLinks.isConfigured
                    ? CupertinoIcons.heart_fill
                    : CupertinoIcons.clock_fill,
                color: DonationLinks.isConfigured
                    ? const Color(0xFFFF5E5B)
                    : const Color(0xFF0A84FF),
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
            if (DonationLinks.isConfigured) ...[
              const Text(
                'Unplug is free and always will be.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'If it has helped, you can chip in. The wait is the same either way.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white54),
              ),
              const SizedBox(height: 6),
              CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _openDonations,
                child: Text(
                  'Donate',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: CupertinoTheme.of(context).primaryColor,
                  ),
                ),
              ),
            ] else ...[
              const Text(
                'Build & buy your own custom watch',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              GestureDetector(
                onTap: () async {
                  final uri = Uri.parse('https://yourwatch.no');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                child: Text(
                  'at yourwatch.no',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: CupertinoTheme.of(context).primaryColor,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              _paused
                  ? 'Paused — timer resets when Unplug is fully open'
                  : 'Wait ${_formatSeconds(_remaining)} for +time',
              style: const TextStyle(fontSize: 13, color: Colors.white54),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 200,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _paused
                      ? 0
                      : (widget.totalSeconds - _remaining) / widget.totalSeconds,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    CupertinoTheme.of(context).primaryColor,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: _cancel,
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}
