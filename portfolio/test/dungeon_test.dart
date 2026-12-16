import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/dungeon_engine.dart';
import 'package:portfolio/dungeon/dungeon_map.dart';
import 'package:portfolio/dungeon/dungeon_view.dart';
import 'package:portfolio/main.dart';
import 'package:portfolio/pages/contact_section.dart';
import 'package:portfolio/pages/world_synapse.dart';
import 'package:portfolio/theme/palette.dart';

/// Runs the engine until the player stops walking.
void _finishStep(DungeonEngine e) {
  for (var i = 0; i < 1000 && e.busy; i++) {
    e.tick(0.05, const Rect.fromLTWH(0, 0, 20, 12));
  }
}

void _place(DungeonEngine e, Cell c) {
  e.player
    ..cell = c
    ..from = c
    ..t = 1;
}

/// Pumps real frames so the game's ticker runs: one `pump(duration)` is only
/// one frame.
Future<void> _frames(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

double _pageOffset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).first)
    .position
    .pixels;

void main() {
  group('engine', () {
    test('a step moves the player exactly one tile', () {
      final e = DungeonEngine(motion: false);
      final start = e.player.cell;
      expect(e.step(Dir.down), isA<Moved>());
      _finishStep(e);
      expect(e.player.cell, Cell(start.x, start.y + 1));
    });

    test('walls block the player', () {
      final e = DungeonEngine(motion: false);
      _place(e, const Cell(10, 8)); // west edge of the hall, beside a wall
      expect(e.step(Dir.left), isA<HitWall>());
      _finishStep(e);
      expect(e.player.cell, const Cell(10, 8));
    });

    test('walking into a portal uses it instead of moving', () {
      final e = DungeonEngine(motion: false);
      final portal = e.map.portalOf(World.synapse);
      _place(e, Cell(portal.at.x, portal.at.y + 1));
      final bump = e.step(Dir.up);
      expect(bump, isA<UsedProp>());
      expect((bump as UsedProp).prop.world, World.synapse);
      expect(e.player.cell, Cell(portal.at.x, portal.at.y + 1));
    });

    test('walking into a bug squashes it', () {
      final e = DungeonEngine(motion: false);
      final bug = e.bugs.first;
      _place(e, Cell(bug.cell.x - 1, bug.cell.y));
      expect(e.step(Dir.right), isA<SquashedBug>());
      expect(e.bugsSquashed, 1);
    });

    test('stepping on a coin picks it up', () {
      final e = DungeonEngine(motion: false);
      var picked = 0;
      e.onCoin = () => picked++;
      const coin = Cell(17, 15);
      _place(e, const Cell(16, 15));
      e.step(Dir.right);
      _finishStep(e);
      expect(picked, 1);
      expect(e.coins.contains(coin), isFalse);
      expect(e.coinsFound, 1);
    });

    test('clicking a far tile walks the whole path', () {
      final e = DungeonEngine(motion: false);
      e.walkTo(const Cell(15, 8));
      _finishStep(e);
      expect(e.player.cell, const Cell(15, 8));
    });

    test('clicking a portal walks to it and goes in', () {
      final e = DungeonEngine(motion: false);
      Bump? last;
      e.onBump = (b) => last = b;
      e.walkTo(e.map.portalOf(World.alef).at);
      _finishStep(e);
      expect(last, isA<UsedProp>());
      expect((last as UsedProp).prop.world, World.alef);
    });

    test(
      'every portal, the sage, the chest and the crystal can be reached',
      () {
        final map = DungeonMap.instance;
        for (final p in map.props.where((p) => p.usable)) {
          final reachable = Dir.values.any((d) {
            final n = d.from(p.at);
            return map.isOpen(n) && map.path(map.spawn, n) != null;
          });
          expect(reachable, isTrue, reason: '${p.kind} at ${p.at}');
        }
        for (final c in map.coins) {
          expect(map.path(map.spawn, c), isNotNull, reason: 'coin at $c');
        }
      },
    );
  });

  group('in the page', () {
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

    testWidgets('PRESS START hands the keyboard to the dungeon', (
      tester,
    ) async {
      desktop(tester);
      final dungeon = await start(tester);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'dungeon');
      final before = dungeon.playerCell;
      final scroll = _pageOffset(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _frames(tester);
      expect(dungeon.playerCell, Cell(before.x, before.y + 1));

      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await _frames(tester);
      expect(dungeon.playerCell, Cell(before.x - 1, before.y + 1));

      // Arrows and Space play the game; they must not scroll the page.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await _frames(tester);
      expect(_pageOffset(tester), scroll);
      expect(tester.takeException(), isNull);
    });

    testWidgets('walking into a portal opens that world', (tester) async {
      desktop(tester);
      final dungeon = await start(tester);
      final portal = dungeon.engine.map.portalOf(World.synapse);
      _place(dungeon.engine, Cell(portal.at.x, portal.at.y + 1));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final top = tester.getTopLeft(find.byType(SynapseWorld)).dy;
      expect(top, lessThan(200));

      // The world sends you back.
      await tester.tap(find.text('Back to the dungeon').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.getTopLeft(find.byType(DungeonSection)).dy, lessThan(200));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'dungeon');
    });

    testWidgets('the sage talks, page by page', (tester) async {
      desktop(tester);
      final dungeon = await start(tester);
      final sage = dungeon.engine.map.props.firstWhere(
        (p) => p.kind == PropKind.sage,
      );
      _place(dungeon.engine, Cell(sage.at.x, sage.at.y + 1));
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
      _place(dungeon.engine, Cell(crystal.at.x, crystal.at.y + 1));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.getTopLeft(find.byType(ContactSection)).dy, lessThan(400));
    });

    for (final size in const [Size(1440, 900), Size(390, 844)]) {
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
          _place(dungeon.engine, Cell(prop.at.x, prop.at.y + 1));
          await _frames(tester, 60); // let the camera settle
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dungeon-prompt')),
              matching: find.text(label),
            ),
            findsOneWidget,
            reason: label,
          );
          final text = find.byKey(const ValueKey('dungeon-prompt'));
          final r = tester.getRect(text);
          expect(r.top, greaterThanOrEqualTo(box.top), reason: label);
          expect(r.bottom, lessThanOrEqualTo(box.bottom), reason: label);
          expect(r.left, greaterThanOrEqualTo(box.left), reason: label);
          expect(r.right, lessThanOrEqualTo(box.right), reason: label);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('on a phone the D-pad walks', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dungeon = await start(tester);
      final before = dungeon.playerCell;
      await tester.tap(find.bySemanticsLabel('Move down'));
      await _frames(tester);
      expect(dungeon.playerCell, Cell(before.x, before.y + 1));
      expect(tester.takeException(), isNull);
    });
  });
}
