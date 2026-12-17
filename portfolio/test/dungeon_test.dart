import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/boon_picker.dart';
import 'package:portfolio/dungeon/dungeon_engine.dart';
import 'package:portfolio/dungeon/dungeon_map.dart';
import 'package:portfolio/dungeon/dungeon_view.dart';
import 'package:portfolio/main.dart';
import 'package:portfolio/pages/contact_section.dart';
import 'package:portfolio/pages/world_synapse.dart';
import 'package:portfolio/theme/palette.dart';

void _place(DungeonEngine e, double x, double y) {
  e.player
    ..x = x
    ..y = y
    ..vx = 0
    ..vy = 0;
}

/// Pumps real frames so the game's ticker runs.
Future<void> _frames(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

double _pageOffset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).first)
    .position
    .pixels;

void main() {
  void desktop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<DungeonSectionState> start(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.text('PRESS START'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    return tester.state<DungeonSectionState>(find.byType(DungeonSection));
  }

  testWidgets('PRESS START hands the keyboard to the dungeon', (tester) async {
    desktop(tester);
    final dungeon = await start(tester);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'dungeon');
    final y0 = dungeon.engine.player.y;
    final scroll = _pageOffset(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await _frames(tester, 10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    expect(dungeon.engine.player.y, greaterThan(y0 + 1.0));

    final x0 = dungeon.engine.player.x;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await _frames(tester, 10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    expect(dungeon.engine.player.x, lessThan(x0 - 1.0));

    // Arrows and Space play the game; they must not scroll the page.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _frames(tester, 6);
    expect(_pageOffset(tester), scroll);
    expect(dungeon.engine.player.dashCd, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'entering a portal opens its realm, clearing it opens the exit, and stepping through shows results then the project',
    (tester) async {
      desktop(tester);
      final dungeon = await start(tester);
      final portal = dungeon.engine.map.portalOf(World.synapse);
      _place(dungeon.engine, portal.at.x + 0.5, portal.at.y + 1.35);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(dungeon.engine.map.realm, World.synapse);

      // Clear all three chambers of the realm.
      for (var i = 0; i < 3; i++) {
        final center = dungeon.engine.map.chambers[i].area.center;
        _place(dungeon.engine, center.dx, center.dy);
        await _frames(tester, 25); // > 1.0s so chamber 0 wakes
        expect(dungeon.engine.active, i);
        for (final en in dungeon.engine.enemies) {
          en.hp = 0;
        }
        await _frames(tester, 3);
        // Every chamber but the last offers three boons; 1 takes the first.
        await _frames(tester, 24);
        if (i < 2) {
          expect(find.byType(BoonPicker), findsOneWidget);
          expect(dungeon.engine.paused, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
          await tester.pump();
          expect(find.byType(BoonPicker), findsNothing);
          expect(
            dungeon.engine.player.boons.values.fold(0, (a, n) => a + n),
            i + 1,
          );
        } else {
          expect(find.byType(BoonPicker), findsNothing);
        }
      }
      expect(dungeon.engine.realmCleared, isTrue);
      expect(dungeon.engine.exitActive, isTrue);

      // Step up to the exit portal and use it.
      final exit = dungeon.engine.map.exit!;
      _place(dungeon.engine, exit.at.x + 0.5, exit.at.y + 1.35);
      await _frames(tester, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      await _frames(tester, 4);

      expect(find.text('REALM CLEARED'), findsWidgets);
      expect(find.text('REALM UNLOCKED: Shared Centuries'), findsOneWidget);

      await tester.tap(find.text('View the project'));
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.getTopLeft(find.byType(SynapseWorld)).dy, lessThan(200));

      // Returning goes back to the hub with the next realm unlocked.
      await tester.tap(find.text('Back to the dungeon').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.getTopLeft(find.byType(DungeonSection)).dy, lessThan(200));
      expect(dungeon.engine.map.isHub, isTrue);
      expect(dungeon.engine.unlocked(World.centuries), isTrue);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'dungeon');
    },
  );

  testWidgets('a sealed portal refuses entry and shows why', (tester) async {
    desktop(tester);
    final dungeon = await start(tester);
    final portal = dungeon.engine.map.portalOf(World.centuries);
    _place(dungeon.engine, portal.at.x + 0.5, portal.at.y + 1.35);
    await _frames(tester, 2);

    expect(find.text('Sealed: clear Synapse OS first'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await _frames(tester, 6);
    expect(dungeon.engine.map.isHub, isTrue);
  });

  testWidgets('the sage talks, page by page', (tester) async {
    desktop(tester);
    final dungeon = await start(tester);
    final sage = dungeon.engine.map.props.firstWhere(
      (p) => p.kind == PropKind.sage,
    );
    _place(dungeon.engine, sage.at.x + 0.5, sage.at.y + 1.35);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('THE ARCHIVIST'), findsOneWidget);
    expect(find.text('1/5'), findsOneWidget);

    // First press finishes the line, the second turns the page.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('2/5'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('THE ARCHIVIST'), findsNothing);
  });

  testWidgets('the save crystal goes to the contact section', (tester) async {
    desktop(tester);
    final dungeon = await start(tester);
    final crystal = dungeon.engine.map.crystal;
    _place(dungeon.engine, crystal.at.x + 0.5, crystal.at.y + 1.35);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(tester.getTopLeft(find.byType(ContactSection)).dy, lessThan(400));
  });

  testWidgets('pause menu in a realm resumes and returns to the hub', (
    tester,
  ) async {
    desktop(tester);
    final dungeon = await start(tester);
    final portal = dungeon.engine.map.portalOf(World.synapse);
    _place(dungeon.engine, portal.at.x + 0.5, portal.at.y + 1.35);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(dungeon.engine.map.realm, World.synapse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(dungeon.engine.paused, isTrue);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('PAUSED'), findsNothing);
    expect(dungeon.engine.paused, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.tap(find.text('Leave the realm'));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(dungeon.engine.map.isHub, isTrue);
  });

  for (final size in const [Size(1440, 900), Size(1024, 768)]) {
    testWidgets('prompts near the top wall stay on screen at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dungeon = await start(tester);
      final map = dungeon.engine.map;
      final box = tester.getRect(find.byType(DungeonSection));
      for (final (prop, label) in [
        (map.crystal, 'Save crystal'),
        (map.portalOf(World.synapse), 'Synapse OS'),
      ]) {
        _place(dungeon.engine, prop.at.x + 0.5, prop.at.y + 1.35);
        await _frames(tester, 40); // let the camera settle
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('dungeon-prompt')),
            matching: find.text(label),
          ),
          findsOneWidget,
          reason: label,
        );
        final prompt = find.byKey(const ValueKey('dungeon-prompt'));
        final r = tester.getRect(prompt);
        expect(r.top, greaterThanOrEqualTo(box.top), reason: label);
        expect(r.bottom, lessThanOrEqualTo(box.bottom), reason: label);
        expect(r.left, greaterThanOrEqualTo(box.left), reason: label);
        expect(r.right, lessThanOrEqualTo(box.right), reason: label);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('on a phone, the dungeon shows the desktop-only notice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await start(tester);
    expect(find.text('Best played on a computer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '1-3 keys, class pills, F and right-click drive classes and secondary skills',
    (tester) async {
      desktop(tester);
      final dungeon = await start(tester);
      expect(dungeon.engine.player.heroClass, HeroClass.vanguard);
      expect(find.text('Blade'), findsOneWidget);
      expect(find.text('RMB/F'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pump();
      expect(dungeon.engine.player.heroClass, HeroClass.arcanist);
      expect(find.text('Astral bolt'), findsOneWidget);
      expect(find.text('Repulse wave'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pump();
      expect(dungeon.engine.player.heroClass, HeroClass.shadow);
      expect(find.text('Twin blades'), findsOneWidget);
      expect(find.text('Fan of knives'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('class-vanguard')));
      await tester.pump();
      expect(dungeon.engine.player.heroClass, HeroClass.vanguard);
      expect(find.text('Blade'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await _frames(tester, 2);
      expect(dungeon.engine.player.bashCd, greaterThan(0));

      dungeon.engine.player
        ..bashCd = 0
        ..bashT = 99;
      final center = tester.getCenter(find.byType(DungeonSection));
      final ptr = TestPointer(7, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        ptr.down(center, buttons: kSecondaryMouseButton),
      );
      await tester.sendEventToBinding(ptr.up());
      await _frames(tester, 2);
      expect(dungeon.engine.player.bashCd, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );
}
