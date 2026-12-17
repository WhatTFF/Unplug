import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../home_screen.dart';
import '../settings_screen.dart';
import '../screens/statistics_screen.dart';
import '../widgets/floating_nav_bar.dart';

/// Hosts the three destinations the floating bar switches between.
///
/// Order on the bar is Statistics, Home, Settings, and Home is the initial
/// page — opening the app still lands on the dashboard. A `PageView` rather
/// than an `IndexedStack`: switching tabs slides the outgoing page off and the
/// incoming page in, in step with the floating bubble. Each page is wrapped in
/// a keep-alive so the dashboard's timer, update download and scroll position
/// (and the statistics/settings state) survive once built.
class RootScreen extends StatefulWidget {
  const RootScreen({Key? key}) : super(key: key);

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  static const int _statisticsTab = 0;
  static const int _homeTab = 1;
  static const int _settingsTab = 2;

  int _tab = _homeTab;
  late final PageController _pageController;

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

  /// Bumped when Settings asks to force the update banner for a reinstall.
  final ValueNotifier<int> _manualUpdateBanner = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _homeTab);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _homeRefresh.dispose();
    _statisticsRefresh.dispose();
    _manualUpdateBanner.dispose();
    super.dispose();
  }

  void _select(int tab) {
    if (tab == _tab) {
      // Re-tapping a tab is its manual refresh: the gear that used to open
      // settings is the tab itself now, and the dashboard still needs a way to
      // ask for a fresh usage reading without waiting for the minute timer.
      if (tab == _homeTab) _homeRefresh.value++;
      if (tab == _statisticsTab) _statisticsRefresh.value++;
      return;
    }
    setState(() {
      _tab = tab;
      if (tab == _statisticsTab) _statisticsVisited = true;
      if (tab == _settingsTab) _settingsVisited = true;
    });
    if (tab == _homeTab) _homeRefresh.value++;
    if (tab == _statisticsTab) _statisticsRefresh.value++;
    _pageController.animateToPage(
      tab,
      duration: FloatingNavBar.slideDuration,
      curve: Curves.easeOutCubic,
    );
  }

  /// Moves the PageView with the finger while the floating bubble is dragged.
  void _onDragProgress(double page) {
    if (page.isNaN || page.isInfinite) return;
    final nearest =
        page.round().clamp(_statisticsTab, _settingsTab).toInt();
    if ((nearest == _statisticsTab && !_statisticsVisited) ||
        (nearest == _settingsTab && !_settingsVisited)) {
      setState(() {
        if (nearest == _statisticsTab) _statisticsVisited = true;
        if (nearest == _settingsTab) _settingsVisited = true;
      });
    }
    if (!_pageController.hasClients) return;
    final position = _pageController.position;
    if (!position.hasViewportDimension) return;
    _pageController.jumpTo(page * position.viewportDimension);
  }

  /// Snaps the partially dragged page back when the bubble returns to the
  /// tab it started on.
  void _snapPageBack() {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      _tab,
      duration: FloatingNavBar.slideDuration,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _KeepAlivePage(
                  child: _statisticsVisited
                      ? StatisticsScreen(refresh: _statisticsRefresh)
                      : const SizedBox.shrink(),
                ),
                _KeepAlivePage(
                  child: HomeScreen(
                    refresh: _homeRefresh,
                    manualUpdateBanner: _manualUpdateBanner,
                  ),
                ),
                _KeepAlivePage(
                  child: _settingsVisited
                      ? SettingsScreen(
                          onOpenHome: () => _select(_homeTab),
                          onShowUpdateBanner: () {
                            _manualUpdateBanner.value++;
                            _select(_homeTab);
                          },
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingNavBar(
              index: _tab,
              onChanged: _select,
              onDragProgress: _onDragProgress,
              onDragSnapBack: _snapPageBack,
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps a page alive while the PageView slides it off-screen.
class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
