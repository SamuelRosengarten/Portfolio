import 'package:flutter/material.dart';

import 'theme_controller.dart';

/// The four projects, each with its own colour and its own portal in the
/// dungeon.
enum World { synapse, centuries, canada, alef }

/// The site's colours, in two modes: Night (dark theme, the default), forged
/// iron with gold trim, and Day (light theme), parchment with darker inks.
///
/// Every accent has a Day variant that is darker, so text in that colour
/// still reads on a light panel.
class AppPalette {
  const AppPalette({required this.dark});

  final bool dark;

  /// The page background behind everything.
  Color get bg => dark ? const Color(0xFF0C0A10) : const Color(0xFFEFE7D6);

  /// The background of alternating bands, a step away from [bg].
  Color get deep => dark ? const Color(0xFF131019) : const Color(0xFFE6DCC6);

  /// The fill of a `GamePanel`.
  Color get panel => dark ? const Color(0xFF1B1722) : const Color(0xFFFBF7EE);

  /// A panel sunk into another panel (inventory slots, the question card).
  Color get inset => dark ? const Color(0xFF110E16) : const Color(0xFFF1EADB);

  /// The gold trim around panels and buttons.
  Color get edge => dark ? const Color(0xFFC9A55C) : const Color(0xFF9A7432);

  /// The drop shadow under panels and buttons.
  Color get shadow => dark ? const Color(0xFF000000) : const Color(0xFF3A2E1E);

  /// Primary text.
  Color get ink => dark ? const Color(0xFFF3EEE6) : const Color(0xFF241C14);

  /// Secondary text under a heading.
  Color get dim => dark ? const Color(0xFFB0A797) : const Color(0xFF5B5040);

  /// Small print: page counters, footnotes.
  Color get faintText =>
      dark ? const Color(0xFF8F879B) : const Color(0xFF6E6353);

  /// Hairlines and empty meter cells.
  Color get faint => dark ? const Color(0xFF2D2836) : const Color(0xFFD6CAB0);

  Color get pink => dark ? const Color(0xFFF2557F) : const Color(0xFFB8325A);
  Color get coin => dark ? const Color(0xFFF2C14E) : const Color(0xFF946510);
  Color get mint => dark ? const Color(0xFF4ADE9F) : const Color(0xFF1F7A55);
  Color get cyan => dark ? const Color(0xFF5CC8FF) : const Color(0xFF1569A0);
  Color get danger => dark ? const Color(0xFFFF5F5F) : const Color(0xFFB42318);

  /// Text drawn on top of a bright accent fill.
  Color get onAccent => const Color(0xFF140F08);

  /// Text drawn on top of an accent fill: dark on light fills, white on dark.
  Color onFill(Color fill) =>
      fill.computeLuminance() > 0.3 ? const Color(0xFF140F08) : Colors.white;

  Color world(World w) => switch (w) {
    World.synapse => dark ? const Color(0xFFA78BFA) : const Color(0xFF6A45E0),
    World.centuries => cyan,
    World.canada => dark ? const Color(0xFFFF5468) : const Color(0xFFC8102E),
    World.alef => dark ? const Color(0xFFFFA552) : const Color(0xFFB85C00),
  };
}

AppPalette paletteOf(BuildContext context) =>
    AppPalette(dark: isDarkOf(context));
