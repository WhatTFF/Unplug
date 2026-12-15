import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../home_screen.dart';
import '../settings_screen.dart';
import '../widgets/floating_nav_bar.dart';

/// Hosts the two destinations the floating bar switches between.
///
/// An `IndexedStack` rather than two pushed routes: the dashboard owns a timer,
/// an update download and a scroll position, and rebuilding it every time the
/// user checks a setting would throw all three away. Both tabs stay alive, so
/// switching costs nothing.
class RootScreen extends StatefulWidget {
  const RootScreen({Key? key}) : super(key: key);

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _tab = 0;

  /// Settings is built on first visit, not at launch. Its state is loaded from
  /// `SharedPreferences` on `initState`, and doing that for a tab the user may
  /// never open is work for nothing — the group list is the only thing it
  /// reads, and the dashboard has already loaded it.
  bool _settingsVisited = false;

  /// The dashboard reloads groups and usage whenever it becomes visible again.
  /// Settings saves every change immediately and does not know the dashboard
  /// exists, so this is the one signal that crosses between the tabs.
  final ValueNotifier<int> _homeRefresh = ValueNotifier<int>(0);

  @override
  void dispose() {
    _homeRefresh.dispose();
    super.dispose();
  }

  void _select(int tab) {
    if (tab == _tab) {
      // Re-tapping Home is the manual refresh: the gear that used to open
      // settings is now the tab itself, and the dashboard still needs a way to
      // ask for a fresh usage reading without waiting for the minute timer.
      if (tab == 0) _homeRefresh.value++;
      return;
    }
    setState(() {
      _tab = tab;
      if (tab == 1) _settingsVisited = true;
    });
    if (tab == 0) _homeRefresh.value++;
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
