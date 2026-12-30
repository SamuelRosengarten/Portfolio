/// The pieces of the heads-up display: health and quest, abilities, class
/// picker, map, boss bar, prompts and the pause menu.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart' hide Hero;

import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'boon_picker.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';
import 'dungeon_painter.dart' show MinimapPainter;

/// The dungeon is always lit like night, so its HUD always uses the Night
/// colours, whatever the page theme.
const _hud = AppPalette(dark: true);

/// Dark glass with a hairline of colour, the ground every readout sits on.
BoxDecoration _glass(Color edge, {double alpha = 0.45, double radius = 8}) =>
    BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xE61A1622), Color(0xE60A080F)],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: edge.withValues(alpha: alpha)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x80000000),
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
      ],
    );

class HudChip extends StatelessWidget {
  const HudChip({
    super.key,
    required this.text,
    required this.color,
    this.big = false,
  });

  final String text;
  final Color color;
  final bool big;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: big ? 18 : 12,
      vertical: big ? 10 : 6,
    ),
    decoration: _glass(color, radius: 20),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: big
          ? hudStyle(size: 13, color: color)
          : bodyStyle(size: 12, color: color),
    ),
  );
}

/// Where the hero is, their health and level, boons, and what is left to do.
class HeroStatus extends StatelessWidget {
  const HeroStatus({
    super.key,
    required this.room,
    required this.engine,
    required this.clearedCount,
  });

  final Room room;
  final DungeonEngine engine;
  final int clearedCount;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final realm = engine.map.realm;
    final w = realm ?? worldOfRoom(room);
    final color = w != null ? p.world(w) : p.coin;
    final name = w != null ? s.worldName(w) : s.roomName(room.name);
    final hero = engine.player;
    Widget line(IconData icon, String text, bool done) => Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done ? Icons.check_circle : icon,
            size: 14,
            color: done ? p.mint : p.dim,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              style: bodyStyle(size: 13, color: done ? p.mint : p.ink),
            ),
          ),
        ],
      ),
    );
    return Container(
      constraints: const BoxConstraints(maxWidth: 210),
      padding: const EdgeInsets.fromLTRB(14, 11, 16, 12),
      decoration: _glass(color, alpha: 0.6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name.toUpperCase(),
            style: hudStyle(size: 12, color: color, letterSpacing: 1.8),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 3,
            runSpacing: 3,
            children: [
              for (var i = 0; i < hero.maxHp; i++)
                Icon(
                  Icons.favorite,
                  size: 19,
                  color: i < hero.hp
                      ? const Color(0xFFFF4D74)
                      : const Color(0xFF3A3042),
                  shadows: i < hero.hp
                      ? const [Shadow(color: Color(0xB3FF2D5E), blurRadius: 10)]
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.levelLabel(hero.level),
                style: hudStyle(size: 11, color: p.coin, letterSpacing: 1),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: _Meter(
                  width: 104,
                  height: 6,
                  value: hero.xpFraction,
                  color: p.coin,
                ),
              ),
            ],
          ),
          if (hero.boons.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final MapEntry(key: b, value: n) in hero.boons.entries)
                  Tooltip(
                    message: '${s.boonName(b)} · ${s.boonRank(n)}',
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(5, 3, 6, 3),
                      decoration: BoxDecoration(
                        color: boonColor(b).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: boonColor(b).withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(boonIcon(b), size: 13, color: boonColor(b)),
                          if (n > 1) ...[
                            const SizedBox(width: 3),
                            Text(
                              '$n',
                              style: hudStyle(size: 10, color: boonColor(b)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 3),
          if (engine.map.isHub) ...[
            line(
              Icons.shield_outlined,
              s.dungeonRealms(clearedCount, World.values.length),
              clearedCount == World.values.length,
            ),
            line(
              Icons.bug_report_outlined,
              s.dungeonBugs(engine.bugsSquashed, engine.bugsTotal),
              engine.bugsSquashed == engine.bugsTotal,
            ),
            line(
              Icons.toll_outlined,
              s.dungeonCoins(engine.coinsFound, engine.coinsTotal),
              engine.hubCoinsDone,
            ),
          ] else ...[
            line(
              Icons.door_front_door_outlined,
              s.chambersDone(engine.chambersCleared, engine.chamberCount),
              engine.realmCleared,
            ),
            if (engine.active >= 0)
              line(
                Icons.warning_amber_rounded,
                s.enemiesLeft(engine.enemiesLeft),
                false,
              )
            else if (engine.realmCleared)
              line(Icons.auto_awesome, s.realmClearedTitle, true),
            if (engine.streak >= 2)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  s.comboStreak(engine.streak).toUpperCase(),
                  style: hudStyle(size: 13, color: p.coin, letterSpacing: 1.5),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A slim bar with a bright leading edge.
class _Meter extends StatelessWidget {
  const _Meter({
    required this.width,
    required this.height,
    required this.value,
    required this.color,
  });

  final double width;
  final double height;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFF241F2E),
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0.0, 1.0),
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height / 2),
            gradient: LinearGradient(
              colors: [
                Color.lerp(color, Colors.black, 0.35)!,
                color,
                Color.lerp(color, Colors.white, 0.5)!,
              ],
              stops: const [0, 0.8, 1],
            ),
          ),
        ),
      ),
    ),
  );
}

class RealmMinimap extends StatelessWidget {
  const RealmMinimap({super.key, required this.engine, required this.frame});

  final DungeonEngine engine;
  final Listenable frame;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final map = engine.map;
    final scale = math.min(150.0 / map.width, 118.0 / map.height);
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: _glass(p.edge),
        child: SizedBox(
          width: map.width * scale,
          height: map.height * scale,
          child: CustomPaint(
            painter: MinimapPainter(engine: engine, palette: p, repaint: frame),
          ),
        ),
      ),
    );
  }
}

class PauseButton extends StatelessWidget {
  const PauseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    return Semantics(
      button: true,
      label: stringsOf(context).pausedTitle,
      child: GestureDetector(
        onTap: onPressed,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: _glass(p.edge),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.pause_rounded, size: 17, color: p.ink),
                const SizedBox(width: 6),
                Text('ESC', style: hudStyle(size: 10.5, color: p.dim)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color classAccent(HeroClass c) => switch (c) {
  HeroClass.vanguard => const Color(0xFFFFD878),
  HeroClass.arcanist => const Color(0xFF9CD4FF),
  HeroClass.shadow => const Color(0xFFDE8BFF),
};

IconData _classIcon(HeroClass c) => switch (c) {
  HeroClass.vanguard => Icons.shield_rounded,
  HeroClass.arcanist => Icons.auto_fix_high_rounded,
  HeroClass.shadow => Icons.dark_mode_rounded,
};

class ClassSelector extends StatelessWidget {
  const ClassSelector({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final HeroClass selected;
  final ValueChanged<HeroClass> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final c in HeroClass.values)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Tooltip(
              message: '${s.heroClassName(c)} (${c.index + 1})',
              child: Semantics(
                button: true,
                selected: selected == c,
                label: s.heroClassName(c),
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('class-${c.name}'),
                  onTap: () => onSelect(c),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: _glass(
                        selected == c ? classAccent(c) : p.edge,
                        alpha: selected == c ? 0.95 : 0.35,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _classIcon(c),
                            size: 17,
                            color: selected == c ? classAccent(c) : p.dim,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${c.index + 1}',
                            style: hudStyle(
                              size: 11,
                              color: selected == c ? Colors.white : p.dim,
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
          ),
      ],
    );
  }
}

/// The four abilities as round medallions, each refilling like a clock while
/// it recharges.
class AbilityBar extends StatelessWidget {
  const AbilityBar({super.key, required this.engine, this.showControls = true});

  final DungeonEngine engine;
  final bool showControls;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final h = engine.player;
    final cls = h.heroClass;
    final accent = classAccent(cls);
    final combo = (h.attacking || h.comboWindow > 0) ? h.combo + 1 : 0;
    final dash = 1 - (h.dashCd / engine.activeDashCooldown).clamp(0.0, 1.0);
    final bash = 1 - (h.bashCd / engine.activeBashCooldown).clamp(0.0, 1.0);
    final ult = (h.charge / 100).clamp(0.0, 1.0);
    final icons = switch (cls) {
      HeroClass.vanguard => (
        Icons.colorize_rounded,
        Icons.double_arrow_rounded,
        Icons.shield_rounded,
        Icons.wb_sunny_rounded,
      ),
      HeroClass.arcanist => (
        Icons.auto_fix_high_rounded,
        Icons.blur_on_rounded,
        Icons.waves_rounded,
        Icons.star_rounded,
      ),
      HeroClass.shadow => (
        Icons.content_cut_rounded,
        Icons.dark_mode_rounded,
        Icons.filter_tilt_shift_rounded,
        Icons.cyclone_rounded,
      ),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedOpacity(
          opacity: showControls ? 1 : 0,
          duration: const Duration(milliseconds: 500),
          child: HudChip(text: s.dungeonControls, color: p.dim),
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Medallion(
                icon: icons.$1,
                keyLabel: 'LMB',
                name: s.primaryAbility(cls),
                color: accent,
                fill: 1,
                pips: combo,
              ),
              _Medallion(
                icon: icons.$2,
                keyLabel: 'SPACE',
                name: s.dashAbility(cls),
                color: const Color(0xFFBFE3FF),
                fill: dash,
              ),
              _Medallion(
                icon: icons.$3,
                keyLabel: 'RMB/F',
                name: s.secondaryAbility(cls),
                color: cls == HeroClass.vanguard
                    ? const Color(0xFF9FD8FF)
                    : accent,
                fill: bash,
              ),
              _Medallion(
                icon: icons.$4,
                keyLabel: 'Q',
                name: s.ultAbility(cls),
                color: p.coin,
                fill: ult,
                big: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Medallion extends StatelessWidget {
  const _Medallion({
    required this.icon,
    required this.keyLabel,
    required this.name,
    required this.color,
    required this.fill,
    this.pips,
    this.big = false,
  });

  final IconData icon;
  final String keyLabel;
  final String name;
  final Color color;

  /// How recharged it is, 1 being ready.
  final double fill;

  /// Combo steps landed, for the attack.
  final int? pips;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final ready = fill >= 1;
    final d = big ? 60.0 : 52.0;
    return SizedBox(
      width: 98,
      child: Column(
        children: [
          SizedBox(
            height: 62,
            child: Center(
              child: SizedBox(
                width: d,
                height: d,
                child: CustomPaint(
                  painter: _MedallionPainter(
                    color: color,
                    fill: fill,
                    pips: pips,
                  ),
                  child: Icon(
                    icon,
                    size: d * 0.42,
                    color: ready ? Colors.white : color.withValues(alpha: 0.45),
                    shadows: ready
                        ? [Shadow(color: color, blurRadius: 12)]
                        : null,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                bodyStyle(
                  size: 12,
                  color: ready ? Colors.white : _hud.dim,
                  weight: FontWeight.w600,
                ).copyWith(
                  shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
                ),
          ),
          Text(
            keyLabel,
            style: hudStyle(
              size: 10,
              color: color,
              letterSpacing: 0.8,
              shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
            ),
          ),
        ],
      ),
    );
  }
}

class _MedallionPainter extends CustomPainter {
  _MedallionPainter({required this.color, required this.fill, this.pips});

  final Color color;
  final double fill;
  final int? pips;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ready = fill >= 1;
    final disc = Rect.fromCircle(center: c, radius: r);
    if (ready) {
      canvas.drawCircle(
        c,
        r * 1.3,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.38), color.withValues(alpha: 0)],
            stops: const [0.62, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r * 1.3)),
      );
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.5),
          colors: [
            Color.lerp(color, const Color(0xFF14101C), ready ? 0.55 : 0.82)!,
            const Color(0xFF0C0912),
          ],
        ).createShader(disc),
    );
    if (!ready) {
      // The part still to come, swept away like the hand of a clock.
      canvas.drawArc(
        disc.deflate(2),
        -math.pi / 2 + math.pi * 2 * fill,
        math.pi * 2 * (1 - fill),
        true,
        Paint()..color = const Color(0xA6000000),
      );
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = const Color(0xFF3B3346);
    canvas.drawCircle(c, r - 1.2, ring);
    final steps = pips;
    if (steps != null) {
      for (var i = 0; i < 3; i++) {
        final a = -math.pi / 2 + i * math.pi * 2 / 3 + 0.12;
        canvas.drawArc(
          disc.deflate(1.2),
          a,
          math.pi * 2 / 3 - 0.24,
          false,
          ring..color = i < steps ? color : color.withValues(alpha: 0.3),
        );
      }
    } else {
      canvas.drawArc(
        disc.deflate(1.2),
        -math.pi / 2,
        math.pi * 2 * fill,
        false,
        ring..color = ready ? color : color.withValues(alpha: 0.75),
      );
    }
    // A gleam on the glass.
    canvas.drawArc(
      disc.deflate(r * 0.22),
      -math.pi * 0.85,
      math.pi * 0.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: ready ? 0.28 : 0.1),
    );
  }

  @override
  bool shouldRepaint(_MedallionPainter old) =>
      old.fill != fill || old.color != color || old.pips != pips;
}

/// The boss's name and health. The bar turns to fire at half health, and the
/// blow just landed lingers behind it for a moment.
class BossBar extends StatelessWidget {
  const BossBar({
    super.key,
    required this.name,
    required this.color,
    required this.fraction,
    required this.enraged,
  });

  final String name;
  final Color color;
  final double fraction;
  final bool enraged;

  @override
  Widget build(BuildContext context) {
    final c = enraged ? const Color(0xFFFF5A3C) : color;
    Widget fill(double f, List<Color> colors) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: f.clamp(0.0, 1.0),
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            name.toUpperCase(),
            style: hudStyle(
              size: 16,
              color: Colors.white,
              letterSpacing: 3,
              shadows: [
                Shadow(color: c, blurRadius: 16),
                const Shadow(color: Colors.black, blurRadius: 5),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 14,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: const Color(0xF00C0912),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: c.withValues(alpha: 0.8), width: 1.4),
            boxShadow: [
              BoxShadow(color: c.withValues(alpha: 0.4), blurRadius: 18),
            ],
          ),
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: fraction),
                  duration: reduceMotion(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 700),
                  curve: Curves.easeInCubic,
                  builder: (_, v, _) =>
                      fill(v, const [Color(0xFFFFF0D0), Color(0xFFFFF0D0)]),
                ),
                fill(fraction, [
                  Color.lerp(c, Colors.black, 0.45)!,
                  c,
                  Color.lerp(c, Colors.white, 0.35)!,
                ]),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class PauseOverlay extends StatelessWidget {
  const PauseOverlay({
    super.key,
    required this.world,
    required this.onResume,
    required this.onLeave,
    required this.onSkip,
  });

  final World world;
  final VoidCallback onResume;
  final VoidCallback onLeave;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final c = p.world(world);
    return Container(
      color: const Color(0xB3050409),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: GamePanel(
          glow: c,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Eyebrow(s.worldName(world), color: c),
              const SizedBox(height: 6),
              Text(
                s.pausedTitle,
                style: displayStyle(size: 28, color: Colors.white),
              ),
              const SizedBox(height: 20),
              GameButton(
                label: s.pauseResume,
                icon: Icons.play_arrow_rounded,
                color: c,
                onPressed: onResume,
              ),
              const SizedBox(height: 10),
              GameButton(
                label: s.pauseSkip,
                icon: Icons.fast_forward_rounded,
                color: p.coin,
                onPressed: onSkip,
              ),
              const SizedBox(height: 10),
              GameButton(
                label: s.pauseLeave,
                icon: Icons.door_back_door_outlined,
                color: p.dim,
                onPressed: onLeave,
              ),
              const SizedBox(height: 16),
              Text(
                s.dungeonControls,
                textAlign: TextAlign.center,
                style: bodyStyle(size: 12.5, color: p.dim, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the thing beside the hero is and what E does with it. A portal also
/// offers its project, which works even while the realm is sealed.
class PromptCard extends StatelessWidget {
  const PromptCard({
    super.key,
    required this.name,
    required this.kind,
    required this.verb,
    required this.color,
    required this.onTap,
    this.blurb,
    this.locked = false,
    this.alternative,
    this.onAlternative,
  });

  final String name;
  final String kind;
  final String? blurb;
  final String verb;
  final Color color;
  final VoidCallback onTap;
  final bool locked;

  /// A second action, on V.
  final String? alternative;
  final VoidCallback? onAlternative;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    Widget action(Widget key, String label, Color c, VoidCallback? onTap) =>
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 24),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c),
                  color: c.withValues(alpha: 0.15),
                ),
                child: key,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: hudStyle(size: 11.5, color: c, letterSpacing: 1.2),
                ),
              ),
            ],
          ),
        );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        decoration: BoxDecoration(
          color: const Color(0xF20E0C14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.8)),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 24),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name, style: displayStyle(size: 18, color: Colors.white)),
            const SizedBox(height: 2),
            Text(
              kind,
              style: bodyStyle(
                size: 12.5,
                color: color,
                weight: FontWeight.w600,
              ),
            ),
            if (blurb != null) ...[
              const SizedBox(height: 6),
              Text(
                blurb!,
                style: bodyStyle(size: 12.5, color: p.dim, height: 1.4),
              ),
            ],
            const SizedBox(height: 10),
            action(
              locked
                  ? Icon(Icons.lock_outline, size: 12, color: color)
                  : Text('E', style: hudStyle(size: 11, color: color)),
              verb,
              color,
              onTap,
            ),
            if (alternative != null) ...[
              const SizedBox(height: 7),
              action(
                Text('V', style: hudStyle(size: 11, color: p.coin)),
                alternative!,
                p.coin,
                onAlternative,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Puts a [PromptCard] over the thing it is about if it fits there, beside
/// it if not, and under the hero as a last resort; always inside the view.
class PromptPlacement extends SingleChildLayoutDelegate {
  const PromptPlacement({
    required this.prop,
    required this.top,
    required this.below,
    required this.side,
    required this.width,
  });

  /// The middle of the thing on screen, and the height of its top.
  final Offset prop;
  final double top;

  /// Where there is room under the hero.
  final double below;

  /// How far to stand off when beside it.
  final double side;
  final double width;

  static const _margin = 8.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: math.max(0, constraints.maxHeight - _margin * 2),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final card = childSize;
    final double x;
    final double y;
    final right = prop.dx + side;
    final left = prop.dx - side - card.width;
    if (top - card.height >= _margin) {
      (x, y) = (prop.dx - card.width / 2, top - card.height);
    } else if (right + card.width <= size.width - _margin || left >= _margin) {
      x = right + card.width <= size.width - _margin ? right : left;
      y = prop.dy - card.height / 2;
    } else {
      (x, y) = (prop.dx - card.width / 2, below);
    }
    double within(double v, double room) =>
        v.clamp(_margin, math.max(_margin, room - _margin)).toDouble();
    return Offset(
      within(x, size.width - card.width),
      within(y, size.height - card.height),
    );
  }

  @override
  bool shouldRelayout(PromptPlacement old) =>
      old.prop != prop ||
      old.top != top ||
      old.below != below ||
      old.side != side ||
      old.width != width;
}
