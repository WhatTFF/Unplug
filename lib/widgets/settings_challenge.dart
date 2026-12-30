import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../services/message_verification.dart';
import '../services/reward_gate.dart';
import '../services/storage_service.dart';
import '../utils/no_paste_formatter.dart';

/// The challenge that guards the permissive direction of a settings change.
///
/// Shared by every settings screen so the rules cannot drift between the index,
/// a group's page and the rewards page. It reads the lock and the wait from
/// [StorageService] instead of taking them from the screen: a sub-page is a
/// separate route with its own state, and a cached "lock is on" flag that the
/// index owns would be one more thing that can disagree with storage.
///
/// The direction rule itself lives in `settings_gate.dart`; this mixin only
/// knows how to ask.
mixin SettingsChallenge<T extends StatefulWidget> on State<T> {
  final StorageService _challengeStorage = StorageService();

  /// Runs [action] directly when the lock is off, and behind "wait or type"
  /// when it is on.
  ///
  /// Callers pass only changes that *loosen* a setting. Tightening is always
  /// applied directly — see `settings_gate.dart` for why.
  ///
  /// [force] bypasses the global Settings Lock switch for locks that own their
  /// own gate (Accessibility Protection). [multiplierTenths] scales both
  /// halves of the challenge, 10 = 1x, 15 = 1.5x, 20 = 2x, 30 = 3x, 50 = 5x.
  void confirmChange(
    VoidCallback action, {
    bool force = false,
    int multiplierTenths = 10,
  }) {
    if (!force && !_challengeStorage.settingsLockEnabled) {
      action();
      return;
    }
    final waitSeconds =
        (_challengeStorage.waitSeconds * multiplierTenths + 9) ~/ 10;
    final wordCount = (50 * multiplierTenths) ~/ 10;
    showCupertinoModalPopup(
      context: context,
      builder: (_) => CupertinoActionSheet(
        title: const Text('Confirm Change'),
        message: const Text('Complete a challenge to change this setting.'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              RewardGate().showWait(
                context,
                action,
                () {},
                totalSeconds: waitSeconds,
              );
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(CupertinoIcons.clock_fill,
                    color: Color(0xFF0A84FF), size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Wait ${formatWaitLabel(waitSeconds)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              typeToUnlock(action, wordCount: wordCount);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(CupertinoIcons.pencil,
                    color: Color(0xFF0A84FF), size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Type $wordCount words',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDestructiveAction: true,
          child: const Text('Cancel'),
          onPressed: () => Navigator.pop(context),
        ),
      ),
    );
  }

  /// [apply] runs only when the change is in the *permissive* direction and the
  /// lock is on; [loosens] is decided by the caller, which is the only place
  /// that knows the old and new values together.
  Future<void> applyLoosening(
    Future<void> Function() apply, {
    required bool loosens,
  }) async {
    if (loosens) {
      confirmChange(() => apply());
    } else {
      await apply();
    }
  }

  void typeToUnlock(VoidCallback action, {int wordCount = 50}) {
    final ctrl = TextEditingController();
    final target = MessageVerification().generateMessageForWordCount(wordCount);

    showCupertinoDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setInner) {
          int typedWords = ctrl.text
              .trim()
              .split(RegExp(r'\s+'))
              .where((w) => w.isNotEmpty)
              .length;
          return CupertinoAlertDialog(
            title: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.pencil_outline, size: 18),
                SizedBox(width: 6),
                Flexible(child: Text('Type to Confirm')),
              ],
            ),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: SingleChildScrollView(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2C2C2E),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        target,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white60, height: 1.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                CupertinoTextField(
                  controller: ctrl,
                  maxLines: 5,
                  style: const TextStyle(color: Colors.white),
                  placeholder: 'Type exact message (no copy-paste)...',
                  inputFormatters: [NoPasteFormatter()],
                  contextMenuBuilder: (_, __) => const SizedBox.shrink(),
                  onChanged: (_) => setInner(() {}),
                ),
                const SizedBox(height: 6),
                Text(
                  '$typedWords / $wordCount words',
                  style: TextStyle(
                    color: typedWords >= wordCount
                        ? const Color(0xFF30D158)
                        : Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            actions: [
              CupertinoDialogAction(
                child: const Text('Cancel'),
                onPressed: () => Navigator.pop(ctx),
              ),
              CupertinoDialogAction(
                isDefaultAction: true,
                child: const Text('Verify'),
                onPressed: () {
                  if (MessageVerification()
                      .verifyMessageForWordCount(ctrl.text, wordCount)) {
                    Navigator.pop(ctx);
                    action();
                  } else {
                    showCupertinoDialog(
                      context: ctx,
                      builder: (_) => CupertinoAlertDialog(
                        title: const Text('Mismatch'),
                        content: const Text(
                            'Text must match exactly (case-sensitive).'),
                        actions: [
                          CupertinoDialogAction(
                            child: const Text('OK'),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// `90` -> `1m 30s` for the challenge's wait button.
///
/// Local to this file rather than `utils/formatting.dart` on purpose: the
/// challenge is the one place the exact seconds matter, and it is the only
/// caller that wants them spelled out beside the word "Wait".
String formatWaitLabel(int totalSeconds) {
  if (totalSeconds < 60) return '${totalSeconds}s';
  final m = totalSeconds ~/ 60;
  final s = totalSeconds % 60;
  return s == 0 ? '${m}m' : '${m}m ${s}s';
}
