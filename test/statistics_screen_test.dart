import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unplug/donate_screen.dart';
import 'package:unplug/models/app_group.dart';
import 'package:unplug/screens/statistics_screen.dart';
import 'package:unplug/services/storage_service.dart';

/// The page has two states and they must never be confused: a real history,
/// and "no data yet" instead of a chart of zeros. It also has to keep working
/// when the usage query is unavailable, which is the state every widget test
/// runs in because the platform channel is not there.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The usage_stats plugin talks to a platform channel that does not exist in
  // a widget test. Without a handler the invoke future never completes and the
  // page sits on its spinner forever.
  const MethodChannel channel = MethodChannel('usage_stats');
  final storage = StorageService();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await storage.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'queryAndAggregateUsageStats') {
        return <String, dynamic>{};
      }
      if (call.method == 'queryEvents') return <dynamic>[];
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> open(WidgetTester tester) async {
    // Phone width, tall enough to lay out every card without scrolling.
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(home: StatisticsScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('an empty history shows "No data yet", not an empty graph',
      (tester) async {
    await open(tester);

    expect(find.text('No data yet'), findsOneWidget);
    expect(find.textContaining('stored locally'), findsOneWidget);
    expect(find.text('Daily screen time'), findsNothing);
    expect(find.text('Weekly average'), findsNothing);
  });

  testWidgets('the donate card sits at the bottom of the page', (tester) async {
    await open(tester);

    expect(find.text('Support Unplug'), findsOneWidget);
    expect(find.text('Donate'), findsOneWidget);
    expect(find.text('or ⭐ Unplug on GitHub 🙏'), findsOneWidget);
    expect(find.textContaining('18-year-old'), findsOneWidget);

    await tester.tap(find.text('Donate'));
    await tester.pumpAndSettle();
    expect(find.byType(DonateScreen), findsOneWidget);
  });

  testWidgets('a recorded history renders the overview and the charts',
      (tester) async {
    await storage.saveGroups([
      AppGroup(
        name: 'Social Media',
        packageNames: const ['com.instagram.android'],
        timeLimitMinutes: 30,
      ),
    ]);
    final today = storage.dayKey(DateTime.now());
    await storage.saveGroupDailyEntry(today, {'Social Media': 42});
    await storage.saveDailyEntry(today, 42);
    final hourly = List<int>.filled(24, 0);
    hourly[14] = 10 * 60;
    hourly[15] = 30 * 60;
    await storage.saveHourlyEntry(today, hourly);

    await open(tester);

    expect(find.text('No data yet'), findsNothing);
    expect(find.textContaining('stored locally'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Daily screen time'), findsOneWidget);
    expect(find.text('Weekly average'), findsOneWidget);
    expect(find.text('By group'), findsOneWidget);
    expect(find.text('Day by day'), findsOneWidget);
    expect(find.text('Social Media'), findsWidgets);
    expect(find.text('Worst day'), findsWidgets);
    expect(find.text('Best day'), findsNothing);
    expect(find.text('Streak'), findsNothing);
    expect(find.text('Peak time'), findsOneWidget);
    expect(find.text('14:00–16:00'), findsOneWidget);
    // Today's total appears in the overview tile and in the day-by-day row.
    expect(find.text('42m'), findsWidgets);
  });

  testWidgets('tapping a day bar pops up that day\'s details', (tester) async {
    await storage.saveGroups([
      AppGroup(
        name: 'Social Media',
        packageNames: const ['com.instagram.android'],
        timeLimitMinutes: 30,
      ),
    ]);
    final today = storage.dayKey(DateTime.now());
    await storage.saveGroupDailyEntry(today, {'Social Media': 42});
    await storage.saveDailyEntry(today, 42);

    await open(tester);
    expect(find.byIcon(CupertinoIcons.xmark), findsNothing);

    // Last bar in the default seven-day view is today.
    await tester.tap(find.byKey(const ValueKey('daily-bar-6')));
    await tester.pumpAndSettle();

    expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);
    expect(find.text('Social Media 42m'), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();
    expect(find.byIcon(CupertinoIcons.xmark), findsNothing);
  });

  testWidgets('the 30-day view is reachable without a rebuild error',
      (tester) async {
    await storage.saveGroups([
      AppGroup(
        name: 'Games',
        packageNames: const ['com.example.game'],
        timeLimitMinutes: 60,
      ),
    ]);
    final today = storage.dayKey(DateTime.now());
    await storage.saveGroupDailyEntry(today, {'Games': 25});
    await storage.saveDailyEntry(today, 25);

    await open(tester);
    await tester.tap(find.text('30 days'));
    await tester.pumpAndSettle();

    expect(find.text('Daily screen time'), findsOneWidget);
    // The 30-day axis prints real dates ("16 Dec"), not clipped day numbers.
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final month = months[DateTime.now().month - 1];
    expect(find.textContaining(month), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed usage query still shows the history on disk',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'denied'),
    );

    await storage.saveGroups([
      AppGroup(
        name: 'Games',
        packageNames: const ['com.example.game'],
        timeLimitMinutes: 60,
      ),
    ]);
    final today = storage.dayKey(DateTime.now());
    await storage.saveGroupDailyEntry(today, {'Games': 25});

    await open(tester);

    expect(find.text('No data yet'), findsNothing);
    expect(find.textContaining('Usage access is off'), findsOneWidget);
    expect(find.text('By group'), findsOneWidget);
    expect(find.text('25m'), findsWidgets);
  });
}
