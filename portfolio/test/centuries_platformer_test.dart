import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/i18n/app_language.dart';
import 'package:portfolio/i18n/centuries_platformer_strings.dart';
import 'package:portfolio/i18n/strings.dart';
import 'package:portfolio/pixel/pixel_stage.dart';
import 'package:portfolio/pixel/realm_game.dart';
import 'package:portfolio/realms/centuries_engine.dart';
import 'package:portfolio/realms/centuries_levels.dart';
import 'package:portfolio/realms/centuries_platformer.dart';
import 'package:portfolio/theme/palette.dart';
import 'package:portfolio/theme/theme_controller.dart';

const _dt = 1 / 60;

/// Plays the way a visitor would: run right, jump what is in the way, answer
/// the claims, then light the four lanterns.
class Bot {
  Bot(this.e);

  final CenturiesEngine e;
  int _hold = 0;

  void step() {
    final h = e.hero;
    if (_hold > 0 && --_hold == 0) e.releaseJump();
    if (e.away > 0) {
      e.move = 0;
    } else if (e.wraith.awake) {
      _finale();
    } else {
      final room = e.room;
      if (room != null) {
        _to(room.plinths[room.answer.index].x, room.plinths[0].y);
      } else {
        e.move = 1;
        if (_blocked() || !h.grounded && h.vy > 60 && _nothingBelow()) _jump();
      }
    }
    e.tick(_dt);
    e.fx.clear();
  }

  void _jump() {
    if (_hold > 0) return;
    e.pressJump();
    _hold = 24;
  }

  bool _open(double x) {
    final c = x ~/ kTile;
    for (var r = e.hero.y ~/ kTile; r < kRows; r++) {
      if (e.solidAt(c, r) || e.ledgeAt(c, r)) return false;
    }
    return !e.ledges.any(
      (l) => l.there && (l.x - x).abs() < l.w / 2 && l.y >= e.hero.y - 2,
    );
  }

  bool _nothingBelow() => _open(e.hero.x);

  bool _blocked() {
    final h = e.hero;
    if (!h.grounded) return false;
    final c = (h.x + 16) ~/ kTile;
    final r = (h.y - 1) ~/ kTile;
    if (e.solidAt(c, r) || e.spikeAt(c, r)) return true;
    if (_open(h.x + 12)) return true;
    return e.foes.any(
      (f) =>
          !f.gone &&
          f.x > h.x &&
          f.x - h.x < 34 &&
          f.y > h.y - 26 &&
          f.y < h.y + 4,
    );
  }

  /// Gets onto something at ([x], [y]) that can be passed from below.
  void _to(double x, double y) {
    final h = e.hero;
    final d = x - h.x;
    e.move = d.abs() < 3 ? 0 : d.sign;
    if (h.y <= y + 1 || d.abs() > 40) return;
    if (h.grounded || h.vy > 0 && h.y > y) _jump();
  }

  void _finale() {
    final w = e.wraith;
    if (w.undone >= 0) {
      e.move = 0;
      return;
    }
    final goal = e.lanterns.firstWhere((l) => l.turn == w.lit);
    final h = e.hero;
    if (goal.y > 180) {
      e.move = (goal.x - h.x).sign;
      return;
    }
    // One ledge at a time: the side tilt, then the shelf or the middle.
    final tilts = e.ledges.where((l) => l.kind == LedgeKind.tilt).toList()
      ..sort((a, b) => b.y.compareTo(a.y));
    final side = tilts
        .take(2)
        .reduce((a, b) => (a.x - goal.x).abs() <= (b.x - goal.x).abs() ? a : b);
    if (h.y > side.y + 12) {
      _to(side.x, side.y + side.slope * (h.x - side.x));
    } else if (goal.turn == 3 && h.y > tilts.last.y + 12) {
      _to(tilts.last.x, tilts.last.y);
    } else {
      _to(goal.x, goal.y);
    }
  }
}

/// Runs the bot until [done], failing after [limit] seconds.
void playUntil(CenturiesEngine e, bool Function() done, {double limit = 300}) {
  final bot = Bot(e);
  for (var t = 0.0; !done(); t += _dt) {
    if (t > limit) {
      fail('stuck at ${e.hero.x ~/ kTile}, ${e.hero.y} after $limit s');
    }
    bot.step();
  }
}

void main() {
  group('the map', () {
    test('every piece is fourteen even rows', () {
      for (final piece in kSections.expand((s) => s)) {
        expect(piece.length, kRows);
        expect(piece.map((r) => r.length).toSet().length, 1);
      }
    });

    test('holds 24 reachable pages, four claims and four last lanterns', () {
      final e = CenturiesEngine();
      expect(e.pages.length, 24);
      for (final p in e.pages) {
        expect(e.solidAt(p.x ~/ kTile, p.y ~/ kTile), isFalse);
      }
      expect(e.rooms.length, 4);
      for (final r in e.rooms) {
        expect(r.plinths.length, 4);
        expect(r.gateX, greaterThan(r.great.x));
      }
      final turns = [
        for (final l in e.lanterns)
          if (l.turn >= 0) l.turn,
      ]..sort();
      expect(turns, [0, 1, 2, 3]);
    });
  });

  test('every page can be reached', () {
    final all = CenturiesEngine().pages.length;
    final g = math.Random(3);
    bool grab(int n) {
      final e = CenturiesEngine();
      final page = e.pages[n];
      // Somewhere near it with ground underfoot, then keys at random.
      final x = page.x + (g.nextDouble() * 18 - 9) * kTile;
      final c = x ~/ kTile;
      var r = kRows - 1;
      if (!e.groundAt(c, r)) return false;
      while (e.groundAt(c, r - 1) && r > 1) {
        r--;
      }
      if (r < 6) return false;
      e.hero
        ..x = x
        ..y = r * kTile;
      for (var t = 0; t < 14; t++) {
        e.hero.safe = 9;
        if (g.nextDouble() < 0.7) e.move = (page.x - e.hero.x).sign;
        if (g.nextDouble() < 0.15) e.move = -e.move;
        g.nextDouble() < 0.7 ? e.pressJump() : e.releaseJump();
        for (var k = 0; k < 4 + g.nextInt(20); k++) {
          e.tick(_dt);
          if (page.taken) return true;
        }
        if (e.away > 0) return false;
      }
      return false;
    }

    for (var n = 0; n < all; n++) {
      var tries = 0;
      while (!grab(n)) {
        final p = CenturiesEngine().pages[n];
        expect(++tries, lessThan(1500), reason: 'page at ${p.x ~/ kTile}');
      }
    }
  });

  test('a visitor who just runs and jumps gets to the end', () {
    final e = CenturiesEngine();
    playUntil(e, () => e.won);
    expect(e.rooms.every((r) => r.solved), isTrue);
    expect(e.elapsed, lessThan(240));
    expect(e.found, greaterThan(5));
  });

  group('moving', () {
    double height(int hold) {
      final e = CenturiesEngine();
      final from = e.hero.y;
      var top = from;
      e.pressJump();
      for (var i = 0; i < 90; i++) {
        if (i == hold) e.releaseJump();
        e.tick(_dt);
        top = math.min(top, e.hero.y);
      }
      return from - top;
    }

    test('a longer press jumps higher, about three tiles and a half', () {
      expect(height(3), lessThan(height(30) * 0.6));
      expect(height(30), inInclusiveRange(52, 62));
    });

    test('jumping just after an edge still counts as the first jump', () {
      final e = CenturiesEngine();
      final gap = e.gaps.first.$1 * kTile;
      e.hero
        ..x = gap - 8
        ..y = 160;
      e.move = 1;
      while (e.hero.grounded || e.hero.x < gap + 6) {
        e.tick(_dt);
      }
      e.pressJump();
      e.tick(_dt);
      expect(e.hero.vy, lessThan(-200));
      expect(e.hero.canAirJump, isTrue);
    });

    test('one extra jump and one dash in the air, no more', () {
      final e = CenturiesEngine();
      void press() {
        e.pressJump();
        for (var i = 0; i < 8; i++) {
          e.tick(_dt);
        }
      }

      press();
      press();
      expect(e.hero.canAirJump, isFalse);
      final vy = e.hero.vy;
      press();
      expect(e.hero.vy, greaterThan(vy));
      e.pressDash();
      expect(e.hero.dashing, greaterThan(0));
      expect(e.hero.canDash, isFalse);
    });
  });

  group('claims', () {
    test('a wrong answer costs nothing; the right one opens the gate', () {
      final e = CenturiesEngine();
      final room = e.rooms[1];
      void stand(int k) {
        e.hero
          ..x = room.plinths[k].x
          ..y = room.plinths[k].y - 10
          ..grounded = false;
        for (var i = 0; i < 30; i++) {
          e.tick(_dt);
        }
      }

      for (final wrong in Label.values.where((l) => l != room.answer)) {
        stand(wrong.index);
        expect(room.solved, isFalse);
        expect(room.wrong, wrong.index);
      }
      expect(e.hits, 0);
      expect(e.health, CenturiesEngine.hearts);
      final c = room.gateX ~/ kTile;
      expect(e.solidAt(c, 11), isTrue);
      stand(room.answer.index);
      expect(room.solved, isTrue);
      expect(room.great.lit, isTrue);
      for (var i = 0; i < 90; i++) {
        e.tick(_dt);
      }
      expect(e.solidAt(c, 11), isFalse);
    });
  });

  group('losing', () {
    test('out of hearts: back at the last lantern, whole, pages kept', () {
      final e = CenturiesEngine();
      playUntil(e, () => e.found >= 2 && e.hero.grounded);
      e.release();
      final lit = e.back;
      final kept = e.found;
      final spike = [
        for (var c = 0; c < e.cols; c++)
          if (e.spikeAt(c, 11)) c,
      ].first;
      var fell = false;
      for (var i = 0; i < 4000 && !fell; i++) {
        if (e.away <= 0) {
          e.hero
            ..x = (spike + 0.5) * kTile
            ..y = 12 * kTile - 1;
        }
        e.tick(_dt);
        fell = e.fx.any((f) => f.kind == FxKind.faint);
        e.fx.clear();
      }
      expect(fell, isTrue);
      expect(e.hits, 5);
      expect(e.health, CenturiesEngine.hearts);
      for (var i = 0; i < 60; i++) {
        e.tick(_dt);
      }
      expect(e.away, lessThanOrEqualTo(0));
      expect(e.hero.x, closeTo(lit.$1, 3));
      expect(e.found, greaterThanOrEqualTo(kept));
      // And the game can still be won from there.
      playUntil(e, () => e.won);
    });

    test('a fall goes back to the lantern without costing a heart', () {
      final e = CenturiesEngine();
      e.hero
        ..x = (e.gaps.first.$1 + 1) * kTile
        ..y = 230;
      for (var i = 0; i < 90; i++) {
        e.tick(_dt);
      }
      expect(e.hits, 0);
      expect(e.health, CenturiesEngine.hearts);
      expect(e.hero.x, closeTo(e.back.$1, 1));
    });

    test('the Wraith keeps its lit lanterns when the archivist faints', () {
      final e = CenturiesEngine();
      playUntil(e, () => e.wraith.lit == 2);
      e.health = 1;
      e.hero.safe = 0;
      e.release();
      e.wraith.clocks.add(Clock(e.hero.x, e.hero.y - 8, 0, 0));
      e.tick(_dt);
      expect(e.health, CenturiesEngine.hearts);
      expect(e.wraith.lit, 2);
      playUntil(e, () => e.won);
    });
  });

  group('the widget', () {
    setUp(() => StageShaders.enabled = false);
    tearDown(() => StageShaders.enabled = true);

    /// Puts the game up with the keyboard on it.
    Future<void Function(bool)> open(
      WidgetTester tester,
      CenturiesEngine engine, {
      Size size = const Size(1440, 900),
      AppLanguage language = AppLanguage.en,
      double text = 1,
      bool still = false,
      ValueChanged<RealmStats>? onDone,
      VoidCallback? onPause,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final node = FocusNode();
      addTearDown(node.dispose);
      final paused = ValueNotifier(false);
      addTearDown(paused.dispose);
      await tester.pumpWidget(
        AppTheme(
          controller: ThemeController(),
          child: AppLocale(
            controller: LocaleController(language: language),
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(text),
                  disableAnimations: still,
                ),
                child: child!,
              ),
              home: Material(
                child: ValueListenableBuilder(
                  valueListenable: paused,
                  builder: (context, held, _) => CenturiesPlatformer(
                    engine: engine,
                    focusNode: node,
                    paused: held,
                    onDone: onDone ?? (_) {},
                    onPause: onPause ?? () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      return (v) => paused.value = v;
    }

    Future<void> run(WidgetTester tester, double seconds) async {
      for (var t = 0.0; t < seconds; t += 0.02) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    for (final language in AppLanguage.values) {
      for (final (size, text) in const [
        (Size(1440, 900), 1.0),
        (Size(1024, 640), 1.25),
      ]) {
        testWidgets('plays with keys at $size in $language', (tester) async {
          final s = Strings(language);
          final e = CenturiesEngine();
          var asked = 0;
          final pause = await open(
            tester,
            e,
            size: size,
            language: language,
            text: text,
            onPause: () => asked++,
          );
          expect(find.text(s.cpGoal), findsOneWidget);

          final from = e.hero.x;
          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
          await run(tester, 0.6);
          expect(e.hero.x, greaterThan(from + 30));
          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          await run(tester, 0.1);
          expect(e.hero.vy, lessThan(0));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          expect(e.hero.dashing, greaterThan(0));
          await run(tester, 0.4);
          expect(find.text(s.cpGoal), findsNothing);

          // A pause holds everything, and lets go of the keys.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          expect(asked, 1);
          pause(true);
          await tester.pump();
          final (x, y, time) = (e.hero.x, e.hero.y, e.time);
          await run(tester, 0.5);
          expect((e.hero.x, e.hero.y, e.time), (x, y, time));
          expect(e.move, 0);
          pause(false);
          await run(tester, 0.2);
          expect(e.time, greaterThan(time));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);

          // Every claim, answered wrong then right.
          for (final r in e.rooms) {
            for (final k in [(r.answer.index + 1) % 4, r.answer.index]) {
              e.hero
                ..x = r.plinths[k].x
                ..y = r.plinths[k].y - 6
                ..grounded = false;
              await run(tester, 0.5);
              expect(find.text(s.cpClaims[r.section].claim), findsOneWidget);
            }
            expect(find.text(s.cpClaims[r.section].why), findsOneWidget);
          }
          e.hero
            ..x = (e.starts[4] + 8) * kTile
            ..y = 190;
          await run(tester, 1);
          expect(find.text(s.bossName(World.centuries)), findsOneWidget);
          expect(find.text(s.cpWraithHint), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    test('the camera keeps the archivist in sight at the way in', () {
      final e = CenturiesEngine();
      final scene = CenturiesScene(e);
      void stand(double column) {
        e.hero
          ..x = (e.starts[4] + column) * kTile
          ..y = 192;
        for (var i = 0; i < 120; i++) {
          e.tick(_dt);
          scene.update(_dt);
        }
      }

      stand(8);
      expect(e.wraith.awake, isTrue);
      stand(1.5);
      expect(e.hero.x - scene.camX, greaterThan(20));
    });

    testWidgets('tells the host once, a moment after the win', (tester) async {
      final e = CenturiesEngine();
      playUntil(e, () => e.wraith.lit == 3);
      final told = <RealmStats>[];
      await open(tester, e, still: true, onDone: told.add);
      final last = e.lanterns.firstWhere((l) => l.turn == 3);
      e.hero
        ..x = last.x
        ..y = last.y;
      await run(tester, 3);
      expect(told, isEmpty);
      await run(tester, 4);
      expect(told.length, 1);
      expect(told.single.score, e.found);
      expect(told.single.hits, e.hits);
      expect(tester.takeException(), isNull);
    });
  });
}
