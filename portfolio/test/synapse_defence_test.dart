import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/i18n/app_language.dart';
import 'package:portfolio/i18n/strings.dart';
import 'package:portfolio/i18n/synapse_defence_strings.dart';
import 'package:portfolio/pixel/pixel_stage.dart';
import 'package:portfolio/pixel/realm_game.dart';
import 'package:portfolio/realms/synapse_defence.dart';
import 'package:portfolio/realms/synapse_engine.dart';
import 'package:portfolio/theme/theme_controller.dart';

/// Plays on, letting [shop] spend coins four times a second and calling each
/// wave [rest] seconds after the last. Stops at the win, or at twelve
/// minutes.
void _play(
  SynapseEngine e,
  void Function(SynapseEngine e) shop, {
  double rest = 6,
}) {
  for (var i = 0; i < 60 * 720 && !e.done; i++) {
    if (i % 15 == 0) {
      shop(e);
      if (e.phase == Phase.ready && e.phaseTime >= rest) e.startWave();
    }
    e.tick(1 / 60);
    e.fx.clear();
  }
}

/// Posts a mixed team where the trace doubles back, then trains it.
void _sensible(SynapseEngine e) {
  const plan = [
    (0, GuideKind.lea),
    (3, GuideKind.lea),
    (5, GuideKind.amira),
    (6, GuideKind.marc),
    (2, GuideKind.marc),
    (7, GuideKind.lea),
  ];
  for (final (pad, kind) in plan) {
    if (e.guides[pad] == null) {
      e.post(pad, kind);
      return;
    }
  }
  for (final (pad, _) in plan) {
    if (e.upgrade(pad)) return;
  }
}

/// Starts from poor pads, takes the guides in turn, and is slow to spend.
void _clumsy(SynapseEngine e) {
  if (e.coins < 110 && e.hasGuides) return;
  const pads = [8, 1, 4, 9, 7, 0, 2];
  for (var i = 0; i < pads.length; i++) {
    if (e.guides[pads[i]] == null) {
      e.post(pads[i], GuideKind.values[i % 3]);
      return;
    }
  }
  e.upgrade(pads[e.stopped % pads.length]);
}

/// Only ever Léa, in the first free pad, and never trains anyone.
void _lazy(SynapseEngine e) {
  final pad = e.guides.indexOf(null);
  if (pad >= 0) e.post(pad, GuideKind.lea);
}

void main() {
  group('engine', () {
    test('a sensible team wins in about three minutes, boss and all', () {
      final e = SynapseEngine();
      var far = 0.0;
      var parted = false;
      _play(e, (e) {
        _sensible(e);
        final boss = e.boss;
        if (boss == null) return;
        if (boss.along > far) far = boss.along;
        parted = parted || boss.halves == 2;
      });
      expect(e.done, isTrue);
      expect(e.elapsed, inInclusiveRange(150, 300));
      expect(e.heartsLost, lessThan(8));
      expect(parted, isTrue);
      expect(far, greaterThan(250), reason: 'the boss should be seen');
    });

    test('a clumsy player still gets there', () {
      final e = SynapseEngine();
      _play(e, _clumsy, rest: 10);
      expect(e.done, isTrue);
      expect(e.elapsed, lessThan(420));
    });

    test('so does one who never trains anybody', () {
      final e = SynapseEngine();
      _play(e, _lazy);
      expect(e.done, isTrue);
      expect(e.heartsLost, lessThanOrEqualTo(kHearts * 2));
    });

    test('losing keeps the guides, adds coins and restarts the wave', () {
      final e = SynapseEngine()
        ..post(9, GuideKind.marc)
        ..hearts = 1
        ..startWave();
      // Released during the wave, there is nobody to stop them.
      e
        ..sell(9)
        ..post(4, GuideKind.lea)
        ..guides[4]!.wait = 999;
      for (var i = 0; i < 60 * 60 && e.phase == Phase.wave; i++) {
        e.tick(1 / 60);
      }
      expect(e.phase, Phase.lost);
      expect(e.foes, isEmpty);
      final coins = e.coins;
      for (var i = 0; i < 60 * 3; i++) {
        e.tick(1 / 60);
      }
      expect(e.phase, Phase.ready);
      expect(e.wave, 0);
      expect(e.hearts, kHearts);
      expect(e.coins, greaterThan(coins));
      expect(e.guides[4], isNotNull);
      expect(e.heartsLost, 1);
      _play(e, _sensible);
      expect(e.done, isTrue);
    });

    test('a stopped duplicate leaves two copies, and copies leave none', () {
      final e = SynapseEngine()
        ..post(0, GuideKind.lea)
        ..startWave();
      while (e.stopped == 0) {
        e.tick(1 / 60);
      }
      expect(e.foes.where((f) => f.kind == FoeKind.copy), hasLength(2));
      final left = e.left;
      while (e.stopped == 1) {
        e.tick(1 / 60);
      }
      expect(e.left, left - 1);
    });

    test('Amira slows what her light is on', () {
      final e = SynapseEngine()
        ..post(0, GuideKind.amira)
        ..startWave();
      while (e.foes.every((f) => f.slow == 1)) {
        e.tick(1 / 60);
      }
      expect(e.foes.first.slow, lessThan(1));
      expect(e.guides[0]!.beams, isNotEmpty);
    });

    test('coins: posting, training, releasing and calling early', () {
      final e = SynapseEngine();
      expect(e.startWave(), isFalse, reason: 'nobody is posted');
      expect(e.post(0, GuideKind.lea), isTrue);
      expect(e.post(0, GuideKind.lea), isFalse, reason: 'taken');
      expect(e.coins, kStartCoins - 50);
      expect(e.upgrade(0), isTrue);
      expect(e.upgrade(0), isFalse, reason: 'too dear');
      e.sell(0);
      expect(e.guides[0], isNull);
      expect(e.coins, kStartCoins - 95 + 71);
      expect(e.earlyBonus, 0, reason: 'the first wave waits for free');
      e
        ..wave = 1
        ..phaseTime = 0;
      expect(e.earlyBonus, SynapseEngine.earlyMost);
      e.phaseTime = SynapseEngine.earlyFor;
      expect(e.earlyBonus, 0);
    });

    test('changing your mind never leaves you without a guide', () {
      final e = SynapseEngine();
      for (var i = 0; i < 12; i++) {
        for (final k in GuideKind.values.reversed) {
          if (e.post(0, k)) e.sell(0);
        }
      }
      expect(e.post(0, GuideKind.lea), isTrue);
      expect(e.canStart, isTrue);
    });

    test('the win is celebrated for as long at twice the speed', () {
      final e = SynapseEngine()
        ..speed = 2
        ..phase = Phase.won;
      for (var i = 0; i < 80; i++) {
        e.tick(1 / 60);
      }
      expect(e.done, isFalse);
      for (var i = 0; i < 15; i++) {
        e.tick(1 / 60);
      }
      expect(e.done, isTrue);
    });

    test('at twice the speed the same game is over in half the time', () {
      final slow = SynapseEngine()
        ..post(0, GuideKind.lea)
        ..startWave();
      final fast = SynapseEngine()
        ..post(0, GuideKind.lea)
        ..speed = 2
        ..startWave();
      for (var i = 0; i < 600; i++) {
        slow.tick(1 / 60);
        if (i.isEven) fast.tick(1 / 60);
      }
      expect(fast.phaseTime, closeTo(slow.phaseTime, 0.05));
      expect(fast.elapsed, closeTo(slow.elapsed / 2, 0.05));
    });

    test('the arrows reach every pad', () {
      final seen = {0};
      final next = [0];
      while (next.isNotEmpty) {
        final at = next.removeLast();
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final to = Board.step(at, dx, dy);
          if (seen.add(to)) next.add(to);
        }
      }
      expect(seen, hasLength(Board.pads.length));
    });
  });

  group('game', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      StageShaders.enabled = false;
      await PixelAtlas.load('synapse');
      await PixelAtlas.load('dungeon');
    });
    tearDownAll(() => StageShaders.enabled = true);

    late FocusNode node;
    late List<RealmStats> done;
    late int pauses;
    late SynapseEngine game;

    Future<void> show(
      WidgetTester tester, {
      Size size = const Size(1440, 900),
      AppLanguage lang = AppLanguage.en,
      bool paused = false,
      bool dark = true,
      double text = 1,
      bool still = false,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppTheme(
          controller: ThemeController(isDark: dark),
          child: AppLocale(
            controller: LocaleController(language: lang),
            child: MaterialApp(
              home: Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(text),
                    disableAnimations: still,
                  ),
                  child: SynapseDefence(
                    focusNode: node,
                    paused: paused,
                    onDone: done.add,
                    onPause: () => pauses++,
                    engine: game,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
    }

    Future<void> run(WidgetTester tester, double seconds) async {
      for (var i = 0; i < seconds * 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
      await tester.sendKeyEvent(k);
      await tester.pump(const Duration(milliseconds: 20));
    }

    setUp(() {
      node = FocusNode();
      addTearDown(node.dispose);
      done = [];
      pauses = 0;
      game = SynapseEngine();
    });

    /// Where a point of the board is in the window.
    Offset onScreen(Offset board, Size size) {
      final fit = StageFit(
        size,
        1,
        rows: kSynapseRows,
        columns: kSynapseColumns,
      );
      return (board + SynapseScene.originOf(fit.width, fit.height)) * fit.pixel;
    }

    for (final size in const [Size(1440, 900), Size(1024, 640)]) {
      for (final lang in AppLanguage.values) {
        final name = '${size.width.toInt()}x${size.height.toInt()} $lang';

        testWidgets('with the keyboard at $name', (tester) async {
          final s = Strings(lang);
          await show(tester, size: size, lang: lang);
          expect(find.text(s.defGoal), findsOneWidget);
          expect(find.text(s.defPostFirst), findsOneWidget);
          await key(tester, LogicalKeyboardKey.space);
          expect(game.phase, Phase.ready);

          await key(tester, LogicalKeyboardKey.arrowRight);
          expect(find.text('Amira'), findsOneWidget);
          await key(tester, LogicalKeyboardKey.digit1);
          expect(game.guides[0]!.kind, GuideKind.lea);
          expect(find.text(s.defGoal), findsNothing);
          await key(tester, LogicalKeyboardKey.enter);
          expect(find.text(s.defUpgrade), findsOneWidget);
          await key(tester, LogicalKeyboardKey.keyU);
          expect(game.guides[0]!.level, 1);
          await key(tester, LogicalKeyboardKey.keyF);
          expect(game.speed, 2);
          await key(tester, LogicalKeyboardKey.space);
          expect(game.phase, Phase.wave);
          await run(tester, 2);
          expect(find.text(s.defNews(FoeKind.duplicate)!), findsOneWidget);
          await run(tester, 6);
          await key(tester, LogicalKeyboardKey.keyX);
          expect(game.guides[0], isNull);
          await key(tester, LogicalKeyboardKey.escape);
          expect(pauses, 1);
          expect(tester.takeException(), isNull);
        });

        testWidgets('with the mouse at $name', (tester) async {
          await show(tester, size: size, lang: lang);
          for (var i = 0; i < Board.pads.length; i++) {
            game.coins = 500;
            await tester.tapAt(onScreen(Board.pads[i], size));
            await tester.pump(const Duration(milliseconds: 50));
            final kind = GuideKind.values[i % 3];
            await tester.tap(find.byKey(ValueKey('defence-post-${kind.name}')));
            await tester.pump(const Duration(milliseconds: 50));
            expect(game.guides[i]?.kind, kind, reason: 'pad $i');
          }
          await tester.tapAt(onScreen(Board.pads[3], size));
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(find.byKey(const ValueKey('defence-upgrade')));
          await tester.pump(const Duration(milliseconds: 50));
          expect(game.guides[3]!.level, 1);
          await tester.tap(find.byKey(const ValueKey('defence-sell')));
          await tester.pump(const Duration(milliseconds: 50));
          expect(game.guides[3], isNull);
          await tester.tap(find.byKey(const ValueKey('defence-speed')));
          await tester.tap(find.byKey(const ValueKey('defence-start')));
          await tester.pump(const Duration(milliseconds: 50));
          expect(game.phase, Phase.wave);
          expect(game.speed, 2);
          await run(tester, 3);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('every wave fits a small window with large French text', (
      tester,
    ) async {
      for (final dark in const [true, false]) {
        game = SynapseEngine();
        // Another key, so the second round gets its own state.
        await tester.pumpWidget(const SizedBox());
        await show(
          tester,
          size: const Size(1024, 640),
          lang: AppLanguage.fr,
          text: 1.25,
          dark: dark,
        );
        game.coins = 5000;
        for (var i = 0; i < Board.pads.length; i++) {
          await tester.tapAt(onScreen(Board.pads[i], const Size(1024, 640)));
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull, reason: 'menu $i');
          game.post(i, GuideKind.values[i % 3]);
        }
        game
          ..wave = 4
          ..startWave();
        while (game.boss == null) {
          await run(tester, 0.5);
        }
        expect(find.text('Le Double-Réservation'), findsOneWidget);
        game.hearts = 0;
        game.boss!.along = 9999;
        await run(tester, 0.5);
        expect(game.phase, Phase.lost);
        expect(tester.takeException(), isNull);
        await run(tester, 3);
        expect(game.phase, Phase.ready);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('pausing freezes the wave and lets no key through', (
      tester,
    ) async {
      game
        ..post(0, GuideKind.lea)
        ..startWave();
      await show(tester);
      await run(tester, 2);
      final at = game.phaseTime;
      expect(at, greaterThan(1.5));
      await show(tester, paused: true);
      await run(tester, 1);
      await key(tester, LogicalKeyboardKey.keyF);
      await key(tester, LogicalKeyboardKey.escape);
      expect(pauses, 0, reason: 'Escape is the menu\'s now');
      expect(game.phaseTime, at);
      expect(game.speed, 1);
      final held = game.phaseTime;
      await show(tester);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.phaseTime - held, lessThan(0.2), reason: 'no leap after');
    });

    testWidgets('winning is reported once', (tester) async {
      _play(game, (e) {
        _sensible(e);
        if (e.boss != null) e.boss!.hp = 1;
      });
      game
        ..phase = Phase.won
        ..phaseTime = 0;
      await show(tester, still: true);
      await run(tester, 1);
      expect(done, isEmpty);
      expect(find.text('SEASON SAVED'), findsOneWidget);
      await run(tester, 3);
      expect(done, hasLength(1));
      expect(done.single.score, game.stopped);
      expect(done.single.hits, game.heartsLost);
      expect(tester.takeException(), isNull);
    });
  });
}
