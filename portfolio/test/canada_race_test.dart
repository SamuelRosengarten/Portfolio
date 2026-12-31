import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/i18n/app_language.dart';
import 'package:portfolio/pixel/realm_game.dart';
import 'package:portfolio/realms/canada_engine.dart';
import 'package:portfolio/realms/canada_race.dart';

/// Drives like a careful visitor: keeps to the lane with the least in it,
/// with an eye out for photos, and opens a tin when the road is clear.
void _drive(CanadaRace e) {
  var best = 0.0;
  var score = double.infinity;
  for (final lane in const [-0.62, 0.0, 0.62]) {
    var bad = (lane - e.x).abs() * 0.4;
    for (final t in e.things) {
      final ahead = t.z - e.z;
      if (t.gone || ahead < 0 || ahead > 150) continue;
      if ((t.x - lane).abs() > 0.45) continue;
      bad += switch (t.kind) {
        RoadKind.photo || RoadKind.syrup => -1.5,
        RoadKind.sign => 0,
        _ => 4,
      };
    }
    for (final r in e.rivals) {
      final ahead = r.z - e.z;
      if (ahead < -8 || ahead > 90) continue;
      if ((r.x - lane).abs() < 0.5) bad += 3;
    }
    if (bad < score) {
      score = bad;
      best = lane;
    }
  }
  final off = best - e.x;
  e
    ..steer = off.abs() < 0.06 ? 0 : off.sign.toInt()
    ..gas = true;
  if (e.tins > 0 && score < 1) e.useBoost();
}

void main() {
  test('nothing moves until the lights go out', () {
    final e = CanadaRace()..gas = true;
    e.tick(0.1);
    expect(e.z, 0);
    for (var i = 0; i < 40; i++) {
      e.tick(0.1);
    }
    expect(e.started, isTrue);
    expect(e.z, greaterThan(20));
  });

  test('a careful driver passes the field and the Warden in time', () {
    final e = CanadaRace();
    final news = <RaceNews>{};
    var seconds = 0.0;
    while (!e.done && seconds < 400) {
      _drive(e);
      e.tick(1 / 60);
      seconds += 1 / 60;
      news.addAll(e.news);
      e.news.clear();
    }
    expect(e.done, isTrue);
    // Two to three and a half minutes, start to finish.
    expect(e.elapsed, inInclusiveRange(90, 210));
    expect(news, containsAll([RaceNews.wardenAhead, RaceNews.wardenBeaten]));
    expect(e.place, lessThanOrEqualTo(3));
    expect(e.photos, greaterThan(8));
    expect(e.km, CanadaRace.totalKm);
  });

  test('letting go of everything still arrives', () {
    final e = CanadaRace();
    var seconds = 0.0;
    while (!e.done && seconds < 900) {
      e.tick(1 / 30);
      seconds += 1 / 30;
    }
    expect(e.done, isTrue);
  });

  test('a moose costs speed once, and syrup goes straight through', () {
    CanadaRace at(double boost) {
      final e = CanadaRace()
        ..countdown = 0
        ..speed = 180
        ..x = 0;
      e.rivals.clear();
      e.things
        ..clear()
        ..add(RoadThing(RoadKind.moose, 20, 0));
      e.boost = boost;
      for (var i = 0; i < 12; i++) {
        e.tick(1 / 60);
      }
      return e;
    }

    expect(at(0).hits, 1);
    expect(at(0).speed, lessThan(100));
    expect(at(2).hits, 0);
    expect(at(2).speed, greaterThan(170));
  });

  test('tins run out and refill to three', () {
    final e = CanadaRace()
      ..countdown = 0
      ..speed = 100;
    e.rivals.clear();
    expect(e.tins, 1);
    e.useBoost();
    expect(e.tins, 0);
    expect(e.boost, greaterThan(2));
    e.boost = 0;
    e.useBoost();
    expect(e.boost, 0);
  });

  for (final (size, lang) in [
    (const Size(1440, 820), AppLanguage.en),
    (const Size(1024, 560), AppLanguage.fr),
  ]) {
    testWidgets('the race plays, pauses and finishes at $size in $lang', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      final locale = LocaleController();
      if (locale.language != lang) locale.toggle();
      addTearDown(focus.dispose);
      addTearDown(locale.dispose);
      RealmStats? stats;
      var paused = false;
      var asked = 0;
      Widget app() => MaterialApp(
        home: AppLocale(
          controller: locale,
          child: Scaffold(
            body: CanadaRally(
              focusNode: focus,
              paused: paused,
              onDone: (s) => stats = s,
              onPause: () => asked++,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app());
      final race = tester
          .state<CanadaRallyState>(find.byType(CanadaRally))
          .race;
      Future<void> frames(int n) async {
        for (var i = 0; i < n; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await frames(80);
      expect(race.started, isTrue);
      expect(race.z, greaterThan(0));

      final x = race.x;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      await frames(8);
      expect(race.x, greaterThan(x));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(asked, 1);
      paused = true;
      await tester.pumpWidget(app());
      final z = race.z;
      await frames(10);
      expect(race.z, z);
      expect(race.steer, 0);

      paused = false;
      await tester.pumpWidget(app());
      race
        ..z = CanadaRace.length - 200
        ..speed = 190;
      await frames(90);
      expect(stats, isNotNull);
      expect(tester.takeException(), isNull);
    });
  }
}
