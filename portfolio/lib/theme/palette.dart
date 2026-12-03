import 'package:flutter/material.dart';

import 'theme_controller.dart';

/// The shared palette every section paints from.
///
/// An editorial, gallery-like scheme: warm near-black in dark mode, parchment
/// in light mode, and a single brass accent. Keeping these in one place
/// (instead of each section hardcoding its own hex values) is what keeps the
/// site consistent.
const Color kLightBg = Color(0xFFF4EFE6);
const Color kDarkBg = Color(0xFF0E0D0B);
const Color kDarkPanelBg = Color(0xFF1A1815);
const Color kPanelBg = Color(0xFFEBE4D6);
const Color kInk = Color(0xFF1C1915);
const Color kGray = Color(0xFF8C8374);

/// Brass — the one accent colour on the site. (Kept under its old name so
/// existing references keep compiling.)
const Color kBlue = Color(0xFFD4A24C);

/// Bundles the handful of colours that flip between the site's light and
/// dark modes, so a section only has to ask "what's my background/ink/
/// surface right now" instead of branching on [ThemeController.isDark]
/// everywhere itself.
class AppPalette {
  const AppPalette({required this.dark});

  final bool dark;

  /// The page background.
  Color get bg => dark ? kDarkBg : kLightBg;

  Color get panelBg => dark ? kDarkPanelBg : kPanelBg;

  /// Primary text colour: bone on a dark surface, warm near-black on a light one.
  Color get ink => dark ? const Color(0xFFF1EBDF) : kInk;

  Color get gray => kGray;

  Color get blue => accent;

  /// The slightly offset band behind alternating chapters.
  Color get altBg => dark ? const Color(0xFF141210) : const Color(0xFFEFE9DD);

  /// Raised card fill.
  Color get card => dark ? kDarkPanelBg : const Color(0xFFFBF8F2);

  /// A step below [card] so cards can sit on it.
  Color get panel => dark ? const Color(0xFF171512) : const Color(0xFFFBF8F2);

  /// Body copy under a headline.
  Color get secondary =>
      dark ? const Color(0xFFB8AF9F) : const Color(0xFF4D463C);

  /// Small labels and captions.
  Color get tertiary =>
      dark ? const Color(0xFF978E7F) : const Color(0xFF6C6356);

  /// Decorative, lowest-emphasis text.
  Color get muted => dark ? const Color(0xFF6B6458) : kGray;

  /// Brand accent. Light mode uses a deeper brass so light text on it passes.
  Color get accent => dark ? kBlue : const Color(0xFF94661C);

  /// Text/icon colour that sits on top of [accent].
  Color get onAccent => dark ? const Color(0xFF14110C) : const Color(0xFFFBF8F2);

  /// Tinted accent text.
  Color get accentText =>
      dark ? const Color(0xFFE7C27C) : const Color(0xFF7E5615);

  /// A translucent card/chip fill, bone-on-dark or ink-on-light.
  Color surface(double alpha) =>
      (dark ? const Color(0xFFF1EBDF) : kInk).withValues(alpha: alpha);
}

AppPalette paletteOf(BuildContext context) =>
    AppPalette(dark: isDarkOf(context));
