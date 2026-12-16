import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/palette.dart';
import 'link_target.dart';

// Layout --------------------------------------------------------------------

/// Below this width the page uses its phone layouts.
const double kPhoneBreakpoint = 720;

/// Widest the page content ever gets.
const double kMaxContentWidth = 1180;

bool isPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).width < kPhoneBreakpoint;

/// Side padding that grows with the window, from 16px on a phone to 64px.
double pageGutter(double width) => (width * 0.05).clamp(16.0, 64.0);

/// True when the visitor asked their system for less motion. Every looping
/// animation on the site checks this and holds still instead.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// The height of the area below the pinned HUD. `Home` provides it so the
/// title screen and the dungeon can fill exactly one window.
class ViewportHeight extends InheritedWidget {
  const ViewportHeight({super.key, required this.height, required super.child});

  final double height;

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ViewportHeight>()?.height;

  @override
  bool updateShouldNotify(ViewportHeight oldWidget) =>
      oldWidget.height != height;
}

// Type ------------------------------------------------------------------------

/// The engraved display face (Cinzel), for titles and names.
TextStyle displayStyle({
  required double size,
  required Color color,
  double? height,
  double letterSpacing = 0.5,
  FontWeight weight = FontWeight.w700,
  List<Shadow>? shadows,
}) => GoogleFonts.cinzel(
  fontSize: size,
  color: color,
  height: height ?? 1.15,
  letterSpacing: letterSpacing,
  fontWeight: weight,
  shadows: shadows,
);

/// The HUD face: the display face, bold and spaced, for short labels,
/// buttons and readouts.
TextStyle hudStyle({
  required double size,
  required Color color,
  double? height,
  double letterSpacing = 1.2,
  List<Shadow>? shadows,
}) => GoogleFonts.cinzel(
  fontSize: size,
  color: color,
  height: height ?? 1.35,
  letterSpacing: letterSpacing,
  fontWeight: FontWeight.w700,
  shadows: shadows,
);

/// The reading face (Rubik), for every sentence. It also covers Hebrew.
TextStyle bodyStyle({
  required double size,
  required Color color,
  FontWeight weight = FontWeight.w400,
  double? height,
}) => GoogleFonts.rubik(
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
);

// Panels and buttons ----------------------------------------------------------

/// A forged panel: a dark gradient plate with bevelled corners, a gold trim,
/// a second hairline just inside it and a small gem at each corner.
class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.child,
    this.color,
    this.edgeColor,
    this.glow,
    this.padding = const EdgeInsets.all(22),
    this.shadow = 8,
    this.edge = 4,
  });

  final Widget child;
  final Color? color;

  /// The trim colour. Defaults to gold.
  final Color? edgeColor;

  /// A coloured light around the panel, for the one that matters most.
  final Color? glow;
  final EdgeInsetsGeometry padding;

  /// How far the panel seems to float. Zero removes the drop shadow.
  final double shadow;

  /// Kept for older call sites; the trim is always a hairline now.
  final double edge;

  static const double bevel = 10;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final fill = color ?? p.panel;
    final trim = edgeColor ?? glow ?? p.edge;
    return Container(
      decoration: ShapeDecoration(
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(bevel),
          side: BorderSide(color: trim.withValues(alpha: p.dark ? 0.55 : 0.7)),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(fill, p.dark ? Colors.white : Colors.white, p.dark ? 0.035 : 0.4)!,
            Color.lerp(fill, p.dark ? Colors.black : const Color(0xFFE9DFC9), p.dark ? 0.25 : 0.35)!,
          ],
        ),
        shadows: [
          if (shadow > 0)
            BoxShadow(
              color: p.shadow.withValues(alpha: p.dark ? 0.55 : 0.16),
              blurRadius: shadow * 3,
              offset: Offset(0, shadow * 1.2),
            ),
          if (glow != null)
            BoxShadow(color: glow!.withValues(alpha: 0.22), blurRadius: 34),
        ],
      ),
      foregroundDecoration: _TrimDecoration(trim, p.dark),
      padding: padding,
      child: child,
    );
  }
}

class _TrimDecoration extends Decoration {
  const _TrimDecoration(this.color, this.dark);

  final Color color;
  final bool dark;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _TrimPainter(color, dark);
}

class _TrimPainter extends BoxPainter {
  _TrimPainter(this.color, this.dark);

  final Color color;
  final bool dark;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final rect = (offset & size).deflate(5);
    const b = GamePanel.bevel - 3;
    final inner = Path()
      ..moveTo(rect.left + b, rect.top)
      ..lineTo(rect.right - b, rect.top)
      ..lineTo(rect.right, rect.top + b)
      ..lineTo(rect.right, rect.bottom - b)
      ..lineTo(rect.right - b, rect.bottom)
      ..lineTo(rect.left + b, rect.bottom)
      ..lineTo(rect.left, rect.bottom - b)
      ..lineTo(rect.left, rect.top + b)
      ..close();
    canvas.drawPath(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: dark ? 0.16 : 0.22),
    );
    final gem = Paint()..color = color.withValues(alpha: dark ? 0.85 : 0.9);
    final outer = offset & size;
    for (final c in [
      outer.topLeft + const Offset(3.5, 3.5),
      outer.topRight + const Offset(-3.5, 3.5),
      outer.bottomLeft + const Offset(3.5, -3.5),
      outer.bottomRight + const Offset(-3.5, -3.5),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - 2.6)
          ..lineTo(c.dx + 2.6, c.dy)
          ..lineTo(c.dx, c.dy + 2.6)
          ..lineTo(c.dx - 2.6, c.dy)
          ..close(),
        gem,
      );
    }
  }
}

/// The look shared by [GameButton] and [GameLinkButton]: a bevelled plate in
/// the accent colour with a lit top edge. It glows when hovered or focused
/// and sinks a little while pressed.
class _ButtonFace extends StatelessWidget {
  const _ButtonFace({
    required this.label,
    required this.color,
    required this.pressed,
    required this.highlighted,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final bool pressed;
  final bool highlighted;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final ink = p.onFill(color);
    final top = Color.lerp(color, Colors.white, highlighted ? 0.32 : 0.18)!;
    final bottom = Color.lerp(color, Colors.black, pressed ? 0.35 : 0.22)!;
    return AnimatedScale(
      scale: pressed ? 0.97 : 1,
      duration: const Duration(milliseconds: 80),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 22,
          vertical: compact ? 9 : 14,
        ),
        decoration: ShapeDecoration(
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 6 : 8),
            side: BorderSide(color: Colors.white.withValues(alpha: highlighted ? 0.75 : 0.35)),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ),
          shadows: [
            BoxShadow(
              color: p.shadow.withValues(alpha: p.dark ? 0.5 : 0.2),
              blurRadius: 10,
              offset: Offset(0, pressed ? 1 : 4),
            ),
            if (highlighted)
              BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 22),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: compact ? 15 : 18, color: ink),
              SizedBox(width: compact ? 7 : 10),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: hudStyle(
                  size: compact ? 12 : 14.5,
                  color: ink,
                  letterSpacing: compact ? 1.2 : 1.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A game button that runs [onPressed]. Works with a pointer, Tab + Enter or
/// Space, and screen readers. A null [onPressed] shows it disabled.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color,
    this.icon,
    this.compact = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final IconData? icon;
  final bool compact;
  final String? semanticLabel;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _pressed = false;
  bool _hover = false;
  bool _focus = false;

  void _fire() {
    if (widget.onPressed == null) return;
    HapticFeedback.selectionClick();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final enabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: true,
      onTap: enabled ? _fire : null,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.forbidden,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _fire();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTap: enabled ? _fire : null,
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: _ButtonFace(
              label: widget.label,
              color: widget.color ?? p.coin,
              pressed: _pressed,
              highlighted: _hover || _focus,
              icon: widget.icon,
              compact: widget.compact,
            ),
          ),
        ),
      ),
    );
  }
}

/// A [GameButton] look that opens a link, built on [LinkTarget] so it is a
/// real link for the keyboard and for screen readers.
class GameLinkButton extends StatelessWidget {
  const GameLinkButton({
    super.key,
    required this.label,
    required this.uri,
    this.color,
    this.icon = Icons.open_in_new,
  });

  final String label;
  final Uri uri;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return LinkTarget(
      uri: uri,
      semanticLabel: label,
      builder: (context, highlighted) => _ButtonFace(
        label: label,
        color: color ?? p.coin,
        pressed: false,
        highlighted: highlighted,
        icon: icon,
      ),
    );
  }
}

/// A small inventory slot: one tool, language or fact.
class ItemSlot extends StatelessWidget {
  const ItemSlot(this.label, {super.key, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final c = color ?? p.edge;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.withValues(alpha: p.dark ? 0.14 : 0.1), c.withValues(alpha: 0.04)],
        ),
        border: Border.all(color: c.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: bodyStyle(size: 13, color: p.ink, weight: FontWeight.w500),
      ),
    );
  }
}

/// A short engraved label above a heading, like "WORLD 2" or "PLAYER 1",
/// led by a small gem and a fading rule.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? paletteOf(context).coin;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(width: 6, height: 6, color: c),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(text, style: hudStyle(size: 12.5, color: c, letterSpacing: 2.6)),
        ),
      ],
    );
  }
}

/// The heading block of a section: eyebrow, engraved title and a sentence.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.color,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final phone = isPhone(context);
    final c = color ?? p.coin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow, color: c),
        const SizedBox(height: 16),
        Text(
          title,
          style: displayStyle(
            size: phone ? 30 : 46,
            color: p.ink,
            height: 1.12,
            shadows: p.dark
                ? [Shadow(color: c.withValues(alpha: 0.35), blurRadius: 28)]
                : null,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: 120,
          height: 2,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [c, c.withValues(alpha: 0)]),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(
              subtitle!,
              style: bodyStyle(size: phone ? 16 : 18, color: p.dim, height: 1.6),
            ),
          ),
        ],
      ],
    );
  }
}

/// A section of the page: a full-width band with the content centred and
/// capped at [kMaxContentWidth].
class SectionFrame extends StatelessWidget {
  const SectionFrame({
    super.key,
    required this.child,
    this.background,
    this.backdrop,
  });

  final Widget child;
  final Color? background;

  /// Painted behind the content, edge to edge.
  final Widget? backdrop;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final phone = isPhone(context);
    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: pageGutter(width),
            vertical: phone ? 56 : 104,
          ),
          child: child,
        ),
      ),
    );
    return Container(
      width: double.infinity,
      color: background ?? paletteOf(context).bg,
      child: backdrop == null
          ? content
          : Stack(
              children: [
                Positioned.fill(child: backdrop!),
                content,
              ],
            ),
    );
  }
}

/// A segmented meter like a health or XP bar, each lit segment glowing.
class SegmentMeter extends StatelessWidget {
  const SegmentMeter({
    super.key,
    required this.value,
    required this.color,
    this.segments = 10,
    this.height = 12,
  });

  /// From 0 to 1.
  final double value;
  final Color color;
  final int segments;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final filled = (value.clamp(0.0, 1.0) * segments).round();
    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.inset,
        border: Border.all(color: p.edge.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < segments; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(
                  gradient: i < filled
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color.lerp(color, Colors.white, 0.35)!, color],
                        )
                      : null,
                  color: i < filled ? null : p.faint.withValues(alpha: 0.6),
                  boxShadow: i < filled && p.dark
                      ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 6)]
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Motion --------------------------------------------------------------------

/// Pulses its child gently, like a "press start" prompt. Holds still when the
/// visitor prefers reduced motion.
class Blink extends StatefulWidget {
  const Blink({super.key, required this.child, this.period = 1400});

  final Widget child;
  final int period;

  @override
  State<Blink> createState() => _BlinkState();
}

class _BlinkState extends State<Blink> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.period),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Opacity(
        opacity: 0.45 + 0.55 * (0.5 + 0.5 * math.cos(_c.value * math.pi * 2)),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// A looping clock for backdrops. Gives [builder] a time in seconds; holds at
/// zero under reduced motion.
class Ticking extends StatefulWidget {
  const Ticking({super.key, required this.builder});

  final Widget Function(BuildContext context, double seconds) builder;

  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends State<Ticking> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => widget.builder(context, _c.value * 60),
  );
}

/// Rising embers and drifting haze, for the title screen and the contact
/// shrine. [t] is in seconds.
class EmberPainter extends CustomPainter {
  EmberPainter({required this.t, required this.color, this.count = 70});

  final double t;
  final Color color;
  final int count;

  static final _seeds = () {
    final r = math.Random(17);
    return List.generate(
      160,
      (_) => (
        x: r.nextDouble(),
        speed: 0.025 + r.nextDouble() * 0.06,
        phase: r.nextDouble(),
        size: 0.8 + r.nextDouble() * 2.2,
        sway: r.nextDouble() * math.pi * 2,
      ),
    );
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final s in _seeds.take(count)) {
      final life = (s.phase + t * s.speed) % 1;
      final y = size.height * (1.05 - life * 1.1);
      final x = s.x * size.width + math.sin(t * 0.8 + s.sway) * 18 * life;
      final a = math.sin(life * math.pi);
      paint.color = color.withValues(alpha: 0.75 * a);
      canvas.drawCircle(Offset(x, y), s.size, paint);
      paint.color = color.withValues(alpha: 0.16 * a);
      canvas.drawCircle(Offset(x, y), s.size * 4, paint);
    }
  }

  @override
  bool shouldRepaint(EmberPainter old) => old.t != t || old.color != color;
}

/// Paints a sprite from rows of characters, one character per pixel.
class SpritePainter extends CustomPainter {
  SpritePainter(this.rows, this.colors);

  final List<String> rows;
  final Map<String, Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final w = rows.first.length;
    final h = rows.length;
    final px = math.min(size.width / w, size.height / h);
    final ox = (size.width - px * w) / 2;
    final oy = (size.height - px * h) / 2;
    final paint = Paint();
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final c = colors[rows[y][x]];
        if (c == null) continue;
        paint.color = c;
        canvas.drawRect(
          Rect.fromLTWH(ox + x * px, oy + y * px, px + 0.5, px + 0.5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(SpritePainter old) =>
      old.rows != rows || old.colors != colors;
}
