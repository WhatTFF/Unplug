import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../generated/app_version.dart';
import '../services/donation_links.dart';
import '../services/update_checker.dart';
import '../widgets/github_star_link.dart';
import '../widgets/settings_section.dart';
import '../donate_screen.dart';

/// Privacy, source, contact, the tip jar and the version number.
///
/// Moved off the settings index because none of it is a setting: it was four
/// rows of things to read and one link to a page, sitting under a heading that
/// claimed otherwise.
class AboutScreen extends StatelessWidget {
  const AboutScreen({Key? key}) : super(key: key);

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('About', style: TextStyle(color: Colors.white)),
        previousPageTitle: 'Settings',
        backgroundColor: const Color(0xFF0F0F0F).withOpacity(0.9),
        border: null,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const SizedBox(height: 12),
            const SettingsSection(
              header: 'PRIVACY',
              footer: 'Unplug has no accounts and no analytics SDKs. Your app '
                  'usage stays on this phone. One anonymous daily ping sends a '
                  'scrambled device ID and app version to count active users; '
                  'turn it off in Settings → Active User Tracking.',
              children: [
                SettingsTile(
                  icon: CupertinoIcons.lock_fill,
                  iconColor: Color(0xFF30D158),
                  title: 'Privacy',
                  value: 'Usage stays local',
                ),
              ],
            ),
            SettingsSection(
              header: 'ABOUT',
              children: [
                SettingsTile(
                  icon: CupertinoIcons.globe,
                  iconColor: const Color(0xFF30D158),
                  title: 'Website',
                  subtitle: 'whattff.github.io/Unplug',
                  onTap: () => _open('https://whattff.github.io/Unplug/'),
                ),
                SettingsTile(
                  icon: CupertinoIcons.chevron_left_slash_chevron_right,
                  title: 'Open Source',
                  value: 'GitHub',
                  onTap: () => _open('https://github.com/WhatTFF/Unplug'),
                ),
                SettingsTile(
                  icon: CupertinoIcons.mail_solid,
                  iconColor: const Color(0xFFFF9F0A),
                  title: 'Contact & Feedback',
                  subtitle: 'Report bugs or suggest features',
                  onTap: () =>
                      _open('https://github.com/WhatTFF/Unplug/issues'),
                ),
                SettingsTile(
                  icon: CupertinoIcons.bag_fill,
                  iconColor: const Color(0xFF0A84FF),
                  title: 'Orion Store',
                  subtitle: 'Get Unplug from Orion',
                  onTap: () => _open(orionStoreUrl),
                ),
                SettingsTile(
                  icon: CupertinoIcons.person_crop_circle_fill,
                  iconColor: const Color(0xFFBF5AF2),
                  title: 'About me',
                  subtitle: 'The 18-year-old solo developer on GitHub',
                  onTap: () => _open('https://github.com/WhatTFF'),
                ),
                const SettingsTile(
                  icon: CupertinoIcons.info_circle_fill,
                  iconColor: Colors.white38,
                  title: 'Version',
                  value: AppVersion.name,
                ),
              ],
            ),
            // Only rendered when at least one donation link exists, so a build
            // cut before the accounts were set up has no dead row. Nothing here
            // is gated by the settings lock: giving money is not a way around a
            // limit.
            if (DonationLinks.isConfigured)
              SettingsSection(
                header: 'SUPPORT',
                footer: 'Unplug is free, has no ads and no accounts. Built by '
                    'one developer — an 18-year-old. Donations are optional and '
                    'change nothing about the app.',
                children: [
                  SettingsTile(
                    icon: CupertinoIcons.heart_fill,
                    iconColor: const Color(0xFFFF5E5B),
                    title: 'Donate',
                    subtitle: DonationLinks.options
                        .map((o) => o.label)
                        .join(' · '),
                    onTap: () => Navigator.of(context).push(
                      CupertinoPageRoute(builder: (_) => const DonateScreen()),
                    ),
                  ),
                  SettingsTile(
                    icon: CupertinoIcons.star_fill,
                    iconColor: const Color(0xFFFFD60A),
                    title: githubStarPrompt,
                    onTap: () => _open(unplugGithubUrl),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Unplug',
                style: TextStyle(color: Colors.white24, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
