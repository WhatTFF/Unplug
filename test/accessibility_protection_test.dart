import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unplug/screens/accessibility_protection_screen.dart';
import 'package:unplug/screens/accessibility_unlock_screen.dart';
import 'package:unplug/services/message_verification.dart';
import 'package:unplug/services/settings_gate.dart';
import 'package:unplug/services/storage_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService().init();
  });

  group('accessibility protection storage', () {
    test('defaults: off, 1.5x, 45s wait, 75 words', () {
      final s = StorageService();
      expect(s.accessibilityGuardEnabled, isFalse);
      expect(s.accessibilityLockdownEnabled, isFalse);
      expect(s.accessibilityGuardMultiplierTenths, 15);
      expect(s.accessibilityGuardMultiplier, 1.5);
      expect(s.accessibilityGuardWaitSeconds, 45);
      expect(s.accessibilityGuardWordCount, 75);
    });

    test('all four multipliers scale wait and words exactly', () async {
      final s = StorageService();
      await s.saveWaitSeconds(30);
      expect(StorageService.accessibilityGuardMultiplierOptions,
          [15, 20, 30, 50]);
      for (final entry in {
        15: [45, 75],
        20: [60, 100],
        30: [90, 150],
        50: [150, 250],
      }.entries) {
        await s.saveAccessibilityGuardMultiplierTenths(entry.key);
        expect(s.accessibilityGuardWaitSeconds, entry.value[0]);
        expect(s.accessibilityGuardWordCount, entry.value[1]);
      }
    });

    test('wait scaling rounds up, never shortens the base wait', () async {
      final s = StorageService();
      await s.saveWaitSeconds(239);
      await s.saveAccessibilityGuardMultiplierTenths(15);
      // 239 * 1.5 = 358.5 -> 359s
      expect(s.accessibilityGuardWaitSeconds, 359);
    });

    test('invalid stored multiplier falls back to default', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('accessibility_guard_multiplier', 999);
      expect(StorageService().accessibilityGuardMultiplierTenths, 15);
    });

    test('guard can be turned off normally', () async {
      final s = StorageService();
      await s.setAccessibilityGuardEnabled(true);
      expect(s.accessibilityGuardEnabled, isTrue);
      await s.setAccessibilityGuardEnabled(false);
      expect(s.accessibilityGuardEnabled, isFalse);
    });

    test('lockdown implies guard and cannot be undone', () async {
      final s = StorageService();
      await s.setAccessibilityLockdownEnabled(true);
      expect(s.accessibilityLockdownEnabled, isTrue);
      expect(s.accessibilityGuardEnabled, isTrue);

      await s.setAccessibilityLockdownEnabled(false);
      await s.setAccessibilityGuardEnabled(false);
      expect(s.accessibilityLockdownEnabled, isTrue);
      expect(s.accessibilityGuardEnabled, isTrue,
          reason: 'lockdown is a one-way door inside the app');
    });

    test('unlock pass is active for 3 minutes then expires', () async {
      final s = StorageService();
      expect(s.accessibilityUnlockActive, isFalse);
      await s.grantAccessibilityUnlockPass();
      expect(s.accessibilityUnlockActive, isTrue);
      final remaining = s.accessibilityUnlockUntilMs -
          DateTime.now().millisecondsSinceEpoch;
      expect(remaining, greaterThan(170000));
      expect(remaining, lessThanOrEqualTo(180000));
      await s.clearAccessibilityUnlockPass();
      expect(s.accessibilityUnlockActive, isFalse);
    });

    test('an expired stored pass is not active', () async {
      final past = DateTime.now().millisecondsSinceEpoch - 1000;
      SharedPreferences.setMockInitialValues({
        'accessibility_unlock_until': past,
      });
      await StorageService().init();
      expect(StorageService().accessibilityUnlockActive, isFalse);
    });
  });

  group('multiplier challenge messages', () {
    test('every target has the exact word count', () {
      final v = MessageVerification();
      const expected = {50: 50, 75: 75, 100: 100, 150: 150, 250: 250};
      expected.forEach((target, words) {
        final msg = v.generateMessageForWordCount(target);
        final count = msg.trim().split(RegExp(r'\s+')).length;
        expect(count, words, reason: '$target words');
      });
    });

    test('verification is exact and case-sensitive per target', () {
      final v = MessageVerification();
      for (final words in [75, 100, 150, 250]) {
        final msg = v.generateMessageForWordCount(words);
        expect(v.verifyMessageForWordCount(msg, words), isTrue);
        expect(v.verifyMessageForWordCount(msg.toUpperCase(), words), isFalse);
        expect(v.verifyMessageForWordCount('$msg extra', words), isFalse);
      }
      expect(v.verifyMessage(v.generateMessage()), isTrue);
      expect(v.verifyMessage(v.generateMessageForWordCount(100)), isFalse);
    });
  });

  group('multiplier direction', () {
    test('lowering the multiplier loosens, raising tightens', () {
      expect(loosensCost(30, 15), isTrue);
      expect(loosensCost(50, 20), isTrue);
      expect(loosensCost(15, 30), isFalse);
      expect(loosensCost(30, 30), isFalse);
    });
  });

  Future<void> openProtection(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(
      home: AccessibilityProtectionScreen(),
    ));
    await tester.pumpAndSettle();
  }

  Finder switchFor(String title) => find.descendant(
        of: find.ancestor(
          of: find.text(title),
          matching: find.byType(CupertinoListTile),
        ),
        matching: find.byType(CupertinoSwitch),
      );

  testWidgets('turning the guard on is free, off asks a challenge',
      (tester) async {
    await openProtection(tester);
    await tester.tap(switchFor('Prevent Turning Off Accessibility'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Change'), findsNothing);
    expect(StorageService().accessibilityGuardEnabled, isTrue);

    await tester.tap(switchFor('Prevent Turning Off Accessibility'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Change'), findsOneWidget);
    expect(StorageService().accessibilityGuardEnabled, isTrue,
        reason: 'guard must stay on until the challenge is passed');

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(StorageService().accessibilityGuardEnabled, isTrue);
  });

  testWidgets('guard-off challenge is forced even when Settings Lock is off',
      (tester) async {
    await StorageService().setSettingsLockEnabled(false);
    await StorageService().setAccessibilityGuardEnabled(true);
    await openProtection(tester);

    await tester.tap(switchFor('Prevent Turning Off Accessibility'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Change'), findsOneWidget,
        reason: 'Accessibility Protection owns its own gate');
    expect(StorageService().accessibilityGuardEnabled, isTrue);
  });

  testWidgets('Complete Lockdown confirms, then nothing can turn it off',
      (tester) async {
    await openProtection(tester);
    await tester.tap(switchFor('Complete Lockdown'));
    await tester.pumpAndSettle();
    expect(find.text('Enable Complete Lockdown?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(StorageService().accessibilityLockdownEnabled, isFalse);

    await tester.tap(switchFor('Complete Lockdown'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lock Everything'));
    await tester.pumpAndSettle();
    expect(StorageService().accessibilityLockdownEnabled, isTrue);
    expect(StorageService().accessibilityGuardEnabled, isTrue);

    // Trying to switch either off shows only the permanent notice.
    await tester.tap(switchFor('Prevent Turning Off Accessibility'));
    await tester.pumpAndSettle();
    expect(find.text('Complete Lockdown is on'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(StorageService().accessibilityGuardEnabled, isTrue);

    await tester.tap(switchFor('Complete Lockdown'));
    await tester.pumpAndSettle();
    expect(find.text('Complete Lockdown is on'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(StorageService().accessibilityLockdownEnabled, isTrue);
  });

  testWidgets('raising multiplier is free, lowering asks while guard on',
      (tester) async {
    await StorageService().setAccessibilityGuardEnabled(true);
    await openProtection(tester);

    await tester.tap(find.text('Unlock Multiplier'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5x'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Change'), findsNothing);
    expect(StorageService().accessibilityGuardMultiplierTenths, 50);

    await tester.tap(find.text('Unlock Multiplier'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2x'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Change'), findsOneWidget);
    expect(StorageService().accessibilityGuardMultiplierTenths, 50,
        reason: 'lowering must wait for the current multiplied challenge');

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(StorageService().accessibilityGuardMultiplierTenths, 50);
  });

  testWidgets('unlock screen satisfied by typing grants the 3-minute pass',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(
      home: AccessibilityUnlockScreen(),
    ));
    await tester.pumpAndSettle();

    // The first challenge sheet opens automatically.
    expect(find.text('Confirm Change'), findsOneWidget);
    await tester.tap(find.text('Type 75 words'));
    await tester.pumpAndSettle();

    final msg = MessageVerification().generateMessageForWordCount(75);
    await tester.tap(find.byType(CupertinoTextField));
    await tester.pump();
    // NoPasteFormatter rejects a whole-string paste, so feed one character at
    // a time, as a real keyboard would.
    var typed = '';
    for (final ch in msg.split('')) {
      typed += ch;
      tester.testTextInput.updateEditingValue(TextEditingValue(
        text: typed,
        selection: TextSelection.collapsed(offset: typed.length),
      ));
    }
    await tester.pump();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(StorageService().accessibilityUnlockActive, isTrue);
    expect(find.text('Unlocked for 3 minutes'), findsOneWidget);
  });

  testWidgets('cancelling unlock challenge leaves pass inactive',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(
      home: AccessibilityUnlockScreen(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CupertinoActionSheetAction, 'Cancel'));
    await tester.pumpAndSettle();
    expect(StorageService().accessibilityUnlockActive, isFalse);
  });
}
