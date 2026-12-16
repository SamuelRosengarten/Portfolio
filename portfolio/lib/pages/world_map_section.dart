import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// Level select: the four projects as stops on a winding path. Hovering or
/// tapping a stop shows its card; ENTER WORLD scrolls to that world's level.
class WorldMapSection extends StatefulWidget {
  const WorldMapSection({super.key, required this.onEnter});

  final ValueChanged<World> onEnter;

  @override
  State<WorldMapSection> createState() => _WorldMapSectionState();
}

class _WorldMapSectionState extends State<WorldMapSection> {
  World _selected = World.synapse;

  /// Where each stop sits on the wide map, as fractions of its box.
  static const _spots = {
    World.synapse: Offset(0.08, 0.72),
    World.centuries: Offset(0.33, 0.22),
    World.canada: Offset(0.6, 0.62),
    World.alef: Offset(0.88, 0.18),
  };

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final wide = MediaQuery.sizeOf(context).width >= 980;

    final card = _WorldCard(
      world: _selected,
      onEnter: () => widget.onEnter(_selected),
    );

    return SectionFrame(
      background: p.bg,
      backdrop: Ticking(
        builder: (context, t) => CustomPaint(
          painter: SkyPainter(t: t, palette: p, density: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            eyebrow: s.worldsEyebrow,
            title: s.worldsTitle,
            subtitle: s.worldsSub,
          ),
          const SizedBox(height: 40),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: SizedBox(
                    height: 440,
                    child: LayoutBuilder(
                      builder: (context, c) {
                        Offset at(World w) => Offset(
                          _spots[w]!.dx * c.maxWidth,
                          _spots[w]!.dy * c.maxHeight,
                        );
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _PathPainter(
                                  [for (final w in World.values) at(w)],
                                  p.edge,
                                ),
                              ),
                            ),
                            for (final w in World.values)
                              Positioned(
                                left: at(w).dx - 70,
                                top: at(w).dy - 44,
                                width: 140,
                                child: _Stop(
                                  world: w,
                                  selected: w == _selected,
                                  onFocus: () => setState(() => _selected = w),
                                  onEnter: () => widget.onEnter(w),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 32),
                SizedBox(width: 380, child: card),
              ],
            )
          else ...[
            for (final w in World.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _Stop(
                  world: w,
                  selected: w == _selected,
                  horizontal: true,
                  onFocus: () => setState(() => _selected = w),
                  onEnter: () => widget.onEnter(w),
                ),
              ),
            const SizedBox(height: 16),
            card,
          ],
        ],
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  _PathPainter(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final mid = (b.dx - a.dx) / 2;
      path.cubicTo(a.dx + mid, a.dy, b.dx - mid, b.dy, b.dx, b.dy);
    }
    final paint = Paint()..color = color.withValues(alpha: 0.85);
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 22) {
        final pos = metric.getTangentForOffset(d)!.position;
        canvas.drawRect(Rect.fromCenter(center: pos, width: 7, height: 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.color != color || old.points.toString() != points.toString();
}

/// One stop on the map: a numbered block in the world's colour.
class _Stop extends StatefulWidget {
  const _Stop({
    required this.world,
    required this.selected,
    required this.onFocus,
    required this.onEnter,
    this.horizontal = false,
  });

  final World world;
  final bool selected;
  final VoidCallback onFocus;
  final VoidCallback onEnter;
  final bool horizontal;

  @override
  State<_Stop> createState() => _StopState();
}

class _StopState extends State<_Stop> {
  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(widget.world);
    final cleared = GameScope.of(context).visited.contains(widget.world);
    final n = widget.world.index + 1;

    final block = Ticking(
      builder: (context, t) {
        final bob = widget.selected && !reduceMotion(context)
            ? -4 * math.sin(t * 5).abs()
            : 0.0;
        return Transform.translate(
          offset: Offset(0, bob),
          child: Container(
            width: widget.horizontal ? 52 : 78,
            height: widget.horizontal ? 52 : 78,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c,
              border: Border.all(
                color: widget.selected ? p.coin : p.edge,
                width: widget.selected ? 5 : 4,
              ),
              boxShadow: [BoxShadow(color: p.shadow, offset: const Offset(6, 6))],
            ),
            child: Text(
              '$n',
              style: pixelStyle(size: widget.horizontal ? 18 : 26, color: p.onFill(c)),
            ),
          ),
        );
      },
    );

    final label = Column(
      crossAxisAlignment:
          widget.horizontal ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          s.worldName(widget.world).toUpperCase(),
          textAlign: widget.horizontal ? TextAlign.start : TextAlign.center,
          style: pixelStyle(size: 9, color: p.ink),
        ),
        if (cleared) ...[
          const SizedBox(height: 4),
          Text('★ ${s.cleared}', style: pixelStyle(size: 7, color: p.coin)),
        ],
      ],
    );

    return Semantics(
      button: true,
      selected: widget.selected,
      label: '${s.worldNumber(n)}: ${s.worldName(widget.world)}',
      excludeSemantics: true,
      onTap: widget.onEnter,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) {
          if (v) widget.onFocus();
        },
        onShowFocusHighlight: (v) {
          if (v) widget.onFocus();
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onEnter();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // On a phone, the first tap selects and the card's button enters.
          onTap: widget.horizontal
              ? widget.onFocus
              : (widget.selected ? widget.onEnter : widget.onFocus),
          child: widget.horizontal
              ? Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: widget.selected ? p.panel : Colors.transparent,
                    border: Border.all(
                      color: widget.selected ? c : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: Row(
                    children: [
                      block,
                      const SizedBox(width: 16),
                      Expanded(child: label),
                    ],
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [block, const SizedBox(height: 14), label],
                ),
        ),
      ),
    );
  }
}

class _WorldCard extends StatelessWidget {
  const _WorldCard({required this.world, required this.onEnter});

  final World world;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(world);
    return AnimatedSwitcher(
      duration: reduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      child: PixelPanel(
        key: ValueKey(world),
        edgeColor: c,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(s.worldNumber(world.index + 1), color: c),
            const SizedBox(height: 10),
            Text(
              s.worldName(world),
              style: bodyStyle(size: 26, color: p.ink, weight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(s.worldKind(world), style: bodyStyle(size: 14, color: c, weight: FontWeight.w600)),
            const SizedBox(height: 12),
            Text(s.worldBlurb(world), style: bodyStyle(size: 15.5, color: p.dim, height: 1.5)),
            const SizedBox(height: 12),
            Text('▶ ${s.worldGame(world)}', style: bodyStyle(size: 14.5, color: p.ink, weight: FontWeight.w500)),
            const SizedBox(height: 18),
            PixelButton(label: s.enterWorld, color: c, onPressed: onEnter),
          ],
        ),
      ),
    );
  }
}
