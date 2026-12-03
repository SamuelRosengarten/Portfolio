import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../theme/theme_controller.dart';
import 'section_layout.dart';

/// The sections of the page, in the order they are stacked — the header renders
/// one item per value and [Home] anchors one section to each.
enum SiteSection { about, synapseOs, sharedCenturies, contact }

/// [SiteSection]'s label is small, closed data tied one-to-one to the enum
/// itself, so it lives next to it as a plain switch rather than in the
/// shared [Strings] class — putting it there would need [Strings] to import
/// this file right back.
String navLabel(AppLanguage lang, SiteSection section) {
  final fr = lang == AppLanguage.fr;
  return switch (section) {
    SiteSection.about => fr ? 'À propos' : 'About',
    SiteSection.synapseOs => 'Synapse OS',
    SiteSection.sharedCenturies => 'Shared Centuries',
    SiteSection.contact => 'Contact',
  };
}

/// Pinned header. On desktop: logo, centred section links and the language and
/// theme toggles in one row. On a phone: logo, toggles and a menu button, with
/// a horizontally scrolling jump bar of section pills underneath.
class SiteHeader extends StatelessWidget {
  const SiteHeader({super.key, required this.active, required this.onSelected});

  /// The section currently at the top of the viewport, highlighted in the nav.
  final ValueListenable<SiteSection> active;

  /// Called with the section the visitor asked to jump to.
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final phone = isPhone(context);
    final width = MediaQuery.sizeOf(context).width;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.bg.withValues(alpha: 0.94),
        border: Border(bottom: BorderSide(color: palette.surface(0.08))),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: phone ? 16 : pageGutter(width),
                    right: phone ? 8 : pageGutter(width),
                  ),
                  child: SizedBox(
                    height: phone ? 60 : 64,
                    child: Row(
                      // The logo's flexible slot can leave slack; spreading it
                      // keeps the toggles on the right edge.
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (phone)
                          // Takes whatever the toggles leave, so a large
                          // system font shortens the name instead of
                          // pushing the toggles off the edge.
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _Logo(
                                phone: true,
                                onTap: () => onSelected(SiteSection.about),
                              ),
                            ),
                          )
                        else ...[
                          Flexible(
                            child: _Logo(
                              phone: false,
                              onTap: () => onSelected(SiteSection.about),
                            ),
                          ),
                          Expanded(
                            child: _DesktopNav(
                              active: active,
                              onSelected: onSelected,
                            ),
                          ),
                        ],
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const _LanguageToggleButton(),
                            const _ThemeToggleButton(),
                            if (phone) const _MenuButton(),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (phone) _JumpBar(active: active, onSelected: onSelected),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.phone, required this.onTap});

  final bool phone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                'Samuel Rosengarten',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: displayStyle(
                  size: phone ? 22 : 24,
                  color: palette.ink,
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 3),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.accent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hamburger button shown on phone-sized screens. Opens the [NavDrawer]
/// registered on the enclosing [Scaffold] (see `Home`).
class _MenuButton extends StatelessWidget {
  const _MenuButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(
        Icons.menu,
        color: paletteOf(context).ink.withValues(alpha: 0.87),
      ),
      tooltip: stringsOf(context).openNavigation,
      onPressed: () => Scaffold.of(context).openDrawer(),
    );
  }
}

/// Sun/moon switch — tapping it flips [ThemeController.isDark] for the whole
/// site. The icon shown is the mode a tap switches *to*, not the current one
/// (a sun while dark, a moon while light).
class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton();

  @override
  Widget build(BuildContext context) {
    final controller = AppTheme.of(context);
    final palette = paletteOf(context);
    final s = stringsOf(context);
    return IconButton(
      icon: Icon(
        controller.isDark
            ? Icons.light_mode_outlined
            : Icons.dark_mode_outlined,
        color: palette.ink.withValues(alpha: 0.87),
        size: 20,
      ),
      tooltip: controller.isDark ? s.switchToLightMode : s.switchToDarkMode,
      onPressed: controller.toggle,
    );
  }
}

/// EN/FR switch. Follows the same "shows the mode a tap switches *to*"
/// convention as the theme button: the label reads the language you'd get by
/// tapping, not the current one.
class _LanguageToggleButton extends StatelessWidget {
  const _LanguageToggleButton();

  @override
  Widget build(BuildContext context) {
    final controller = AppLocale.of(context);
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final togglesToFrench = controller.language == AppLanguage.en;
    return IconButton(
      icon: Text(
        togglesToFrench ? 'FR' : 'EN',
        style: interStyle(
          size: 12,
          color: palette.ink.withValues(alpha: 0.87),
          weight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
      tooltip: togglesToFrench ? s.switchToFrench : s.switchToEnglish,
      onPressed: controller.toggle,
    );
  }
}

/// The row of nav links shown across the top of the header on wider screens.
class _DesktopNav extends StatelessWidget {
  const _DesktopNav({required this.active, required this.onSelected});

  final ValueListenable<SiteSection> active;
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final lang = languageOf(context);
    // FittedBox + scaleDown is a safety net for widths just above the phone
    // breakpoint: if the row would overflow, shrink it instead of clipping.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ValueListenableBuilder<SiteSection>(
        valueListenable: active,
        builder: (context, current, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final section in SiteSection.values)
              _HeaderItem(
                navLabel(lang, section),
                number: (section.index + 1).toString().padLeft(2, '0'),
                selected: section == current,
                onTap: () => onSelected(section),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderItem extends StatefulWidget {
  const _HeaderItem(
    this.label, {
    required this.number,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String number;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_HeaderItem> createState() => _HeaderItemState();
}

class _HeaderItemState extends State<_HeaderItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final emphasis = widget.selected ? 1.0 : (_hovering ? 0.9 : 0.6);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                widget.number,
                style: monoStyle(
                  size: 10,
                  color: widget.selected
                      ? palette.accent
                      : palette.ink.withValues(alpha: 0.4),
                ),
              ),
              const SizedBox(width: 6),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 120),
                style: interStyle(
                  size: 13.5,
                  color: palette.ink.withValues(alpha: emphasis),
                  weight: widget.selected ? FontWeight.w500 : FontWeight.w400,
                ),
                child: Text(widget.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Phone-only strip of section pills under the header; scrolls sideways if the
/// labels (French especially) don't fit.
class _JumpBar extends StatelessWidget {
  const _JumpBar({required this.active, required this.onSelected});

  final ValueListenable<SiteSection> active;
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final lang = languageOf(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.surface(0.06))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: ValueListenableBuilder<SiteSection>(
          valueListenable: active,
          builder: (context, current, _) => Row(
            children: [
              for (final section in SiteSection.values) ...[
                if (section != SiteSection.about) const SizedBox(width: 8),
                _JumpPill(
                  navLabel(lang, section),
                  selected: section == current,
                  onTap: () => onSelected(section),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _JumpPill extends StatelessWidget {
  const _JumpPill(this.label, {required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected ? palette.ink : palette.surface(0.18),
          ),
        ),
        child: Text(
          label.toUpperCase(),
          style: monoStyle(
            size: 11,
            color: selected ? palette.bg : palette.ink,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

/// Phone-size nav drawer: the same section names as the desktop header, laid
/// out as a vertical list. Opened via the hamburger [_MenuButton] and
/// registered as `Scaffold.drawer` by `Home`.
class NavDrawer extends StatelessWidget {
  const NavDrawer({super.key, required this.onSelected});

  /// Called with the section the visitor tapped; the drawer is already
  /// closed by the time this fires.
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final lang = languageOf(context);
    return Drawer(
      backgroundColor: palette.bg,
      shape: const RoundedRectangleBorder(),
      // The entries are already display-size, so cap how far the system text
      // scale enlarges them; the list still scrolls if that isn't enough.
      child: SafeArea(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 28),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: MonoLabel('MENU', size: 11),
              ),
              const SizedBox(height: 12),
              for (final section in SiteSection.values)
                ListTile(
                  leading: Text(
                    (section.index + 1).toString().padLeft(2, '0'),
                    style: monoStyle(size: 11, color: palette.tertiary),
                  ),
                  minLeadingWidth: 20,
                  title: Text(
                    navLabel(lang, section),
                    style: displayStyle(size: 30, color: palette.ink),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelected(section);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
