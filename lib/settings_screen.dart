import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'donate_screen.dart';
import 'generated/app_version.dart';
import 'models/app_group.dart';
import 'screens/about_screen.dart';
import 'screens/accessibility_protection_screen.dart';
import 'screens/group_settings_screen.dart';
import 'screens/rewards_screen.dart';
import 'screens/tab_blockers_screen.dart';
import 'services/donation_links.dart';
import 'services/storage_service.dart';
import 'services/update_checker.dart';
import 'utils/formatting.dart';
import 'widgets/github_star_link.dart';
import 'widgets/settings_challenge.dart';
import 'widgets/settings_section.dart';

/// The settings index.
///
/// This screen used to be every setting at once: seven sections and about
/// twenty rows in one scroll, most of them added after the layout was chosen.
/// Now it answers three questions — which groups exist, where the blocking
/// lives, where the reward economy lives — and everything that needs a value or
/// a switch lives on its own page.
///
/// There is no Save button. Every change persists the moment it is made, which
/// is what the screen already did for all but two of its rows; a Save that only
/// re-saved and popped was a step that could disagree with storage.
class SettingsScreen extends StatefulWidget {
  /// Opens the Home tab after an available update is found here.
  final VoidCallback? onOpenHome;

  /// Forces the Home update banner open so the current release can be
  /// reinstalled even when no newer release exists.
  final VoidCallback? onShowUpdateBanner;

  const SettingsScreen({
    Key? key,
    this.onOpenHome,
    this.onShowUpdateBanner,
  }) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SettingsChallenge {
  final StorageService _storage = StorageService();

  late List<AppGroup> _groups;
  late List<BannedFeature> _blockers;
  late int _bonusRewardSeconds;
  late int _waitSeconds;
  late int _resetHour;
  late bool _settingsLock;
  late bool _activeTrackerEnabled;
  late bool _accessibilityGuard;
  late bool _accessibilityLockdown;
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _groups = _storage.loadGroups();
    _blockers = _storage.loadGlobalTabBlockers();
    _bonusRewardSeconds = _storage.bonusRewardSeconds;
    _waitSeconds = _storage.waitSeconds;
    _resetHour = _storage.resetHour;
    _settingsLock = _storage.settingsLockEnabled;
    _activeTrackerEnabled = _storage.activeTrackerEnabled;
    _accessibilityGuard = _storage.accessibilityGuardEnabled;
    _accessibilityLockdown = _storage.accessibilityLockdownEnabled;
  }

  /// Opens a sub-page and re-reads everything on the way back.
  ///
  /// Sub-pages save immediately, so returning is the one moment this index can
  /// learn what they changed. Re-reading is also cheaper to reason about than
  /// threading results back through the route.
  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => screen),
    );
    if (!mounted) return;
    setState(_load);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  int get _activeBlockerCount =>
      _blockers.where((feature) => feature.isEnabled).length;

  // ─── Settings Lock ────────────────────────────────────────────────────────

  Future<void> _toggleLock(bool value) async {
    // Turning the lock ON is always free — locking yourself in is not a way
    // around it. Turning it OFF removes the challenge from every other
    // setting, so it costs the same as any of them.
    if (value) {
      setState(() => _settingsLock = true);
      await _storage.setSettingsLockEnabled(true);
    } else {
      confirmChange(() {
        setState(() => _settingsLock = false);
        _storage.setSettingsLockEnabled(false);
      });
    }
  }

  Future<void> _toggleActiveTracker(bool value) async {
    // Opting out is always free: it weakens tracking, not the blocker.
    setState(() => _activeTrackerEnabled = value);
    await _storage.setActiveTrackerEnabled(value);
  }

  // ─── New Group ────────────────────────────────────────────────────────────

  void _addGroup() {
    final controller = TextEditingController();
    showCupertinoDialog(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: const Text('New Group'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            placeholder: 'Group name',
            autofocus: true,
            style: const TextStyle(color: CupertinoColors.white),
            placeholderStyle: const TextStyle(color: CupertinoColors.systemGrey),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
            child: const Text('Create'),
            onPressed: () {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              // Prevent duplicate names
              if (_groups.any(
                  (g) => g.name.toLowerCase() == name.toLowerCase())) {
                return;
              }
              setState(() {
                _groups.add(AppGroup(
                  name: name,
                  packageNames: [],
                  timeLimitMinutes: 30,
                ));
              });
              // Saved here rather than on a Save button: a group that exists
              // only until the screen closes is a group the user can lose by
              // swiping back.
              _storage.saveGroups(_groups);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  // ─── Update check ──────────────────────────────────────────────────────────

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    final result = await UpdateChecker.checkWithStatus(force: true);
    if (!mounted) return;
    setState(() => _checkingUpdate = false);

    if (!result.reached) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text("Couldn't check for updates"),
          content: const Text(
              'Connect to the internet and try again in a moment.'),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              child: const Text('OK'),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      );
      return;
    }

    if (result.info.isAvailable) {
      final openHome = await showCupertinoDialog<bool>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Update available'),
          content: Text(
            'Unplug v${result.info.latestVersion} is ready. '
            'Open Home to install it in the app, or use Orion Store or web download.',
          ),
          actions: [
            CupertinoDialogAction(
              child: const Text('Later'),
              onPressed: () => Navigator.pop(ctx, false),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              child: const Text('Open Home'),
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
      if (openHome == true && mounted) widget.onOpenHome?.call();
      return;
    }

    final showBanner = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Up to date'),
        content: const Text('Unplug ${AppVersion.name} is the latest version.'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Close'),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('Show update banner and reinstall update'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (showBanner == true && mounted) {
      if (widget.onShowUpdateBanner != null) {
        widget.onShowUpdateBanner!.call();
      } else {
        widget.onOpenHome?.call();
      }
    }
  }

  // ─── Daily Reset ──────────────────────────────────────────────────────────

  void _editResetHour() {
    int tempHour = _resetHour;
    showCupertinoModalPopup(
      context: context,
      builder: (_) => Container(
        height: 300,
        decoration: const BoxDecoration(
          color: Color(0xFF1C1C1E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const Text('Cancel',
                        style: TextStyle(color: Colors.white54)),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text('Daily Reset Hour',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const Text('Save',
                        style: TextStyle(
                            color: Color(0xFF0A84FF),
                            fontWeight: FontWeight.bold)),
                    onPressed: () async {
                      setState(() => _resetHour = tempHour);
                      await _storage.saveResetHour(tempHour);
                      if (mounted) Navigator.pop(context);
                    },
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            const SizedBox(height: 4),
            const Text('Hour (0, 2, 4... 22)',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            Expanded(
              child: CupertinoPicker(
                itemExtent: 40,
                onSelectedItemChanged: (i) => tempHour = i * 2,
                scrollController:
                    FixedExtentScrollController(initialItem: tempHour ~/ 2),
                children: List.generate(
                  12,
                  (i) => Center(
                    child: Text(
                      '${(i * 2).toString().padLeft(2, '0')}:00',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle:
                const Text('Settings', style: TextStyle(color: Colors.white)),
            backgroundColor: const Color(0xFF0F0F0F).withOpacity(0.9),
            border: null,
          ),
          SliverSafeArea(
            top: false,
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                SettingsSection(
                  header: 'APP GROUPS',
                  footer: 'Each group has its own daily limit, guards and '
                      'alerts, set on its own page.',
                  children: [
                    ..._groups.map(
                      (group) => SettingsTile(
                        icon: CupertinoIcons.collections,
                        title: group.name,
                        subtitle: '${group.packageNames.length} apps',
                        value: formatMinutes(group.timeLimitMinutes),
                        onTap: () => _open(
                          GroupSettingsScreen(groupName: group.name),
                        ),
                      ),
                    ),
                    SettingsTile(
                      icon: CupertinoIcons.add_circled,
                      title: 'Add Group',
                      subtitle: 'A new group only arms a limit, so it needs '
                          'no challenge',
                      onTap: _addGroup,
                    ),
                  ],
                ),
                SettingsSection(
                  header: 'BLOCKING',
                  children: [
                    SettingsTile(
                      icon: CupertinoIcons.hand_raised_fill,
                      iconColor: const Color(0xFFFF3B30),
                      title: 'In-App Tab Blockers',
                      subtitle: 'Short-form tabs inside apps you keep using',
                      value: '$_activeBlockerCount on',
                      onTap: () => _open(const TabBlockersScreen()),
                    ),
                    SettingsTile(
                      icon: CupertinoIcons.lock_fill,
                      iconColor: _accessibilityGuard
                          ? const Color(0xFF30D158)
                          : const Color(0xFFFF3B30),
                      title: 'Accessibility Protection',
                      subtitle: _accessibilityLockdown
                          ? 'Complete Lockdown is on'
                          : 'Challenge before Accessibility can be turned off',
                      value: _accessibilityLockdown
                          ? 'Locked'
                          : (_accessibilityGuard ? 'On' : 'Off'),
                      onTap: () => _open(
                        const AccessibilityProtectionScreen(),
                      ),
                    ),
                  ],
                ),
                SettingsSection(
                  header: 'REWARDS',
                  children: [
                    SettingsTile(
                      icon: CupertinoIcons.play_rectangle_fill,
                      iconColor: const Color(0xFFFF9F0A),
                      title: 'Rewards',
                      subtitle:
                          '${formatSeconds(_bonusRewardSeconds)} per wait · '
                          '${formatSeconds(_waitSeconds)} wait',
                      onTap: () => _open(const RewardsScreen()),
                    ),
                  ],
                ),
                SettingsSection(
                  header: 'GENERAL',
                  children: [
                    SettingsTile(
                      icon: CupertinoIcons.arrow_down_circle_fill,
                      title: 'Check for Updates',
                      subtitle: _checkingUpdate
                          ? 'Checking GitHub for a newer release…'
                          : 'Look for a newer release of Unplug',
                      value: AppVersion.name,
                      onTap: _checkingUpdate ? null : _checkForUpdates,
                    ),
                    SettingsTile(
                      icon: CupertinoIcons.moon_fill,
                      title: 'Daily Reset',
                      subtitle: 'Limits reset at this hour, in even hours only '
                          '— Android reports usage in even-hour buckets',
                      value: '${_resetHour.toString().padLeft(2, '0')}:00',
                      onTap: () => confirmChange(_editResetHour),
                    ),
                    SettingsSwitchTile(
                      icon: CupertinoIcons.lock_fill,
                      iconColor: const Color(0xFF30D158),
                      title: 'Settings Lock',
                      subtitle: _settingsLock
                          ? 'Loosening a setting takes a wait or a typing '
                              'challenge'
                          : 'Changes apply instantly',
                      subtitleColor:
                          _settingsLock ? const Color(0xFF30D158) : null,
                      value: _settingsLock,
                      onChanged: _toggleLock,
                    ),
                    SettingsSwitchTile(
                      icon: CupertinoIcons.chart_bar_fill,
                      iconColor: const Color(0xFF5E5CE6),
                      title: 'Active User Tracking',
                      subtitle: _activeTrackerEnabled
                          ? 'Anonymous ping at most once a day, plus one after '
                              'updates: scrambled device ID and app version '
                              'only'
                          : 'Off — no active-user pings are sent',
                      subtitleColor:
                          _activeTrackerEnabled ? null : const Color(0xFF30D158),
                      value: _activeTrackerEnabled,
                      onChanged: _toggleActiveTracker,
                    ),
                  ],
                ),
                SettingsSection(
                  header: 'ABOUT & SUPPORT',
                  footer: 'Unplug is free, has no ads and no accounts. Built by '
                      'one 18-year-old developer.',
                  children: [
                    if (DonationLinks.isConfigured)
                      SettingsTile(
                        icon: CupertinoIcons.heart_fill,
                        iconColor: const Color(0xFFFF5E5B),
                        title: 'Donate',
                        subtitle: DonationLinks.options
                            .map((o) => o.label)
                            .join(' · '),
                        onTap: () => _open(const DonateScreen()),
                      ),
                    SettingsTile(
                      icon: CupertinoIcons.star_fill,
                      iconColor: const Color(0xFFFFD60A),
                      title: githubStarPrompt,
                      onTap: () => _openUrl(unplugGithubUrl),
                    ),
                    SettingsTile(
                      icon: CupertinoIcons.chevron_left_slash_chevron_right,
                      iconColor: const Color(0xFF0A84FF),
                      title: 'Contribute',
                      subtitle: 'Code and issues on GitHub',
                      onTap: () =>
                          _openUrl('https://github.com/WhatTFF/Unplug'),
                    ),
                    SettingsTile(
                      icon: CupertinoIcons.info_circle_fill,
                      iconColor: Colors.white38,
                      title: 'About',
                      subtitle: 'Privacy, source, contact, version, developer',
                      value: AppVersion.name,
                      onTap: () => _open(const AboutScreen()),
                    ),
                  ],
                ),
                // Room for the floating bar, which sits over the last section.
                const SizedBox(height: 120),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
