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
import 'package:portfolio/pages/world_alef.dart';
import 'package:portfolio/pages/world_synapse.dart';
import 'package:portfolio/pixel/realm_game.dart';
import 'package:portfolio/realms/canada_race.dart';
import 'package:portfolio/realms/centuries_platformer.dart';
import 'package:portfolio/realms/synapse_defence.dart';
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

void main() {
  void desktop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<DungeonSectionState> start(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    // Leave the title screen, where there is a game to play.
    final play = find.byKey(const ValueKey('intro-play'));
    if (play.evaluate().isNotEmpty) {
      await tester.tap(play);
      await tester.pump();
    }
    return tester.state<DungeonSectionState>(find.byType(DungeonSection));
  }

  /// Walks up to [w]'s portal and steps through it.
  Future<void> enter(
    WidgetTester tester,
    DungeonSectionState dungeon,
    World w,
  ) async {
    final portal = dungeon.engine.map.portalOf(w);
    _place(dungeon.engine, portal.at.x + 0.5, portal.at.y + 1.35);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await _frames(tester, 20);
  }

  testWidgets('the game is the whole page and has the keyboard', (
    tester,
  ) async {
    desktop(tester);
    final dungeon = await start(tester);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'dungeon');
    final y0 = dungeon.engine.player.y;
    // The dungeon fills the window under the HUD; nothing scrolls beneath it.
    expect(find.byType(SingleChildScrollView), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await _frames(tester, 10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    expect(dungeon.engine.player.y, greaterThan(y0 + 1.0));

    final x0 = dungeon.engine.player.x;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await _frames(tester, 10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    expect(dungeon.engine.player.x, lessThan(x0 - 1.0));

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _frames(tester, 6);
    expect(dungeon.engine.player.dashCd, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the Alef portal opens the dungeon crawl, clearing it opens the exit, and stepping through shows results then the project',
    (tester) async {
      desktop(tester);
      final dungeon = await start(tester);
      await enter(tester, dungeon, World.alef);
      expect(dungeon.engine.map.realm, World.alef);
      expect(find.byWidgetPredicate((w) => w is RealmGame), findsNothing);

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

      await tester.tap(find.text('View the project'));
      await _frames(tester, 20);
      // The project opens in a window over the game, not further down a page.
      expect(find.byType(AlefWorld), findsOneWidget);

      await tester.tap(find.text('Back to the dungeon').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byType(AlefWorld), findsNothing);
      expect(dungeon.engine.map.isHub, isTrue);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'dungeon');
    },
  );

  for (final (world, game) in [
    (World.synapse, SynapseDefence),
    (World.centuries, CenturiesPlatformer),
    (World.canada, CanadaRally),
  ]) {
    testWidgets(
      'the ${world.name} portal opens a game of its own; winning it shows the '
      'results, then the project',
      (tester) async {
        desktop(tester);
        final dungeon = await start(tester);
        await enter(tester, dungeon, world);
        expect(find.byType(game), findsOneWidget);
        expect(dungeon.engine.map.isHub, isTrue);
        expect(dungeon.engine.paused, isTrue);
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'realm game');
        // The hall's own readouts are put away.
        expect(find.byKey(const ValueKey('class-vanguard')), findsNothing);

        // Escape pauses it, and Escape again carries on.
        RealmGame running() => tester.widget<RealmGame>(find.byType(game));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _frames(tester, 3);
        expect(find.text('PAUSED'), findsOneWidget);
        expect(running().paused, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _frames(tester, 3);
        expect(find.text('PAUSED'), findsNothing);
        expect(running().paused, isFalse);

        running().onDone(const RealmStats(elapsed: 95.4, score: 21, hits: 2));
        await _frames(tester, 4);
        expect(find.textContaining('REALM CLEARED'), findsWidgets);
        expect(find.text('21'), findsOneWidget);
        expect(dungeon.engine.cleared, {world});

        await tester.tap(find.text('View the project'));
        await _frames(tester, 20);
        expect(find.byType(game), findsNothing);
        await tester.tap(find.byTooltip('Close').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(dungeon.engine.map.isHub, isTrue);
        expect(dungeon.engine.paused, isFalse);
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'dungeon');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('V opens the project at a portal', (tester) async {
    desktop(tester);
    final dungeon = await start(tester);
    final portal = dungeon.engine.map.portalOf(World.alef);
    _place(dungeon.engine, portal.at.x + 0.5, portal.at.y + 1.35);
    await _frames(tester, 2);
    expect(find.text('VIEW THE PROJECT'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AlefWorld), findsOneWidget);
    expect(dungeon.engine.paused, isTrue);

    await tester.tap(find.byTooltip('Close').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(dungeon.engine.paused, isFalse);
    expect(dungeon.engine.map.isHub, isTrue);
  });

  testWidgets('a window opened from the header freezes the fight', (
    tester,
  ) async {
    desktop(tester);
    final dungeon = await start(tester);
    expect(dungeon.engine.paused, isFalse);
    await tester.tap(find.text('Projects').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(dungeon.engine.paused, isTrue);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(dungeon.engine.paused, isFalse);
  });

  testWidgets('clicking a portal opens its project', (tester) async {
    desktop(tester);
    final dungeon = await start(tester);
    final box = tester.getRect(find.byType(DungeonSection));
    final tile = DungeonSectionState.tileFor(box.size, hub: true);
    final e = dungeon.engine;
    for (final (w, type) in [
      (World.synapse, SynapseWorld),
      (World.alef, AlefWorld),
    ]) {
      final at = e.map.portalOf(w).at;
      await tester.tapAt(
        box.topLeft + (Offset(at.x + 0.5, at.y - 0.5) - e.camera) * tile,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(type), findsOneWidget, reason: '$w');
      await tester.tap(find.byTooltip('Close').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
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

  testWidgets('the save crystal opens the contact window', (tester) async {
    desktop(tester);
    final dungeon = await start(tester);
    final crystal = dungeon.engine.map.crystal;
    _place(dungeon.engine, crystal.at.x + 0.5, crystal.at.y + 1.35);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(ContactSection), findsOneWidget);
    expect(dungeon.engine.paused, isTrue);
  });

  testWidgets('pause menu in the crawl resumes and returns to the hub', (
    tester,
  ) async {
    desktop(tester);
    final dungeon = await start(tester);
    await enter(tester, dungeon, World.alef);
    expect(dungeon.engine.map.realm, World.alef);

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
    await _frames(tester, 20);
    expect(dungeon.engine.map.isHub, isTrue);
  });

  testWidgets('pausing a realm game, a header window over it, and leaving', (
    tester,
  ) async {
    desktop(tester);
    final dungeon = await start(tester);
    await enter(tester, dungeon, World.canada);
    final race = tester.state<CanadaRallyState>(find.byType(CanadaRally)).race;
    await _frames(tester, 80);
    expect(race.z, greaterThan(0));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    final z = race.z;
    await _frames(tester, 6);
    expect(race.z, z);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _frames(tester, 4);
    expect(find.text('PAUSED'), findsNothing);
    expect(race.z, greaterThan(z));

    // A project opened from the header freezes it, and hands the keys back.
    await tester.tap(find.text('Projects').first);
    await _frames(tester, 10);
    final held = race.z;
    await _frames(tester, 6);
    expect(race.z, held);
    await tester.tap(find.byTooltip('Close').last);
    await _frames(tester, 12);
    expect(race.z, greaterThan(held));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'realm game');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.tap(find.text('Leave the realm'));
    await _frames(tester, 20);
    expect(find.byType(CanadaRally), findsNothing);
    expect(dungeon.engine.paused, isFalse);
    expect(dungeon.engine.cleared, isEmpty);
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
    // There is no game to start, so nothing offers to.
    expect(find.byKey(const ValueKey('intro-play')), findsNothing);
    expect(find.byKey(const ValueKey('intro-projects')), findsOneWidget);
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
