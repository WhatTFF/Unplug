import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unplug/donate_screen.dart';
import 'package:unplug/services/donation_links.dart';
import 'package:unplug/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('donation options', () {
    test('nothing configured means nothing is offered anywhere', () {
      expect(buildDonationOptions(), isEmpty);
    });

    test('only configured services appear, in display order', () {
      final options = buildDonationOptions(
        kofi: 'https://ko-fi.com/someone',
        paypal: 'https://paypal.me/someone',
      );
      expect(options.map((o) => o.id).toList(), ['kofi', 'paypal']);
      expect(options.first.label, 'Ko-fi');
    });

    // A row that opens nothing is worse than no row: it looks like the app is
    // broken. Anything that is not a usable web link is dropped.
    test('blank, malformed and non-web urls are dropped', () {
      expect(buildDonationOptions(kofi: '   '), isEmpty);
      expect(buildDonationOptions(kofi: 'not a url'), isEmpty);
      expect(buildDonationOptions(kofi: 'mailto:someone@example.com'), isEmpty);
      expect(buildDonationOptions(kofi: 'https://'), isEmpty);
    });

    test('a valid url is passed through unchanged', () {
      final options =
          buildDonationOptions(kofi: ' https://ko-fi.com/someone ');
      expect(options.single.url, 'https://ko-fi.com/someone');
    });
  });

  group('one-week prompt', () {
    final install = DateTime(2026, 1, 1, 9);

    bool due({
      DateTime? firstRunAt,
      bool shown = false,
      DateTime? now,
      bool configured = true,
    }) =>
        DonationLinks.promptIsDue(
          firstRunAt: firstRunAt ?? install,
          alreadyShown: shown,
          now: now ?? install.add(const Duration(days: 7)),
          configured: configured,
        );

    test('not due before the week is up', () {
      expect(due(now: install.add(const Duration(days: 6, hours: 23))), isFalse);
    });

    test('due at exactly one week', () {
      expect(due(), isTrue);
    });

    test('never due twice', () {
      expect(due(shown: true, now: install.add(const Duration(days: 30))),
          isFalse);
    });

    // Without a configured link the dialog has no destination, which makes it
    // a nag rather than a request.
    test('never due when no donation link exists', () {
      expect(due(configured: false), isFalse);
    });

    test('never due without a first-run stamp', () {
      expect(
        DonationLinks.promptIsDue(
          firstRunAt: null,
          alreadyShown: false,
          now: install,
          configured: true,
        ),
        isFalse,
      );
    });
  });

  group('first-run stamp', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService().init();
    });

    test('init stamps the first run and re-init does not move it', () async {
      final first = StorageService().firstRunAt;
      expect(first, isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await StorageService().init();
      expect(StorageService().firstRunAt, first);
    });

    test('the prompt flag starts unset and stays set across init', () async {
      expect(StorageService().donationPromptShown, isFalse);
      await StorageService().setDonationPromptShown();
      expect(StorageService().donationPromptShown, isTrue);
      await StorageService().init();
      expect(StorageService().donationPromptShown, isTrue);
    });
  });

  group('donate screen', () {
    Widget wrap(Widget child) => CupertinoApp(home: child);

    testWidgets('renders one row per configured service', (tester) async {
      await tester.pumpWidget(wrap(DonateScreen(
        options: buildDonationOptions(
          kofi: 'https://ko-fi.com/someone',
          githubSponsors: 'https://github.com/sponsors/someone',
        ),
      )));
      await tester.pumpAndSettle();

      expect(find.text('Support Unplug'), findsOneWidget);
      expect(find.text('Ko-fi'), findsOneWidget);
      expect(find.text('GitHub Sponsors'), findsOneWidget);
      expect(find.text('PayPal'), findsNothing);
      // Contributing moved out to About & Support in Settings.
      expect(find.text('Code and issues'), findsNothing);
      expect(find.text('CONTRIBUTE'), findsNothing);
      expect(find.text('or ⭐ Unplug on GitHub 🙏'), findsOneWidget);
    });

    // Shipped builds have no links until the accounts exist. That state has to
    // render as an explanation, not as an empty list or a crash.
    testWidgets('explains itself when nothing is configured', (tester) async {
      await tester.pumpWidget(wrap(const DonateScreen(options: [])));
      await tester.pumpAndSettle();

      expect(
        find.text('No donation links are configured in this build.'),
        findsOneWidget,
      );
    });
  });
}
