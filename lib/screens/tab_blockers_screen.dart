import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/app_group.dart';
import '../services/storage_service.dart';
import '../widgets/settings_challenge.dart';
import '../widgets/settings_section.dart';

/// The in-app tab blockers.
///
/// One page of switches rather than a section buried between the group list and
/// the reward ratio: this is the half of Unplug that blocks content *inside*
/// apps, it is the part most likely to need per-app troubleshooting, and it was
/// the biggest reason the single settings list needed scrolling to reach
/// anything below it.
class TabBlockersScreen extends StatefulWidget {
  const TabBlockersScreen({Key? key}) : super(key: key);

  @override
  State<TabBlockersScreen> createState() => _TabBlockersScreenState();
}

class _TabBlockersScreenState extends State<TabBlockersScreen>
    with SettingsChallenge {
  final StorageService _storage = StorageService();

  late List<BannedFeature> _blockers;

  @override
  void initState() {
    super.initState();
    _blockers = _storage.loadGlobalTabBlockers();
  }

  Future<void> _setEnabled(BannedFeature feature, bool value) async {
    setState(() => feature.isEnabled = value);
    await _storage.saveGlobalTabBlockers(_blockers);
  }

  IconData _iconFor(String name) {
    if (name.contains('YouTube')) return CupertinoIcons.play_rectangle_fill;
    if (name.contains('Instagram')) return CupertinoIcons.camera_fill;
    if (name.contains('Snapchat')) return CupertinoIcons.chat_bubble_2_fill;
    if (name.contains('Facebook')) return CupertinoIcons.film_fill;
    return CupertinoIcons.shield_fill;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Tab Blockers',
            style: TextStyle(color: Colors.white)),
        previousPageTitle: 'Settings',
        backgroundColor: const Color(0xFF0F0F0F).withOpacity(0.9),
        border: null,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const SizedBox(height: 12),
            SettingsSection(
              header: 'IN-APP TAB BLOCKERS',
              footer: 'Blocks short-form content tabs (YouTube Shorts, '
                  'Instagram Reels, Snapchat Spotlight & Stories, etc.) while '
                  'keeping the rest of the application accessible. Turning a '
                  'blocker on is instant — turning it off requires a challenge.',
              children: _blockers.isEmpty
                  ? [
                      SettingsTile(
                        icon: CupertinoIcons.arrow_counterclockwise,
                        title: 'Load Default Tab Blockers',
                        subtitle: 'YouTube Shorts, Instagram Reels, Snapchat '
                            'Spotlight & Stories',
                        onTap: () {
                          setState(() {
                            _blockers = _storage.loadGlobalTabBlockers();
                          });
                        },
                      ),
                    ]
                  : _blockers
                      .map(
                        (feature) => SettingsSwitchTile(
                          icon: _iconFor(feature.name),
                          iconColor: const Color(0xFFFF3B30),
                          title: feature.name,
                          subtitle: feature.isEnabled
                              ? 'Active • Auto-back on tab open'
                              : 'Disabled',
                          subtitleColor: feature.isEnabled
                              ? const Color(0xFF30D158)
                              : null,
                          value: feature.isEnabled,
                          onChanged: (value) {
                            // On free, off challenged: the same precedent the
                            // directional rule is built on.
                            if (value) {
                              _setEnabled(feature, true);
                            } else {
                              confirmChange(() => _setEnabled(feature, false));
                            }
                          },
                        ),
                      )
                      .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
