import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/dungeon_view.dart';
import 'package:portfolio/main.dart';
import 'package:portfolio/pages/contact_section.dart';
import 'package:portfolio/pages/world_alef.dart';
import 'package:portfolio/pages/world_canada.dart';
import 'package:portfolio/pages/world_centuries.dart';
import 'package:portfolio/pages/world_synapse.dart';

/// Lets a window finish opening or closing. The game loops forever, so
/// pumpAndSettle would never return.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void _desktop(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the game is the only thing on the page', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.byType(DungeonSection), findsOneWidget);
    for (final type in [
      SynapseWorld,
      CenturiesWorld,
      CanadaWorld,
      AlefWorld,
      ContactSection,
    ]) {
      expect(find.byType(type), findsNothing, reason: '$type');
    }
    // No scrolling page under the HUD, and the game fills the window.
    expect(find.byType(SingleChildScrollView), findsNothing);
    final box = tester.getRect(find.byType(DungeonSection));
    expect(box.bottom, closeTo(900, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HUD links open each project in a window over the game', (
    tester,
  ) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    final windows = {
      'Synapse OS': SynapseWorld,
      'Shared Centuries': CenturiesWorld,
      'Across Canada': CanadaWorld,
      'Alef Delve': AlefWorld,
    };
    for (final MapEntry(key: name, value: type) in windows.entries) {
      await tester.tap(find.byTooltip(name));
      await _settle(tester);
      expect(find.byType(type), findsOneWidget, reason: name);
      // The game is still there behind it, and frozen.
      expect(find.byType(DungeonSection), findsOneWidget, reason: name);
      expect(tester.takeException(), isNull, reason: name);

      await tester.tap(find.byTooltip('Close').last);
      await _settle(tester);
      expect(find.byType(type), findsNothing, reason: name);
    }

    await tester.tap(find.text('Contact').first);
    await _settle(tester);
    expect(find.byType(ContactSection), findsOneWidget);
    await tester.tap(find.byTooltip('Close').last);
    await _settle(tester);
    expect(find.byType(ContactSection), findsNothing);
  });

  testWidgets('the first key press is PRESS START and unlocks it', (
    tester,
  ) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('0000'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await _settle(tester);
    expect(find.text('Player 1 ready'), findsOneWidget, reason: 'toast');
    expect(find.text('0100'), findsOneWidget, reason: 'coins');

    // The toast leaves on its own.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Player 1 ready'), findsNothing);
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
    expect(find.text('À propos'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the coin counter opens the achievements list', (tester) async {
    _desktop(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    await tester.tap(find.byTooltip('See achievements'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ACHIEVEMENTS 0/11'), findsOneWidget);
    expect(find.text('???'), findsNWidgets(11));
    await tester.tap(find.text('CLOSE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('ACHIEVEMENTS 0/11'), findsNothing);
  });

  for (final size in [
    const Size(390, 844),
    const Size(768, 1024),
    const Size(1440, 900),
    const Size(1440, 600),
  ]) {
    testWidgets(
      'the game fills the window at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const MyApp());
        await tester.pump();

        final box = tester.getRect(find.byType(DungeonSection));
        expect(box.bottom, closeTo(size.height, 1));
        expect(box.width, size.width);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
