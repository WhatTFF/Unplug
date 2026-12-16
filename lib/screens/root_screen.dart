import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../home_screen.dart';
import '../settings_screen.dart';
import '../screens/statistics_screen.dart';
import '../widgets/floating_nav_bar.dart';

/// Hosts the three destinations the floating bar switches between.
///
/// An `IndexedStack` rather than pushed routes: the dashboard owns a timer, an
/// update download and a scroll position, and rebuilding it every time the
/// user checks a setting or a graph would throw all three away. Every tab stays
/// alive, so switching costs nothing.
///
/// Home is the first child and the initial index, so opening the app still
/// lands on the dashboard.
class RootScreen extends StatefulWidget {
  const RootScreen({Key? key}) : super(key: key);

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _tab = 0;

  /// Statistics and settings are built on first visit, not at launch. Both
  /// read `SharedPreferences` and the usage API in `initState`, and doing that
  /// for a tab the user may never open is work for nothing.
  bool _statisticsVisited = false;
  bool _settingsVisited = false;

  /// The dashboard reloads groups and usage whenever it becomes visible again.
  /// Settings saves every change immediately and does not know the dashboard
  /// exists, so this is the one signal that crosses between the tabs.
  final ValueNotifier<int> _homeRefresh = ValueNotifier<int>(0);

  /// Same signal for statistics: a limit or a group changed on the settings
  /// tab has to reach the per-group cards.
  final ValueNotifier<int> _statisticsRefresh = ValueNotifier<int>(0);

  @override
  void dispose() {
    _homeRefresh.dispose();
    _statisticsRefresh.dispose();
    super.dispose();
  }

  void _select(int tab) {
    if (tab == _tab) {
      // Re-tapping a tab is its manual refresh: the gear that used to open
      // settings is the tab itself now, and the dashboard still needs a way to
      // ask for a fresh usage reading without waiting for the minute timer.
      if (tab == 0) _homeRefresh.value++;
      if (tab == 1) _statisticsRefresh.value++;
      return;
    }
    setState(() {
      _tab = tab;
      if (tab == 1) _statisticsVisited = true;
      if (tab == 2) _settingsVisited = true;
    });
    if (tab == 0) _homeRefresh.value++;
    if (tab == 1) _statisticsRefresh.value++;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tab,
              children: [
                HomeScreen(refresh: _homeRefresh),
                _statisticsVisited
                    ? StatisticsScreen(refresh: _statisticsRefresh)
                    : const SizedBox.shrink(),
                _settingsVisited
                    ? const SettingsScreen()
                    : const SizedBox.shrink(),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingNavBar(index: _tab, onChanged: _select),
          ),
        ],
      ),
    );
  }
}
