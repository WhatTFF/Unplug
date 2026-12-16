import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// One destination in the floating bar.
class NavDestination {
  final IconData icon;
  final String label;

  const NavDestination({required this.icon, required this.label});
}

/// The three tabs, as one floating capsule with a sliding blue bubble.
///
/// A bar rather than a bottom navigation bar: the dashboard is a single scroll
/// of cards and a full-width bar pasted to the bottom edge would eat the space
/// the last card needs. Floating it leaves the content visible behind, and
/// keeps every destination reachable from anywhere on any tab.
///
/// The bubble is not just an animation. It can be dragged: the whole bar takes
/// a horizontal drag, the bubble follows the finger, and releasing snaps to
/// the nearest tab. Dragging a single bubble is a small target, so the gesture
/// is accepted anywhere on the bar; taps still go to the item underneath.
class FloatingNavBar extends StatefulWidget {
  final int index;
  final ValueChanged<int> onChanged;
  final List<NavDestination> destinations;

  /// Continuous page position while dragging: 0 is the first tab, 1 the
  /// second, and fractional values sit between them. The shell uses this to
  /// drag the PageView along with the bubble.
  final ValueChanged<double>? onDragProgress;

  /// Called when a drag ends without changing tabs, so the shell can animate
  /// the partially dragged page back to the current tab.
  final VoidCallback? onDragSnapBack;

  static const Duration slideDuration = Duration(milliseconds: 280);

  static const List<NavDestination> defaultDestinations = [
    NavDestination(icon: CupertinoIcons.chart_bar_fill, label: 'Statistics'),
    NavDestination(icon: CupertinoIcons.house_fill, label: 'Home'),
    NavDestination(icon: CupertinoIcons.settings_solid, label: 'Settings'),
  ];

  const FloatingNavBar({
    Key? key,
    required this.index,
    required this.onChanged,
    this.destinations = defaultDestinations,
    this.onDragProgress,
    this.onDragSnapBack,
  }) : super(key: key);

  @override
  State<FloatingNavBar> createState() => _FloatingNavBarState();
}

class _FloatingNavBarState extends State<FloatingNavBar> {
  static const double _itemWidth = 96;
  static const double _itemHeight = 54;
  static const double _padding = 6;

  /// Horizontal offset of the bubble from the selected slot while dragging.
  /// Zero at rest; the resting position is derived from [widget.index].
  double _dragDx = 0;
  bool _dragging = false;

  double get _bubbleLeft => (widget.index * _itemWidth + _dragDx)
      .clamp(0, (widget.destinations.length - 1) * _itemWidth);

  /// The slot the bubble is closest to, used to light up the item it is over
  /// before the drag ends. Without this the bubble would travel while the
  /// labels stayed dark, which reads as a rendering glitch.
  int get _visualIndex {
    if (!_dragging) return widget.index;
    return (_bubbleLeft / _itemWidth)
        .round()
        .clamp(0, widget.destinations.length - 1);
  }

  void _startDrag(DragStartDetails details) {
    setState(() {
      _dragging = true;
      _dragDx = 0;
    });
  }

  void _updateDrag(DragUpdateDetails details) {
    final min = -widget.index * _itemWidth;
    final max =
        (widget.destinations.length - 1 - widget.index) * _itemWidth;
    setState(() {
      _dragDx = (_dragDx + details.delta.dx).clamp(min, max);
    });
    widget.onDragProgress?.call(_bubbleLeft / _itemWidth);
  }

  void _endDrag() {
    final target = ((widget.index * _itemWidth + _dragDx) / _itemWidth)
        .round()
        .clamp(0, widget.destinations.length - 1);
    setState(() {
      _dragging = false;
      _dragDx = 0;
    });
    if (target != widget.index) {
      widget.onChanged(target);
    } else {
      widget.onDragSnapBack?.call();
    }
  }

  void _cancelDrag() {
    setState(() {
      _dragging = false;
      _dragDx = 0;
    });
    widget.onDragSnapBack?.call();
  }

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
                padding: const EdgeInsets.all(_padding),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C1E).withOpacity(0.92),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white10),
                ),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: _startDrag,
                  onHorizontalDragUpdate: _updateDrag,
                  onHorizontalDragEnd: (_) => _endDrag(),
                  onHorizontalDragCancel: _cancelDrag,
                  child: SizedBox(
                    width: widget.destinations.length * _itemWidth,
                    height: _itemHeight,
                    child: Stack(
                      children: [
                        // The bubble sits behind the labels: the item above it
                        // draws the selected text, so the two never double up.
                        AnimatedPositioned(
                          duration: _dragging
                              ? Duration.zero
                              : FloatingNavBar.slideDuration,
                          curve: Curves.easeOutCubic,
                          left: _bubbleLeft,
                          top: 0,
                          width: _itemWidth,
                          height: _itemHeight,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A84FF),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF0A84FF)
                                        .withOpacity(0.35),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0;
                                i < widget.destinations.length;
                                i++)
                              SizedBox(
                                width: _itemWidth,
                                height: _itemHeight,
                                child: _NavItem(
                                  destination: widget.destinations[i],
                                  selected: _visualIndex == i,
                                  onTap: () => widget.onChanged(i),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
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
  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color tint = selected ? Colors.white : Colors.white38;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(destination.icon, size: 20, color: tint),
            const SizedBox(height: 2),
            // Flexible, not a bare Text: the segments are fixed-width, and a
            // system font size or a test font that is wider than expected must
            // shrink the label rather than overflow the bar.
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tint,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
