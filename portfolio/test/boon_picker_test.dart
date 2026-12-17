import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/boon_picker.dart';
import 'package:portfolio/dungeon/dungeon_engine.dart';
import 'package:portfolio/i18n/app_language.dart';
import 'package:portfolio/i18n/strings.dart';
import 'package:portfolio/theme/theme_controller.dart';

void main() {
  for (final language in AppLanguage.values) {
    testWidgets('three boons fit a 1280×720 window and a click picks one '
        '($language)', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final s = Strings(language);
      Boon? picked;
      const choices = [Boon.vitality, Boon.keenEdge, Boon.bloodthirst];
      await tester.pumpWidget(
        AppTheme(
          controller: ThemeController(),
          child: AppLocale(
            controller: LocaleController(language: language),
            child: MaterialApp(
              home: Scaffold(
                body: BoonPicker(
                  choices: choices,
                  stacks: (b) => b == Boon.keenEdge ? 1 : 0,
                  onPick: (b) => picked = b,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);
      for (final b in choices) {
        expect(find.text(s.boonName(b)), findsOneWidget);
        expect(find.text(s.boonText(b)), findsOneWidget);
        final r = tester.getRect(find.text(s.boonText(b)));
        expect(r.bottom, lessThanOrEqualTo(720));
      }
      expect(find.text(s.boonRank(2).toUpperCase()), findsOneWidget);
      await tester.tap(find.text(s.boonName(Boon.keenEdge)));
      expect(picked, Boon.keenEdge);
    });
  }
}
