import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/game/game_state.dart';
import 'package:portfolio/main.dart';
import 'package:portfolio/pages/world_alef.dart';
import 'package:portfolio/pages/world_centuries.dart';

GameState _game(WidgetTester tester) =>
    GameScope.read(tester.element(find.byType(Scaffold).first));

/// Starts the app and, given a project's name, opens its window over the game.
Future<void> _start(WidgetTester tester, [String? project]) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MyApp());
  await tester.pump();
  if (project != null) {
    await tester.tap(find.byTooltip(project));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
}

void main() {
  testWidgets('dispatch: clearing every warning opens the season', (
    tester,
  ) async {
    await _start(tester, 'Synapse OS');
    expect(find.text('⚠ 3 warnings'), findsOneWidget);
    expect(
      find.text('⚠ Léa is already on another departure'),
      findsNWidgets(2),
    );
    expect(find.text('⚠ No lead guide'), findsOneWidget);

    // Kayak: Léa → Marc removes the double booking.
    await _tapVisible(tester, find.byKey(const ValueKey('dispatch-1')));
    expect(find.text('⚠ 1 warning'), findsOneWidget);
    expect(_game(tester).unlocked, isNot(contains(Achievement.dispatcher)));

    // Food tour: nobody → Léa (no overlap with the morning).
    await _tapVisible(tester, find.byKey(const ValueKey('dispatch-2')));
    expect(find.text('★ SEASON READY!'), findsOneWidget);
    expect(_game(tester).unlocked, contains(Achievement.dispatcher));
  });

  testWidgets('dispatch: the later days open and can be solved', (
    tester,
  ) async {
    await _start(tester, 'Synapse OS');
    Future<void> set(int i, int taps) async {
      for (var k = 0; k < taps; k++) {
        await _tapVisible(tester, find.byKey(ValueKey('dispatch-$i')));
      }
    }

    await set(1, 1);
    await set(2, 1);
    await _tapVisible(tester, find.byKey(const ValueKey('dispatch-next')));
    expect(find.text('DAY 2/3'), findsOneWidget);
    expect(find.text('★ SEASON READY!'), findsNothing);
    // Marc, Amira, Léa, Marc, Amira covers day two.
    await set(1, 1);
    await set(2, 3);
    await set(3, 2);
    expect(find.text('★ SEASON READY!'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const ValueKey('dispatch-next')));
    expect(find.text('DAY 3/3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('put in order: only the oldest era left is accepted', (
    tester,
  ) async {
    await _start(tester, 'Shared Centuries');
    await _tapVisible(tester, find.byKey(const ValueKey('time-order')));
    final eras = [
      for (var i = 0; i < 8; i++)
        if (find.byKey(ValueKey('era-card-$i')).evaluate().isNotEmpty) i,
    ];
    expect(eras, hasLength(EraOrder.count));

    await _tapVisible(tester, find.byKey(ValueKey('era-card-${eras.last}')));
    expect(find.textContaining('Not yet'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    for (final e in eras) {
      await _tapVisible(tester, find.byKey(ValueKey('era-card-$e')));
    }
    expect(find.text('★ TIMELINE RESTORED!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('time warp: seeing all eight eras unlocks the achievement', (
    tester,
  ) async {
    await _start(tester, 'Shared Centuries');
    final next = find.bySemanticsLabel('Next era');
    for (var i = 0; i < 7; i++) {
      await _tapVisible(tester, next);
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('8/8 ERAS SEEN'), findsOneWidget);
    expect(find.text('From 2000 to today'), findsOneWidget);
    expect(_game(tester).unlocked, contains(Achievement.timeTraveler));
  });

  testWidgets('road trip: tapping GAS drives coast to coast', (tester) async {
    await _start(tester, 'Across Canada');
    final gas = find.byKey(const ValueKey('gas'));
    await tester.ensureVisible(gas);
    await tester.pump();
    expect(find.text('NOW IN: British Columbia'), findsOneWidget);
    for (
      var i = 0;
      i < 45 && !_game(tester).unlocked.contains(Achievement.coastToCoast);
      i++
    ) {
      await tester.tap(gas);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('ARRIVED! 10/10 STAMPS'), findsOneWidget);
    expect(find.text('7821 KM'), findsOneWidget);
    expect(_game(tester).unlocked, contains(Achievement.coastToCoast));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('road trip: holding the right arrow drives', (tester) async {
    await _start(tester, 'Across Canada');
    final gas = find.byKey(const ValueKey('gas'));
    await _tapVisible(tester, gas); // focuses the game
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('NOW IN: British Columbia'), findsNothing);
  });

  testWidgets('letter battle: right answers defeat the Shade', (tester) async {
    await _start(tester, 'Alef Delve');
    for (
      var i = 0;
      i < 6 && find.text('SHADE DEFEATED!').evaluate().isEmpty;
      i++
    ) {
      await _tapVisible(tester, find.byKey(const ValueKey('option-correct')));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('SHADE DEFEATED!'), findsOneWidget);
    expect(_game(tester).unlocked, contains(Achievement.scribe));
    await _tapVisible(tester, find.text('FIGHT AGAIN'));
    expect(find.text('Which letter is this?'), findsWidgets);
  });

  testWidgets('letter battle: three wrong answers lose and name the letter', (
    tester,
  ) async {
    await _start(tester, 'Alef Delve');
    for (var i = 0; i < 3; i++) {
      final wrong = find.byWidgetPredicate((w) {
        final key = w.key;
        return key is ValueKey<String> &&
            key.value.startsWith('option-') &&
            key.value != 'option-correct';
      });
      await _tapVisible(tester, wrong.first);
      expect(find.textContaining('Missed: it was'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('THE SHADE WINS…'), findsOneWidget);
  });

  test('every letter has a distinct glyph and names', () {
    expect(kLetters.map((l) => l.glyph).toSet(), hasLength(kLetters.length));
    expect(kLetters.map((l) => l.en).toSet(), hasLength(kLetters.length));
  });

  testWidgets('the secret code unlocks its achievement', (tester) async {
    await _start(tester);
    for (final key in [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.keyB,
      LogicalKeyboardKey.keyA,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump();
    expect(_game(tester).unlocked, contains(Achievement.secretCode));
    expect(find.text('Old school'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('opening all four projects unlocks World tour', (tester) async {
    await _start(tester);
    for (final name in [
      'Synapse OS',
      'Shared Centuries',
      'Across Canada',
      'Alef Delve',
    ]) {
      await tester.tap(find.byTooltip(name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byTooltip('Close').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(_game(tester).visited, hasLength(4));
    expect(_game(tester).unlocked, contains(Achievement.explorer));
    await tester.pump(const Duration(seconds: 4));
  });
}
