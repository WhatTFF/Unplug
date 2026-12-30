import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../home_screen.dart';
import '../settings_screen.dart';
import '../screens/statistics_screen.dart';
import '../services/active_user_tracker.dart';
import '../services/storage_service.dart';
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

  /// True while the floating bubble is driving the PageView with jumpTo, so
  /// the PageView's own onPageChanged does not fight the bar drag.
  bool _barDrivingPage = false;

  /// True while a tab tap/bar release is animating the PageView, so passing
  /// over an intermediate page does not count as a swipe.
  bool _programmaticScroll = false;
  int _pageAnimToken = 0;

  /// Continuous page position (0 = Statistics, 1 = Home, 2 = Settings),
  /// handed to the floating bar so its bubble follows taps, swipes and the
  /// bar drag itself.
  final ValueNotifier<double> _pageProgress = ValueNotifier<double>(_homeTab.toDouble());

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _homeTab);
    _pageController.addListener(_onPageScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _trackActivity());
  }

  /// Shows the one-time active-user notice, then records the first ping if
  /// the user left tracking on. The ping itself is fire-and-forget and never
  /// blocks the first frame or navigation.
  Future<void> _trackActivity() async {
    final storage = StorageService();
    if (!storage.activeTrackerNoticeShown && mounted) {
      await _showTrackerNotice();
    }
    if (!mounted) return;
    unawaited(ActiveUserTracker().recordActivity());
  }

  Future<void> _showTrackerNotice() async {
    final storage = StorageService();
    final turnOff = await showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Active user count'),
        content: const Text(
          'Unplug now counts active devices so it can see how many people '
          'still use each version.\n\n'
          'At most once a day, plus once after an app update, it sends one '
          'anonymous ping: a scrambled Android device ID and the app '
          'version. No app usage, blocked apps or personal data is sent.\n\n'
          'You can turn this off any time in Settings → Active User Tracking.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Turn off'),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('OK'),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ],
      ),
    );
    await storage.setActiveTrackerNoticeShown();
    if (turnOff == true) {
      await storage.setActiveTrackerEnabled(false);
    }
  }

  @override
  void dispose() {
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    _homeRefresh.dispose();
    _statisticsRefresh.dispose();
    _manualUpdateBanner.dispose();
    _pageProgress.dispose();
    super.dispose();
  }

  void _refreshTab(int tab) {
    if (tab == _homeTab) _homeRefresh.value++;
    if (tab == _statisticsTab) _statisticsRefresh.value++;
  }

  void _switchTo(int tab) {
    setState(() {
      _tab = tab;
      if (tab == _statisticsTab) _statisticsVisited = true;
      if (tab == _settingsTab) _settingsVisited = true;
    });
    _refreshTab(tab);
  }

  Future<void> _animatePageTo(int tab) async {
    if (!_pageController.hasClients) return;
    final token = ++_pageAnimToken;
    _programmaticScroll = true;
    try {
      await _pageController.animateToPage(
        tab,
        duration: FloatingNavBar.slideDuration,
        curve: Curves.easeOutCubic,
      );
    } finally {
      if (token == _pageAnimToken) _programmaticScroll = false;
    }
  }

  void _select(int tab) {
    _barDrivingPage = false;
    if (tab == _tab) {
      // Re-tapping a tab is its manual refresh: the gear that used to open
      // settings is the tab itself now, and the dashboard still needs a way to
      // ask for a fresh usage reading without waiting for the minute timer.
      _refreshTab(tab);
      return;
    }
    _switchTo(tab);
    _animatePageTo(tab);
  }

  /// Marks a lazily built neighbour as visited as soon as a swipe or bar drag
  /// starts revealing it, so the incoming page is not a blank placeholder.
  void _onPageScroll() {
    if (!_pageController.hasClients) return;
    final double? page = _pageController.page;
    if (page == null || page.isNaN || page.isInfinite) return;
    _pageProgress.value = page.clamp(_statisticsTab, _settingsTab).toDouble();
    final lower = page.floor().clamp(_statisticsTab, _settingsTab).toInt();
    final upper = page.ceil().clamp(_statisticsTab, _settingsTab).toInt();
    var changed = false;
    for (final index in {lower, upper}) {
      if (index == _statisticsTab && !_statisticsVisited) {
        _statisticsVisited = true;
        changed = true;
      }
      if (index == _settingsTab && !_settingsVisited) {
        _settingsVisited = true;
        changed = true;
      }
    }
    if (changed) setState(() {});
  }

  /// A direct swipe on the page content settles on a new tab.
  void _onPageChanged(int tab) {
    if (_barDrivingPage || _programmaticScroll) return;
    if (tab != _tab) _switchTo(tab);
  }

  /// Moves the PageView with the finger while the floating bubble is dragged.
  void _onDragProgress(double page) {
    if (page.isNaN || page.isInfinite) return;
    _barDrivingPage = true;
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
    _barDrivingPage = false;
    _animatePageTo(_tab);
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
              physics: const PageScrollPhysics(),
              onPageChanged: _onPageChanged,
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
              pageProgress: _pageProgress,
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
