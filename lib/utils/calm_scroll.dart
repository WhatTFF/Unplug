import 'package:flutter/cupertino.dart';

/// A slightly damped vertical scroll for pages that sit under the floating bar.
///
/// Cupertino's default [BouncingScrollPhysics] moves content 1:1 with the
/// finger and starts flinging at 100 px/s, which makes a small thumb movement
/// on a long list overshoot a whole card. This scales finger movement to 80%
/// and raises the fling threshold, while leaving the bounce and fling curve
/// itself alone.
class CalmScrollPhysics extends ScrollPhysics {
  const CalmScrollPhysics({super.parent});

  static const double dragScale = 0.8;
  static const double minFling = 140;

  @override
  CalmScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      CalmScrollPhysics(parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      super.applyPhysicsToUserOffset(position, offset * dragScale);

  @override
  double get minFlingVelocity => minFling;

  @override
  double get maxFlingVelocity => 6000;
}

/// Applies [CalmScrollPhysics] on top of the normal Cupertino scroll physics.
class CalmScrollBehavior extends CupertinoScrollBehavior {
  const CalmScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      CalmScrollPhysics(parent: super.getScrollPhysics(context));
}
