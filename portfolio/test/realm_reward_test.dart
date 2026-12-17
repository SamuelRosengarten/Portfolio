import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/realm_reward_card.dart';
import 'package:portfolio/i18n/app_language.dart';
import 'package:portfolio/i18n/strings.dart';
import 'package:portfolio/theme/palette.dart';
import 'package:portfolio/theme/theme_controller.dart';

void main() {
  Future<({int view, int leave})> pump(
    WidgetTester tester, {
    required World world,
    required AppLanguage language,
    required Size size,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var view = 0;
    var leave = 0;
    await tester.pumpWidget(
      AppTheme(
        controller: ThemeController(),
        child: AppLocale(
          controller: LocaleController(language: language),
          child: MaterialApp(
            home: Scaffold(
              body: RealmRewardCard(
                world: world,
                elapsed: 142.6,
                kills: 31,
                hits: 4,
                unlockedNext: world.index + 1 < World.values.length
                    ? World.values[world.index + 1]
                    : null,
                onViewProject: () => view++,
                onReturnHub: () => leave++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    return (view: view, leave: leave);
  }

  for (final language in AppLanguage.values) {
    for (final size in const [
      Size(1440, 900),
      Size(1280, 720),
      Size(820, 1000),
    ]) {
      testWidgets(
        'every relic card fits on screen ($language, ${size.width.toInt()}×'
        '${size.height.toInt()})',
        (tester) async {
          final s = Strings(language);
          for (final w in World.values) {
            await pump(tester, world: w, language: language, size: size);
            expect(tester.takeException(), isNull);
            expect(find.text(s.relicName(w)), findsOneWidget);
            expect(find.text(s.relicFlavour(w)), findsOneWidget);
            for (final line in s.worldLoot(w)) {
              expect(find.text(line), findsOneWidget);
            }
            // The main button is reachable without scrolling.
            final button = tester.getRect(find.text(s.viewProject));
            expect(button.bottom, lessThanOrEqualTo(size.height));
          }
        },
      );
    }
  }

  testWidgets('the buttons open the project or go back', (tester) async {
    final s = Strings(AppLanguage.en);
    var view = 0;
    var leave = 0;
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppTheme(
        controller: ThemeController(),
        child: AppLocale(
          controller: LocaleController(),
          child: MaterialApp(
            home: Scaffold(
              body: RealmRewardCard(
                world: World.synapse,
                elapsed: 60,
                kills: 10,
                hits: 0,
                onViewProject: () => view++,
                onReturnHub: () => leave++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.tap(find.text(s.viewProject));
    await tester.tap(find.text(s.pauseLeave));
    expect(view, 1);
    expect(leave, 1);
  });

  test('every realm has a relic icon', () {
    for (final w in World.values) {
      expect(File(relicAsset(w)).existsSync(), isTrue, reason: w.name);
    }
  });
}
