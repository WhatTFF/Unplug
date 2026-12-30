import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'onboarding_screen.dart';
import 'screens/accessibility_unlock_screen.dart';
import 'screens/root_screen.dart';
import 'services/active_user_tracker.dart';
import 'services/storage_service.dart';
import 'services/app_closure_handler.dart';
import 'utils/calm_scroll.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await StorageService().init();
  // Merge new blocker fields (e.g. requireSelectedTab) into any stored config
  // an older build saved, and persist back to SharedPreferences so the native
  // AccessibilityService — which reads SharedPreferences directly — picks them
  // up without the user having to open the settings screen.
  StorageService().loadGlobalTabBlockers();

  runApp(const UnplugApp());
}



class UnplugApp extends StatefulWidget {
  const UnplugApp({Key? key}) : super(key: key);

  @override
  State<UnplugApp> createState() => _UnplugAppState();
}

class _UnplugAppState extends State<UnplugApp> with WidgetsBindingObserver {
  static const MethodChannel _channel = MethodChannel('app_closure');
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Listen for native → Flutter lock screen requests
    // (fired by AccessibilityService when a blocked app is opened)
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'showLockScreen') {
        final args = call.arguments is Map ? call.arguments as Map : {};
        final appName = args['appName'] ?? 'App';
        final bannedFeature = args['bannedFeature'] as String?;
        final skipCountdown = args['skipCountdown'] == true;
        final context = navigatorKey.currentContext;
        if (context == null) return false;
        await AppClosureHandler().showLockScreen(
          context,
          appName as String,
          bannedFeature: (bannedFeature != null && bannedFeature.isNotEmpty) ? bannedFeature : null,
          skipCountdown: skipCountdown,
        );
        _channel.invokeMethod('lockScreenDismissed');
        return true;
      }
      if (call.method == 'showAccessibilityUnlock') {
        final nav = navigatorKey.currentState;
        if (nav == null) return false;
        nav.push(CupertinoPageRoute(
          builder: (_) => const AccessibilityUnlockScreen(),
          settings: const RouteSettings(name: 'accessibility_unlock'),
        ));
        return true;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ActiveUserTracker().recordActivity());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool skipOnboarding = StorageService().onboardingComplete;

    return CupertinoApp(
      navigatorKey: navigatorKey,
      title: 'Unplug',
      scrollBehavior: const CalmScrollBehavior(),
      theme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: CupertinoColors.activeBlue,
        scaffoldBackgroundColor: CupertinoColors.black,
        barBackgroundColor: Color(0xFF121212),
        textTheme: CupertinoTextThemeData(
          primaryColor: CupertinoColors.white,
        ),
      ),
      home: skipOnboarding ? const RootScreen() : const OnboardingScreen(),
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultCupertinoLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
    );
  }
}
