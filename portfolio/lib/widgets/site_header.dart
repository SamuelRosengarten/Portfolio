import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/app_language.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../theme/theme_controller.dart';
import 'arcade.dart';

/// The sections of the page, in the order they are stacked. `Home` anchors one
/// section to each value.
enum SiteSection {
  about,
  dungeon,
  projects,
  synapse,
  centuries,
  canada,
  alef,
  contact,
}

/// The section that holds [w]'s level.
SiteSection sectionOf(World w) => switch (w) {
  World.synapse => SiteSection.synapse,
  World.centuries => SiteSection.centuries,
  World.canada => SiteSection.canada,
  World.alef => SiteSection.alef,
};

World? worldOf(SiteSection s) => switch (s) {
  SiteSection.synapse => World.synapse,
  SiteSection.centuries => World.centuries,
  SiteSection.canada => World.canada,
  SiteSection.alef => World.alef,
  _ => null,
};

String navLabel(AppLanguage lang, SiteSection section) {
  final fr = lang == AppLanguage.fr;
  return switch (section) {
    SiteSection.about => fr ? 'À propos' : 'About',
    SiteSection.dungeon => fr ? 'Donjon' : 'Dungeon',
    SiteSection.projects => fr ? 'Projets' : 'Projects',
    SiteSection.synapse => 'Synapse OS',
    SiteSection.centuries => 'Shared Centuries',
    SiteSection.canada => 'Across Canada',
    SiteSection.alef => 'Alef Delve',
    SiteSection.contact => 'Contact',
  };
}

/// The pinned HUD. Desktop: name, nav with a numbered square per world, the
/// coin counter (opens the achievements), and the language and theme toggles.
/// Phone: name, coins, toggles and a menu button, with a jump bar underneath.
class SiteHeader extends StatelessWidget {
  const SiteHeader({super.key, required this.active, required this.onSelected});

  final ValueListenable<SiteSection> active;
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final phone = isPhone(context);
    final width = MediaQuery.sizeOf(context).width;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: p.dark
              ? const [Color(0xFF1A1620), Color(0xFF0F0D14)]
              : const [Color(0xFFF8F1E2), Color(0xFFEDE3CF)],
        ),
        border: Border(
          bottom: BorderSide(color: p.edge.withValues(alpha: 0.7)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.dark ? 0.5 : 0.12),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: kMaxContentWidth + 128,
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: phone ? 12 : pageGutter(width),
                    right: phone ? 4 : pageGutter(width),
                  ),
                  child: SizedBox(
                    height: phone ? 58 : 64,
                    child: Row(
                      children: [
                        Flexible(
                          flex: phone ? 1 : 0,
                          child: _Logo(
                            onTap: () => onSelected(SiteSection.about),
                          ),
                        ),
                        if (!phone)
                          Expanded(
                            child: _DesktopNav(
                              active: active,
                              onSelected: onSelected,
                            ),
                          )
                        else
                          const SizedBox(width: 8),
                        const _CoinCounter(),
                        const _LanguageToggleButton(),
                        const _ThemeToggleButton(),
                        if (phone) const _MenuButton(),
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
  const _Logo({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return Semantics(
      button: true,
      label: 'Samuel Rosengarten',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.rotate(
                angle: 0.785,
                child: Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: p.coin, width: 1.5),
                    boxShadow: p.dark
                        ? [
                            BoxShadow(
                              color: p.coin.withValues(alpha: 0.4),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: Container(width: 6, height: 6, color: p.coin),
                ),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  'SAMUEL.R',
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: displayStyle(size: 17, color: p.ink, letterSpacing: 2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Coins (100 per achievement); tap to see the achievements.
class _CoinCounter extends StatelessWidget {
  const _CoinCounter();

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final game = GameScope.of(context);
    return Tooltip(
      message: s.achievementsTooltip,
      child: Semantics(
        button: true,
        label: '${s.achievementsTooltip}. ${s.coinsLabel(game.coins)}',
        excludeSemantics: true,
        child: InkWell(
          onTap: () => showAchievements(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: 0.785,
                  child: Container(width: 9, height: 9, color: p.coin),
                ),
                const SizedBox(width: 8),
                Text(
                  game.coins.toString().padLeft(4, '0'),
                  style: hudStyle(size: 13.5, color: p.coin),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the list of achievements, locked ones shown as "???".
void showAchievements(BuildContext context) {
  final game = GameScope.read(context);
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (context) {
      final p = paletteOf(context);
      final s = stringsOf(context);
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        shape: const RoundedRectangleBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: GamePanel(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.achievementsTitle} ${game.unlocked.length}/${Achievement.values.length}',
                    style: hudStyle(size: 15, color: p.coin),
                  ),
                  const SizedBox(height: 16),
                  for (final a in Achievement.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _AchievementRow(
                        a,
                        unlocked: game.unlocked.contains(a),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GameButton(
                      label: s.close,
                      compact: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _AchievementRow extends StatelessWidget {
  const _AchievementRow(this.a, {required this.unlocked});

  final Achievement a;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: unlocked
                ? RadialGradient(
                    colors: [Color.lerp(p.coin, Colors.white, 0.4)!, p.coin],
                  )
                : null,
            color: unlocked ? null : p.inset,
            border: Border.all(
              color: p.edge.withValues(alpha: 0.7),
              width: 1.5,
            ),
            boxShadow: unlocked && p.dark
                ? [
                    BoxShadow(
                      color: p.coin.withValues(alpha: 0.45),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Text(
            unlocked ? '★' : '?',
            style: hudStyle(size: 13, color: unlocked ? p.onAccent : p.dim),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                unlocked ? s.achievementTitle(a) : s.lockedTitle,
                style: bodyStyle(
                  size: 15,
                  color: p.ink,
                  weight: FontWeight.w700,
                ),
              ),
              Text(
                s.achievementHint(a),
                style: bodyStyle(size: 13.5, color: p.dim, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton();

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(Icons.menu, color: paletteOf(context).ink),
    tooltip: stringsOf(context).openNavigation,
    onPressed: () => Scaffold.of(context).openDrawer(),
  );
}

/// Day/night switch. The icon shows the mode a tap switches to.
class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton();

  @override
  Widget build(BuildContext context) {
    final controller = AppTheme.of(context);
    final s = stringsOf(context);
    return IconButton(
      icon: Icon(
        controller.isDark ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
        color: paletteOf(context).ink,
        size: 20,
      ),
      tooltip: controller.isDark ? s.switchToLightMode : s.switchToDarkMode,
      onPressed: controller.toggle,
    );
  }
}

/// EN/FR switch. The label is the language a tap switches to.
class _LanguageToggleButton extends StatelessWidget {
  const _LanguageToggleButton();

  @override
  Widget build(BuildContext context) {
    final controller = AppLocale.of(context);
    final s = stringsOf(context);
    final toFrench = controller.language == AppLanguage.en;
    return IconButton(
      icon: Text(
        toFrench ? 'FR' : 'EN',
        style: hudStyle(size: 13, color: paletteOf(context).ink),
      ),
      tooltip: toFrench ? s.switchToFrench : s.switchToEnglish,
      onPressed: controller.toggle,
    );
  }
}

class _DesktopNav extends StatelessWidget {
  const _DesktopNav({required this.active, required this.onSelected});

  final ValueListenable<SiteSection> active;
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final lang = languageOf(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ValueListenableBuilder<SiteSection>(
        valueListenable: active,
        builder: (context, current, _) => Row(
          children: [
            _NavText(
              navLabel(lang, SiteSection.about),
              selected: current == SiteSection.about,
              onTap: () => onSelected(SiteSection.about),
            ),
            _NavText(
              navLabel(lang, SiteSection.dungeon),
              selected: current == SiteSection.dungeon,
              onTap: () => onSelected(SiteSection.dungeon),
            ),
            _NavText(
              navLabel(lang, SiteSection.projects),
              selected: current == SiteSection.projects,
              onTap: () => onSelected(SiteSection.projects),
            ),
            for (final w in World.values)
              _WorldSquare(
                w,
                selected: current == sectionOf(w),
                onTap: () => onSelected(sectionOf(w)),
              ),
            const SizedBox(width: 6),
            _NavText(
              navLabel(lang, SiteSection.contact),
              selected: current == SiteSection.contact,
              onTap: () => onSelected(SiteSection.contact),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavText extends StatefulWidget {
  const _NavText(this.label, {required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavText> createState() => _NavTextState();
}

class _NavTextState extends State<_NavText> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final on = widget.selected || _hover;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: widget.selected ? 14 : 0,
                child: widget.selected
                    ? Transform.rotate(
                        angle: 0.785,
                        child: Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 8),
                          color: p.coin,
                        ),
                      )
                    : null,
              ),
              Text(
                widget.label,
                style: hudStyle(
                  size: 14,
                  color: widget.selected ? p.coin : (on ? p.ink : p.dim),
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A numbered square for one world, in that world's colour.
class _WorldSquare extends StatelessWidget {
  const _WorldSquare(this.world, {required this.selected, required this.onTap});

  final World world;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(world);
    final cleared = GameScope.of(context).visited.contains(world);
    return Tooltip(
      message: s.worldName(world),
      child: Semantics(
        button: true,
        selected: selected,
        label: '${s.worldNumber(world.index + 1)}: ${s.worldName(world)}',
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SizedBox(
                width: 34,
                height: 34,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: 0.785,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          gradient: selected || cleared
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color.lerp(c, Colors.white, 0.3)!,
                                    c,
                                  ],
                                )
                              : null,
                          color: selected || cleared ? null : p.inset,
                          border: Border.all(
                            color: selected ? p.ink : c.withValues(alpha: 0.85),
                            width: 1.5,
                          ),
                          boxShadow: selected && p.dark
                              ? [
                                  BoxShadow(
                                    color: c.withValues(alpha: 0.6),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                    Text(
                      '${world.index + 1}',
                      style: hudStyle(
                        size: 12,
                        color: selected || cleared ? p.onFill(c) : p.ink,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Phone-only strip of section pills under the HUD.
class _JumpBar extends StatelessWidget {
  const _JumpBar({required this.active, required this.onSelected});

  final ValueListenable<SiteSection> active;
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final lang = languageOf(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.faint)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: ValueListenableBuilder<SiteSection>(
          valueListenable: active,
          builder: (context, current, _) => Row(
            children: [
              for (final section in SiteSection.values) ...[
                if (section != SiteSection.about) const SizedBox(width: 8),
                _JumpPill(
                  navLabel(lang, section),
                  color: worldOf(section) == null
                      ? p.coin
                      : p.world(worldOf(section)!),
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
  const _JumpPill(
    this.label, {
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color : p.inset,
          border: Border.all(
            color: selected
                ? p.ink.withValues(alpha: 0.6)
                : color.withValues(alpha: 0.7),
          ),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Text(
          label.toUpperCase(),
          style: hudStyle(
            size: 11.5,
            color: selected ? p.onFill(color) : p.ink,
          ),
        ),
      ),
    );
  }
}

/// Phone nav drawer: every section as a large entry.
class NavDrawer extends StatelessWidget {
  const NavDrawer({super.key, required this.onSelected});

  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final lang = languageOf(context);
    return Drawer(
      backgroundColor: p.deep,
      shape: Border(right: BorderSide(color: p.edge.withValues(alpha: 0.6))),
      child: SafeArea(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text('MENU', style: hudStyle(size: 13.5, color: p.coin)),
              ),
              const SizedBox(height: 12),
              for (final section in SiteSection.values)
                ListTile(
                  leading: Transform.rotate(
                    angle: 0.785,
                    child: Container(
                      width: 11,
                      height: 11,
                      color: worldOf(section) == null
                          ? p.coin
                          : p.world(worldOf(section)!),
                    ),
                  ),
                  minLeadingWidth: 14,
                  title: Text(
                    navLabel(lang, section),
                    style: displayStyle(size: 22, color: p.ink),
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
