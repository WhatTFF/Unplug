import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unplug/utils/calm_scroll.dart';

void main() {
  test('calm scroll dampens finger movement and raises fling thresholds', () {
    const base = BouncingScrollPhysics();
    const calm = CalmScrollPhysics(parent: base);
    final metrics = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 1000,
      pixels: 200,
      viewportDimension: 500,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 1,
    );

    // 100 px of finger travel becomes 80 px of content movement.
    expect(
      calm.applyPhysicsToUserOffset(metrics, 100),
      closeTo(CalmScrollPhysics.dragScale * 100, 0.001),
    );
    expect(calm.minFlingVelocity, greaterThan(base.minFlingVelocity));
    expect(calm.maxFlingVelocity, lessThan(base.maxFlingVelocity));
  });

  test('applyTo keeps the calm layer on top', () {
    const calm = CalmScrollPhysics();
    final applied = calm.applyTo(const BouncingScrollPhysics());
    expect(applied, isA<CalmScrollPhysics>());
  });
}
