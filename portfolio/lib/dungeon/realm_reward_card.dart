import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// The dungeon HUD is always lit like night.
const _hud = AppPalette(dark: true);

/// Where each realm's relic icon lives. Rendered in Blender from Poly Haven
/// models by `tools/render_relics.py`.
String relicAsset(World w) => 'assets/dungeon/relics/${w.name}.webp';

/// What the visitor sees on stepping through a cleared realm's exit: the
/// run's numbers, then the realm's relic dropping as a unique item whose
/// lines are the project's features. The main button opens the project.
class RealmRewardCard extends StatefulWidget {
  const RealmRewardCard({
    super.key,
    required this.world,
    required this.elapsed,
    required this.kills,
    required this.hits,
    required this.onViewProject,
    required this.onReturnHub,
    this.unlockedNext,
  });

  final World world;
  final double elapsed;
  final int kills;
  final int hits;
  final World? unlockedNext;
  final VoidCallback onViewProject;
  final VoidCallback onReturnHub;

  @override
  State<RealmRewardCard> createState() => _RealmRewardCardState();
}

class _RealmRewardCardState extends State<RealmRewardCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _drop.value = 1;
    } else if (!_drop.isAnimating && _drop.value == 0) {
      _drop.forward();
    }
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  static String _formatTime(double seconds) {
    final total = math.max(0.0, seconds);
    final mins = total ~/ 60;
    final secs = (total % 60).toStringAsFixed(1).padLeft(4, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final w = widget.world;
    final c = p.world(w);

    Widget stat(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF110E16),
          border: Border.all(color: p.edge.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              label.toUpperCase(),
              textAlign: TextAlign.center,
              style: hudStyle(size: 9.5, color: p.dim, letterSpacing: 1.3),
            ),
            const SizedBox(height: 2),
            Text(value, style: displayStyle(size: 17, color: Colors.white)),
          ],
        ),
      ),
    );

    Widget stats() => Row(
      children: [
        stat(s.statTime, _formatTime(widget.elapsed)),
        const SizedBox(width: 6),
        stat(s.statDefeated, '${widget.kills}'),
        const SizedBox(width: 6),
        stat(s.statHits, '${widget.hits}'),
      ],
    );

    Widget view() => GameButton(
      label: s.viewProject,
      icon: Icons.arrow_forward_rounded,
      color: c,
      onPressed: widget.onViewProject,
    );

    Widget leave() => GameButton(
      label: s.pauseLeave,
      icon: Icons.door_back_door_outlined,
      color: p.dim,
      compact: true,
      onPressed: widget.onReturnHub,
    );

    final eyebrow = Eyebrow(
      '${s.worldNumber(w.index + 1)} · ${s.realmClearedTitle}',
      color: c,
    );

    return Container(
      color: const Color(0xC0050409),
      child: LayoutBuilder(
        builder: (context, box) {
          // Wide windows put the run summary beside the relic; narrow ones
          // stack them. Short ones lose some air and a smaller relic, so the
          // project button stays on screen without scrolling.
          final wide = box.maxWidth >= 880;
          // Side by side, the card is only as tall as the relic column.
          final compact = box.maxHeight < (wide ? 600 : 820);
          final relic = _RelicItem(
            world: w,
            color: c,
            drop: _drop,
            compact: compact,
          );

          final Widget body;
          if (wide) {
            body = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Eyebrow(
                  '${s.worldNumber(w.index + 1)} · ${s.worldName(w)}',
                  color: c,
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 11, child: relic),
                    const SizedBox(width: 22),
                    Expanded(
                      flex: 9,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            s.realmClearedTitle,
                            style: displayStyle(size: 26, color: Colors.white),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            s.worldBlurb(w),
                            style: bodyStyle(
                              size: 14,
                              color: Colors.white.withValues(alpha: 0.78),
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 18),
                          stats(),
                          if (widget.unlockedNext != null) ...[
                            const SizedBox(height: 12),
                            _Unlocked(next: widget.unlockedNext!),
                          ],
                          const SizedBox(height: 22),
                          view(),
                          const SizedBox(height: 8),
                          leave(),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            );
          } else {
            body = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                eyebrow,
                SizedBox(height: compact ? 8 : 12),
                stats(),
                SizedBox(height: compact ? 10 : 14),
                relic,
                if (widget.unlockedNext != null) ...[
                  const SizedBox(height: 12),
                  _Unlocked(next: widget.unlockedNext!),
                ],
                SizedBox(height: compact ? 10 : 16),
                if (compact)
                  Row(
                    children: [
                      Expanded(child: view()),
                      const SizedBox(width: 8),
                      Expanded(child: leave()),
                    ],
                  )
                else ...[
                  view(),
                  const SizedBox(height: 8),
                  leave(),
                ],
              ],
            );
          }

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: wide ? 860 : 520,
                maxHeight: math.max(240.0, box.maxHeight - 32),
              ),
              child: GamePanel(
                glow: c,
                color: const Color(0xFF15111B),
                padding: EdgeInsets.fromLTRB(
                  22,
                  compact ? 14 : 18,
                  22,
                  compact ? 14 : 20,
                ),
                child: SingleChildScrollView(child: body),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The relic as a unique item: name plate, the icon falling into place on a
/// shaft of light, then the project's features as the item's lines and a
/// line of flavour at the foot.
class _RelicItem extends StatelessWidget {
  const _RelicItem({
    required this.world,
    required this.color,
    required this.drop,
    required this.compact,
  });

  final World world;
  final Color color;
  final Animation<double> drop;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final name = Color.lerp(color, Colors.white, 0.45)!;
    final line = Color.lerp(color, const Color(0xFFDCE4FF), 0.62)!;
    const flavour = Color(0xFFC8A56E);

    Widget rule() => Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 6 : 9),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, color.withValues(alpha: 0.6)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 5,
                height: 5,
                color: color.withValues(alpha: 0.85),
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [color.withValues(alpha: 0.6), Colors.transparent],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0A080D),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 30),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Name plate.
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 9),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.04),
                  color.withValues(alpha: 0.22),
                  color.withValues(alpha: 0.04),
                ],
              ),
              border: Border(
                bottom: BorderSide(color: color.withValues(alpha: 0.45)),
              ),
            ),
            child: Column(
              children: [
                Text(
                  s.uniqueDrop,
                  style: hudStyle(
                    size: 9.5,
                    color: color.withValues(alpha: 0.9),
                    letterSpacing: 2.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  s.relicName(world),
                  textAlign: TextAlign.center,
                  style: displayStyle(
                    size: 21,
                    color: name,
                    shadows: [
                      Shadow(
                        color: color.withValues(alpha: 0.6),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.worldName(world),
                  style: displayStyle(
                    size: 14,
                    color: Colors.white.withValues(alpha: 0.82),
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          _RelicArt(
            world: world,
            color: color,
            drop: drop,
            height: compact ? 80 : 150,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, compact ? 10 : 14),
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: drop,
                curve: const Interval(0.45, 1, curve: Curves.easeOut),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.worldKind(world),
                    textAlign: TextAlign.center,
                    style: bodyStyle(
                      size: 12,
                      color: _hud.dim,
                      weight: FontWeight.w500,
                    ),
                  ),
                  rule(),
                  for (final mod in s.worldLoot(world))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        mod,
                        textAlign: TextAlign.center,
                        style: bodyStyle(size: 13, color: line, height: 1.3),
                      ),
                    ),
                  rule(),
                  Text(
                    s.relicFlavour(world),
                    textAlign: TextAlign.center,
                    style: bodyStyle(
                      size: 12.5,
                      color: flavour,
                      height: 1.35,
                    ).copyWith(fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The relic icon dropping onto the card on a shaft of the realm's light.
class _RelicArt extends StatelessWidget {
  const _RelicArt({
    required this.world,
    required this.color,
    required this.drop,
    required this.height,
  });

  final World world;
  final Color color;
  final Animation<double> drop;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: AnimatedBuilder(
        animation: drop,
        builder: (context, _) {
          final t = drop.value;
          final fall = Curves.bounceOut.transform(
            const Interval(0, 0.55).transform(t),
          );
          final beam = math.sin(math.pi * const Interval(0, 0.8).transform(t));
          return Stack(
            alignment: Alignment.center,
            children: [
              // A soft pool of the realm's colour the relic rests in.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.75,
                      colors: [
                        color.withValues(alpha: 0.28 * fall),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // The loot beam: bright while it falls, gone once it lands.
              if (beam > 0.01)
                Positioned(
                  top: 0,
                  bottom: 0,
                  width: 46,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          color.withValues(alpha: 0),
                          color.withValues(alpha: 0.55 * beam),
                          Colors.white.withValues(alpha: 0.5 * beam),
                        ],
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(0, -70 * (1 - fall)),
                child: Opacity(
                  opacity: const Interval(0, 0.2).transform(t),
                  child: Image.asset(
                    relicAsset(world),
                    height: height - 12,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => SizedBox(height: height - 12),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Unlocked extends StatelessWidget {
  const _Unlocked({required this.next});

  final World next;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: p.mint.withValues(alpha: 0.1),
        border: Border.all(color: p.mint.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_open_rounded, size: 16, color: p.mint),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${s.dungeonUnlocked}: ${s.worldName(next)}',
              style: bodyStyle(
                size: 13.5,
                color: p.mint,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
