import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'services/donation_links.dart';

/// Optional support page.
///
/// Reached from Settings, the wait dialog and the one-time week prompt. It is
/// a plain list of links: nothing is bought or unlocked here, and no donation
/// changes what the app does. Unplug is GPL-3.0 and fully functional without
/// this screen ever being opened — that is the point, and the copy says so.
class DonateScreen extends StatelessWidget {
  /// Optional override for tests and previews. Production always reads
  /// [DonationLinks.options], which is the single configuration point.
  final List<DonationOption>? options;

  const DonateScreen({Key? key, this.options}) : super(key: key);

  Future<void> _open(BuildContext context, DonationOption option) async {
    final uri = Uri.tryParse(option.url);
    var launched = false;
    if (uri != null) {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (!launched && context.mounted) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text("Couldn't open that link"),
          content: Text(option.url),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = this.options ?? DonationLinks.options;
    final primary = CupertinoTheme.of(context).primaryColor;

    return CupertinoPageScaffold(
      backgroundColor: Colors.black,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Support Unplug',
            style: TextStyle(color: Colors.white)),
        previousPageTitle: 'Back',
        backgroundColor: const Color(0xFF0F0F0F).withOpacity(0.9),
        border: null,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const SizedBox(height: 28),
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(CupertinoIcons.heart_fill, color: primary, size: 36),
              ),
            ),
            const SizedBox(height: 18),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Unplug is free, has no ads, and has no accounts.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                "I'm the lone developer, and I'm 17. If Unplug has helped, you "
                'can chip in — any amount, one-off or monthly. Nothing about '
                "the app changes if you don't, and nothing is unlocked if you "
                'do. No pressure.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 14, height: 1.35),
              ),
            ),
            const SizedBox(height: 26),
            if (options.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'No donation links are configured in this build.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
              )
            else
              CupertinoListSection.insetGrouped(
                backgroundColor: Colors.black,
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C1E),
                  borderRadius: BorderRadius.circular(12),
                ),
                header: const Text('DONATE',
                    style: TextStyle(color: Colors.white54)),
                footer: const Text(
                  'Donations go straight to the 17-year-old solo developer '
                  'through the service you pick. Unplug never sees or stores '
                  'payment details.',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
                children: options.map((option) {
                  final icon = donationIcon(option.id);
                  return CupertinoListTile(
                    backgroundColor: const Color(0xFF1C1C1E),
                    leading: Icon(icon.icon, color: icon.color, size: 22),
                    title: Text(option.label,
                        style: const TextStyle(color: Colors.white)),
                    subtitle: Text(
                      option.detail,
                      style: const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _open(context, option),
                  );
                }).toList(),
              ),
            const SizedBox(height: 8),
            CupertinoListSection.insetGrouped(
              backgroundColor: Colors.black,
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(12),
              ),
              header: const Text('CONTRIBUTE',
                  style: TextStyle(color: Colors.white54)),
              children: [
                CupertinoListTile(
                  backgroundColor: const Color(0xFF1C1C1E),
                  leading: const Icon(CupertinoIcons.chevron_left_slash_chevron_right,
                      color: Color(0xFF0A84FF), size: 22),
                  title: const Text('Code and issues',
                      style: TextStyle(color: Colors.white)),
                  subtitle: const Text(
                    'Prefer to contribute code? It is all on GitHub.',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () async {
                    final uri =
                        Uri.parse('https://github.com/WhatTFF/Unplug');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
