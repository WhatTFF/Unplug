import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// The card colour every settings surface uses. Exported so a page with a
/// bespoke card (the group header) does not invent a fifth shade of near-black.
const Color settingsSurface = Color(0xFF1C1C1E);

/// One settings section, styled once.
///
/// Every section used to carry its own `CupertinoListSection.insetGrouped` plus
/// an identical `BoxDecoration`, repeated a dozen times across two files. The
/// repetition is how the section paddings drifted apart.
class SettingsSection extends StatelessWidget {
  final String header;
  final String? footer;
  final List<Widget> children;

  const SettingsSection({
    Key? key,
    required this.header,
    this.footer,
    required this.children,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      backgroundColor: Colors.black,
      decoration: BoxDecoration(
        color: settingsSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      header: Text(
        header,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
        ),
      ),
      footer: footer == null
          ? null
          : Text(
              footer!,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 12,
                height: 1.35,
              ),
            ),
      children: children,
    );
  }
}

/// A tappable settings row with an icon, an optional value and a chevron.
class SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  const SettingsTile({
    Key? key,
    required this.icon,
    this.iconColor = const Color(0xFF0A84FF),
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.destructive = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final Color tint = destructive ? const Color(0xFFFF3B30) : iconColor;
    return CupertinoListTile(
      backgroundColor: settingsSurface,
      leading: Icon(icon, color: tint, size: 22),
      title: Text(
        title,
        style: TextStyle(color: destructive ? tint : Colors.white),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
      additionalInfo: value == null
          ? null
          : Text(value!, style: const TextStyle(color: Colors.white70)),
      trailing: trailing ??
          (onTap == null ? null : const CupertinoListTileChevron()),
      onTap: onTap,
    );
  }
}

/// A settings row whose control is a switch.
///
/// Separate from [SettingsTile] because a switch row must not also offer a tap
/// target: two ways to change the same thing, with only one of them gated, is
/// exactly the bug the directional rule exists to prevent.
class SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SettingsSwitchTile({
    Key? key,
    required this.icon,
    this.iconColor = const Color(0xFF0A84FF),
    required this.title,
    this.subtitle,
    this.subtitleColor,
    required this.value,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return CupertinoListTile(
      backgroundColor: settingsSurface,
      leading: Icon(icon, color: iconColor, size: 22),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                color: subtitleColor ?? Colors.white38,
                fontSize: 12,
              ),
            ),
      trailing: CupertinoSwitch(value: value, onChanged: onChanged),
    );
  }
}
