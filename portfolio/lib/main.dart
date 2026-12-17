import 'package:flutter/material.dart';
import 'package:portfolio/game/game_state.dart';
import 'package:portfolio/i18n/app_language.dart';
import 'package:portfolio/pages/home.dart';
import 'package:portfolio/theme/theme_controller.dart';

void main() => runApp(const MyApp());

/// The app's entry point: the theme, language and game-state controllers
/// above a `MaterialApp` wrapping [Home], where the page lives.
///
/// They sit above `MaterialApp` so dialogs (which open on its navigator) can
/// read them too. Colours come from `lib/theme/palette.dart`, not from
/// Material's `ColorScheme`; only `ThemeData.brightness` is real, so default
/// widgets like the phone nav `Drawer` follow the site's own toggle.
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _theme = ThemeController();
  final _locale = LocaleController();
  final _game = GameState();

  @override
  void dispose() {
    _theme.dispose();
    _locale.dispose();
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppTheme(
      controller: _theme,
      child: AppLocale(
        controller: _locale,
        child: GameScope(
          state: _game,
          child: AnimatedBuilder(
            animation: _theme,
            builder: (context, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Samuel Rosengarten',
              theme: ThemeData(
                brightness: _theme.isDark ? Brightness.dark : Brightness.light,
                colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xFFF2C14E),
                  brightness: _theme.isDark
                      ? Brightness.dark
                      : Brightness.light,
                ),
              ),
              home: const Home(),
            ),
          ),
        ),
      ),
    );
  }
}
