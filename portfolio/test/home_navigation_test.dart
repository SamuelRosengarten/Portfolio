import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/main.dart';
import 'package:portfolio/pages/about_section.dart';
import 'package:portfolio/pages/contact_section.dart';
import 'package:portfolio/pages/world_alef.dart';
import 'package:portfolio/pages/world_canada.dart';
import 'package:portfolio/pages/world_centuries.dart';
import 'package:portfolio/pages/world_map_section.dart';
import 'package:portfolio/pages/world_synapse.dart';

double _pageOffset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).first)
    .position
    .pixels;

/// Lets a 550ms section scroll finish. The page has looping backdrops, so
/// pumpAndSettle would never return.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
}

void _desktop(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('every section is on one continuously scrolling page', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    for (final type in [
      AboutSection,
      WorldMapSection,
      SynapseWorld,
      CenturiesWorld,
      CanadaWorld,
      AlefWorld,
      ContactSection,
    ]) {
      expect(find.byType(type), findsOneWidget, reason: '$type');
    }
    expect(find.textContaining("Hi, I'm Samuel."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HUD links and world squares scroll to their section', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    expect(_pageOffset(tester), 0);

    var previous = 0.0;
    Future<void> go(Finder target, String reason) async {
      await tester.tap(target);
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: reason);
      expect(_pageOffset(tester), greaterThan(previous), reason: reason);
      previous = _pageOffset(tester);
    }

    await go(find.text('Worlds').first, 'Worlds');
    for (final name in ['Synapse OS', 'Shared Centuries', 'Across Canada', 'Alef Delve']) {
      await go(find.byTooltip(name), name);
    }
    await go(find.text('Contact').first, 'Contact');

    await tester.tap(find.text('About').first);
    await _settle(tester);
    expect(_pageOffset(tester), 0);
  });

  testWidgets('PRESS START scrolls to the player card and unlocks an achievement', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('0000'), findsOneWidget);
    await tester.tap(find.text('PRESS START'));
    await _settle(tester);
    expect(_pageOffset(tester), greaterThan(0));
    expect(find.text('Player 1 ready'), findsOneWidget, reason: 'toast');
    expect(find.text('0100'), findsOneWidget, reason: 'coins');

    // The toast leaves on its own.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Player 1 ready'), findsNothing);
  });

  testWidgets('the world map ENTER button jumps to the selected world', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    await tester.tap(find.text('Worlds').first);
    await _settle(tester);
    // Hover-free selection: tapping a stop selects it, the card follows.
    await tester.tap(find.text('ACROSS CANADA'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Road-trip web app'), findsOneWidget);
    await tester.tap(find.text('ENTER WORLD'));
    await _settle(tester);

    final top = tester.getTopLeft(find.byType(CanadaWorld)).dy;
    expect(top, lessThan(200));
  });

  testWidgets('theme and language toggles rebuild the page', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    await tester.tap(find.byTooltip('Switch to light mode'));
    await tester.pump();
    expect(find.byTooltip('Switch to dark mode'), findsOneWidget);

    await tester.tap(find.byTooltip('Passer au français'));
    await tester.pump();
    expect(find.textContaining('Salut, je suis Samuel.'), findsOneWidget);
    expect(find.text('À propos'), findsWidgets);
    expect(find.text('APPUIE SUR START'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the coin counter opens the achievements list', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    await tester.tap(find.byTooltip('See achievements'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ACHIEVEMENTS 0/8'), findsOneWidget);
    expect(find.text('???'), findsNWidgets(8));
    await tester.tap(find.text('CLOSE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('ACHIEVEMENTS 0/8'), findsNothing);
  });

  for (final size in [
    const Size(390, 844),
    const Size(768, 1024),
    const Size(1440, 900),
    const Size(1440, 600),
  ]) {
    testWidgets('the title screen fills the window at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MyApp());
      await tester.pump();

      // PRESS START is visible without scrolling.
      final button = tester.getBottomLeft(find.text('PRESS START'));
      expect(button.dy, lessThan(size.height));
      expect(tester.takeException(), isNull);
    });
  }
}
