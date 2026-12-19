import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unplug/donate_screen.dart';
import 'package:unplug/models/app_group.dart';
import 'package:unplug/screens/about_screen.dart';
import 'package:unplug/screens/group_settings_screen.dart';
import 'package:unplug/screens/rewards_screen.dart';
import 'package:unplug/screens/tab_blockers_screen.dart';
import 'package:unplug/services/storage_service.dart';
import 'package:unplug/settings_screen.dart';
import 'package:unplug/widgets/floating_nav_bar.dart';

/// The settings index is a directory now, not the whole of settings. These
/// tests pin the shape of that directory: a group opens its own page, the three
/// remaining areas open theirs, and nothing asks to be saved.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService().init();
  });

  /// A tall surface so every row on the index is genuinely laid out and
  /// hit-testable, rather than scrolling a lazily-built list into range.
  Future<void> openSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(home: SettingsScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> seedGroup() async {
    await StorageService().saveGroups([
      AppGroup(
        name: 'Social Media',
        packageNames: const ['com.instagram.android'],
        timeLimitMinutes: 30,
      ),
    ]);
  }

  testWidgets("a group row opens that group's own page", (tester) async {
    await seedGroup();
    await openSettings(tester);

    await tester.tap(find.text('Social Media'));
    await tester.pumpAndSettle();

    expect(find.byType(GroupSettingsScreen), findsOneWidget);
    // Every setting that used to be a row in an action sheet is a row here.
    expect(find.text('Daily Time Limit'), findsOneWidget);
    expect(find.text('Apps in Group'), findsOneWidget);
    expect(find.text('Open Gate'), findsOneWidget);
    expect(find.text('Break Reminder'), findsOneWidget);
    expect(find.text('Time Alerts'), findsOneWidget);
    expect(find.text('Delete Group'), findsOneWidget);

    // The index is behind the route, not inside it.
    expect(find.text('Add Group'), findsNothing);
  });

  // The index must not be the place a group's number is edited any more: that
  // was the whole point of giving the group a page.
  testWidgets('the group page edits the group it was opened for',
      (tester) async {
    await seedGroup();
    await openSettings(tester);
    await tester.tap(find.text('Social Media'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Gate'));
    await tester.pumpAndSettle();

    // Tapping the row does nothing — the switch is the control. Turning the
    // switch on is the free direction, so no challenge appears.
    expect(find.text('Confirm Change'), findsNothing);
    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();
    expect(StorageService().loadGroups().first.openGateEnabled, isTrue);
  });

  testWidgets('the rewards row opens the reward economy', (tester) async {
    await openSettings(tester);
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();

    expect(find.byType(RewardsScreen), findsOneWidget);
    expect(find.text('Reward per Wait'), findsOneWidget);
    expect(find.text('Wait Duration'), findsOneWidget);
  });

  testWidgets('the blockers row opens the tab blocker list', (tester) async {
    await openSettings(tester);
    await tester.tap(find.text('In-App Tab Blockers'));
    await tester.pumpAndSettle();

    expect(find.byType(TabBlockersScreen), findsOneWidget);
    expect(find.text('YouTube Shorts'), findsOneWidget);
    expect(find.text('Snapchat Spotlight'), findsOneWidget);
  });

  testWidgets('General has a Check for Updates row', (tester) async {
    await openSettings(tester);

    expect(find.text('Check for Updates'), findsOneWidget);
    expect(find.text('Look for a newer release of Unplug'), findsOneWidget);
  });

  testWidgets('About & Support holds separate Donate and About rows',
      (tester) async {
    await openSettings(tester);

    expect(find.text('ABOUT & SUPPORT'), findsOneWidget);
    expect(find.text('Donate'), findsOneWidget);
    expect(find.text('Contribute'), findsOneWidget);
    expect(find.text('or ⭐ Unplug on GitHub 🙏'), findsOneWidget);
    expect(find.text('About'), findsOneWidget);
  });

  testWidgets('the Donate row opens the support page', (tester) async {
    await openSettings(tester);
    await tester.tap(find.text('Donate'));
    await tester.pumpAndSettle();

    expect(find.byType(DonateScreen), findsOneWidget);
    expect(find.text('Support Unplug'), findsOneWidget);
    expect(find.textContaining('lone developer'), findsOneWidget);
    expect(find.textContaining('18-year-old'), findsOneWidget);
  });

  testWidgets('the About row opens about and support', (tester) async {
    await openSettings(tester);
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('Website'), findsOneWidget);
    expect(find.text('Open Source'), findsOneWidget);
    expect(find.text('Contact & Feedback'), findsOneWidget);
    expect(find.text('Orion Store'), findsOneWidget);
    expect(find.text('About me'), findsOneWidget);
    expect(find.text('or ⭐ Unplug on GitHub 🙏'), findsOneWidget);
    expect(find.text('Version'), findsOneWidget);
  });

  // A Save button that only re-saved and popped was a step that could disagree
  // with storage. The index saves as it goes; there is no button left to press.
  testWidgets('a new group is saved without a Save button', (tester) async {
    await openSettings(tester);
    expect(find.text('Save'), findsNothing);

    await tester.tap(find.text('Add Group'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField), 'Reading');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(
      StorageService().loadGroups().any((g) => g.name == 'Reading'),
      isTrue,
      reason: 'the group has to be on disk before the screen can be swiped '
          'away, which is what the old Save button was standing in for',
    );
  });

  testWidgets('the floating bar reports the tab that was picked',
      (tester) async {
    final picks = <int>[];
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FloatingNavBar(index: 0, onChanged: picks.add),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statistics'));
    await tester.pumpAndSettle();

    expect(picks, [1, 2, 0]);
  });

  testWidgets('dragging the bubble selects the tab it is dropped on',
      (tester) async {
    final picks = <int>[];
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FloatingNavBar(index: 0, onChanged: picks.add),
          ),
        ),
      ),
    );

    // The bar runs Statistics (0), Home (1), Settings (2). One slot to the
    // right from Statistics lands on Home.
    await tester.drag(find.byType(FloatingNavBar), const Offset(96, 0));
    await tester.pumpAndSettle();
    expect(picks, [1]);

    // Two slots from the same resting position: Statistics -> Settings.
    await tester.drag(find.byType(FloatingNavBar), const Offset(192, 0));
    await tester.pumpAndSettle();
    expect(picks, [1, 2]);
  });

  testWidgets('dragging the bubble reports continuous page progress',
      (tester) async {
    final picks = <int>[];
    final progress = <double>[];
    var snappedBack = 0;
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FloatingNavBar(
              index: 0,
              onChanged: picks.add,
              onDragProgress: progress.add,
              onDragSnapBack: () => snappedBack++,
            ),
          ),
        ),
      ),
    );

    // Drag a full slot to the right from Statistics: the bubble reports a
    // fractional page position on the way to Home.
    await tester.drag(find.byType(FloatingNavBar), const Offset(96, 0));
    await tester.pumpAndSettle();
    expect(picks, [1]);
    expect(progress, isNotEmpty);
    expect(progress.any((value) => value > 0.5), isTrue);
    expect(progress.every((value) => value >= 0 && value <= 1), isTrue);

    // Dragging left from the first slot cannot change tabs and asks the page
    // to snap back instead.
    await tester.drag(find.byType(FloatingNavBar), const Offset(-48, 0));
    await tester.pumpAndSettle();
    expect(picks, [1]);
    expect(snappedBack, 1);
  });

  testWidgets('the bubble follows the shell page progress during swipes',
      (tester) async {
    final progress = ValueNotifier<double>(0);
    addTearDown(progress.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FloatingNavBar(
              index: 0,
              onChanged: (_) {},
              pageProgress: progress,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    double bubbleLeft() {
      final positioned =
          tester.widget<AnimatedPositioned>(find.byType(AnimatedPositioned));
      return positioned.left!;
    }

    expect(bubbleLeft(), 0);
    // Halfway through a swipe from Statistics to Home: the bubble sits at
    // 0.5 of a slot, matching the page.
    progress.value = 0.5;
    await tester.pumpAndSettle();
    expect(bubbleLeft(), closeTo(48, 0.01));
    progress.value = 2;
    await tester.pumpAndSettle();
    expect(bubbleLeft(), closeTo(192, 0.01));
  });
}
