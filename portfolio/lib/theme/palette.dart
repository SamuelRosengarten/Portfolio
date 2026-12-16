import 'package:flutter/material.dart';

import 'theme_controller.dart';

/// The four projects on the world map, each with its own colour.
enum World { synapse, centuries, canada, alef }

/// The site's colours, in two modes: Night (dark theme, the default) and Day
/// (light theme). The same tokens live as variables in the Figma file
/// "Portfolio — Arcade Redesign", so the design and the code stay in step.
///
/// Every accent has a Day variant that is darker, so text in that colour still
/// reads on a white panel.
class AppPalette {
  const AppPalette({required this.dark});

  final bool dark;

  /// The page background behind everything.
  Color get bg => dark ? const Color(0xFF0D0A1F) : const Color(0xFFBEE3FF);

  /// The background of alternating bands, a step lighter than [bg].
  Color get deep => dark ? const Color(0xFF18123A) : const Color(0xFFE4F3FF);

  /// The fill of a [PixelPanel].
  Color get panel => dark ? const Color(0xFF221A4D) : const Color(0xFFFFFFFF);

  /// A panel sunk into another panel (inventory slots, the question card).
  Color get inset => dark ? const Color(0xFF16103A) : const Color(0xFFEFF6FF);

  /// The thick outline around panels and buttons.
  Color get edge => dark ? const Color(0xFFF5F0FF) : const Color(0xFF1B1340);

  /// The hard drop shadow under panels and buttons.
  Color get shadow => dark ? const Color(0xFF000000) : const Color(0xFF1B1340);

  /// Primary text.
  Color get ink => dark ? const Color(0xFFF7F3FF) : const Color(0xFF1B1340);

  /// Secondary text under a heading.
  Color get dim => dark ? const Color(0xFFB4A9DA) : const Color(0xFF4A3F78);

  /// Hairlines and empty meter cells.
  Color get faint => dark ? const Color(0xFF3B3170) : const Color(0xFFC9D8EE);

  Color get pink => dark ? const Color(0xFFFF4F8B) : const Color(0xFFD6246A);
  Color get coin => dark ? const Color(0xFFFFD23F) : const Color(0xFFB7860B);
  Color get mint => dark ? const Color(0xFF36F1B5) : const Color(0xFF0B8A63);
  Color get cyan => dark ? const Color(0xFF43C6FF) : const Color(0xFF0A78B0);
  Color get danger => dark ? const Color(0xFFFF5A5A) : const Color(0xFFC21F1F);

  /// Text drawn on top of a bright accent fill (buttons, world discs).
  Color get onAccent => const Color(0xFF0D0A1F);

  /// Text drawn on top of a Day-mode accent fill, which is darker.
  Color onFill(Color fill) =>
      fill.computeLuminance() > 0.3 ? const Color(0xFF0D0A1F) : Colors.white;

  Color world(World w) => switch (w) {
    World.synapse => dark ? const Color(0xFF9B7BFF) : const Color(0xFF6A45E0),
    World.centuries => cyan,
    World.canada => dark ? const Color(0xFFFF4757) : const Color(0xFFC8102E),
    World.alef => dark ? const Color(0xFFFF9F43) : const Color(0xFFB85C00),
  };
}

AppPalette paletteOf(BuildContext context) =>
    AppPalette(dark: isDarkOf(context));
