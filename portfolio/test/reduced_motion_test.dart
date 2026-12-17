import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/main.dart';

void main() {
  testWidgets('with reduced motion on, every looping animation holds still', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(const MyApp());
    // Starfields, blinking text and bobbing sprites would keep this from
    // ever settling if any of them ignored the setting.
    await tester.pumpAndSettle();

    await tester.tap(find.text('Contact').first);
    await tester.pumpAndSettle();
    expect(find.text('CONTINUE?'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
