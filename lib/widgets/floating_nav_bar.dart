import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// The two tabs, as one floating capsule.
///
/// A bar rather than a bottom navigation bar: the dashboard is a single scroll
/// of cards and a full-width bar pasted to the bottom edge would eat the space
/// the last card needs. Floating it leaves the content visible behind, and
/// keeps the two destinations reachable from anywhere on either tab.
class FloatingNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;

  const FloatingNavBar({
    Key? key,
    required this.index,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.55),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C1E).withOpacity(0.92),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _NavItem(
                      icon: CupertinoIcons.house_fill,
                      label: 'Home',
                      selected: index == 0,
                      onTap: () => onChanged(0),
                    ),
                    const SizedBox(width: 4),
                    _NavItem(
                      icon: CupertinoIcons.settings_solid,
                      label: 'Settings',
                      selected: index == 1,
                      onTap: () => onChanged(1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color tint =
        selected ? const Color(0xFF0A84FF) : Colors.white38;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: 120,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF0A84FF).withOpacity(0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: tint),
            const SizedBox(width: 7),
            // Flexible, not a bare Text: the bar's segments are fixed-width,
            // and a system font size or a test font that is wider than
            // expected must shrink the label rather than overflow the row.
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white38,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
