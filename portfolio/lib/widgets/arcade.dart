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

/// The display face (Jersey 15), for titles and names: pixel letters that can
/// still be told apart when they are small. It is narrow and low, so it is
/// set larger than its nominal size, and it comes in one weight.
TextStyle displayStyle({
  required double size,
  required Color color,
  double? height,
  double letterSpacing = 0.5,
  List<Shadow>? shadows,
}) => GoogleFonts.jersey15(
  fontSize: size * 1.3,
  color: color,
  height: height ?? 1,
  letterSpacing: letterSpacing,
  fontWeight: FontWeight.w400,
  shadows: shadows,
);

/// The HUD face: the same letters, for short labels, buttons and readouts.
TextStyle hudStyle({
  required double size,
  required Color color,
  double? height,
  double letterSpacing = 1.2,
  List<Shadow>? shadows,
}) => GoogleFonts.jersey15(
  fontSize: size * 1.36,
  color: color,
  height: height ?? 1.1,
  letterSpacing: letterSpacing * 0.5,
  fontWeight: FontWeight.w400,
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

/// A flat box drawn from square blocks: a dark outline, a band of trim lit
/// along its top, and corners with a block bitten out of them.
class PixelBox extends Decoration {
  const PixelBox({
    required this.fill,
    required this.trim,
    this.block = 2,
    this.lift = 2,
    this.pressed = false,
    this.raised = false,
  });

  final Color fill;
  final Color trim;

  /// The size of one block, in logical pixels.
  final double block;

  /// How many blocks of shadow it throws.
  final double lift;

  /// For buttons: [raised] shades the fill's lower edge so it stands proud,
  /// and [pressed] turns that over.
  final bool raised;
  final bool pressed;

  @override
  EdgeInsetsGeometry get padding => EdgeInsets.zero;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _PixelBoxPainter(this);

  @override
  Path getClipPath(Rect rect, TextDirection textDirection) =>
      Path()..addRect(rect);

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      true;

  PixelBox _lerp(PixelBox to, double t) => PixelBox(
    fill: Color.lerp(fill, to.fill, t)!,
    trim: Color.lerp(trim, to.trim, t)!,
    block: to.block,
    lift: to.lift,
    raised: to.raised,
    pressed: to.pressed,
  );

  @override
  Decoration? lerpFrom(Decoration? a, double t) =>
      a is PixelBox ? a._lerp(this, t) : super.lerpFrom(a, t);

  @override
  Decoration? lerpTo(Decoration? b, double t) =>
      b is PixelBox ? _lerp(b, t) : super.lerpTo(b, t);

  @override
  bool operator ==(Object other) =>
      other is PixelBox &&
      other.fill == fill &&
      other.trim == trim &&
      other.block == block &&
      other.lift == lift &&
      other.raised == raised &&
      other.pressed == pressed;

  @override
  int get hashCode => Object.hash(fill, trim, block, lift, raised, pressed);
}

class _PixelBoxPainter extends BoxPainter {
  _PixelBoxPainter(this.box);

  final PixelBox box;

  static const _ink = Color(0xFF140C1C);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;
    final b = box.block;
    final r = Rect.fromLTRB(
      offset.dx.roundToDouble(),
      offset.dy.roundToDouble(),
      (offset.dx + size.width).roundToDouble(),
      (offset.dy + size.height).roundToDouble(),
    );
    final paint = Paint()..isAntiAlias = false;

    // A box with [n] blocks missing from each corner.
    void notched(Rect q, double n, Color c) {
      paint.color = c;
      canvas
        ..drawRect(
          Rect.fromLTRB(q.left + n, q.top, q.right - n, q.bottom),
          paint,
        )
        ..drawRect(
          Rect.fromLTRB(q.left, q.top + n, q.left + n, q.bottom - n),
          paint,
        )
        ..drawRect(
          Rect.fromLTRB(q.right - n, q.top + n, q.right, q.bottom - n),
          paint,
        );
    }

    if (box.lift > 0) {
      notched(r.translate(0, b * box.lift), b, const Color(0x66080410));
    }
    notched(r, b, _ink);
    notched(r.deflate(b), b, box.trim);
    // The trim catches the light along the top and loses it along the foot.
    final t = r.deflate(b);
    paint.color = Color.lerp(box.trim, Colors.white, 0.45)!;
    canvas.drawRect(
      Rect.fromLTWH(t.left + b, t.top, t.width - b * 2, b),
      paint,
    );
    paint.color = Color.lerp(box.trim, _ink, 0.45)!;
    canvas.drawRect(
      Rect.fromLTWH(t.left + b, t.bottom - b, t.width - b * 2, b),
      paint,
    );
    final f = r.deflate(b * 2);
    if (f.width <= 0 || f.height <= 0) return;
    paint.color = box.fill;
    canvas.drawRect(f, paint);
    if (box.raised) {
      paint.color = Color.lerp(
        box.fill,
        box.pressed ? _ink : Colors.white,
        0.35,
      )!;
      canvas.drawRect(Rect.fromLTWH(f.left, f.top, f.width, b), paint);
      paint.color = Color.lerp(
        box.fill,
        box.pressed ? Colors.white : _ink,
        box.pressed ? 0.12 : 0.32,
      )!;
      canvas.drawRect(Rect.fromLTWH(f.left, f.bottom - b, f.width, b), paint);
    }
  }
}

/// A small dark [PixelBox] for readouts over a game.
class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.trim = const Color(0xFF8A6A4E),
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final Color trim;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: PixelBox(fill: const Color(0xF0241A30), trim: trim),
    child: child,
  );
}

/// A panel: a flat plate in a pixel frame, with a stud in each corner.
class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.child,
    this.color,
    this.edgeColor,
    this.glow,
    this.padding = const EdgeInsets.all(22),
    this.shadow = 8,
  });

  final Widget child;
  final Color? color;

  /// The trim colour. Defaults to gold.
  final Color? edgeColor;

  /// A trim in this colour, for the panel that matters most.
  final Color? glow;
  final EdgeInsetsGeometry padding;

  /// How far the panel seems to float. Zero removes the drop shadow.
  final double shadow;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final trim = edgeColor ?? glow ?? p.edge;
    return Container(
      decoration: PixelBox(
        fill: color ?? p.panel,
        trim: Color.lerp(trim, p.panel, 0.12)!,
        block: 3,
        lift: shadow > 0 ? 2 : 0,
      ),
      foregroundDecoration: _Studs(trim),
      padding: padding,
      child: child,
    );
  }
}

class _Studs extends Decoration {
  const _Studs(this.color);

  final Color color;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _StudPainter(color);
}

class _StudPainter extends BoxPainter {
  _StudPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final r = (offset & size).deflate(9);
    final paint = Paint()..isAntiAlias = false;
    for (final (x, y) in [
      (r.left, r.top),
      (r.right - 6, r.top),
      (r.left, r.bottom - 6),
      (r.right - 6, r.bottom - 6),
    ]) {
      final at = Offset(x.roundToDouble(), y.roundToDouble());
      canvas
        ..drawRect(
          at & const Size(6, 6),
          paint..color = Color.lerp(color, const Color(0xFF140C1C), 0.35)!,
        )
        ..drawRect(
          at & const Size(3, 3),
          paint..color = Color.lerp(color, Colors.white, 0.45)!,
        );
    }
  }
}

/// The look shared by [GameButton] and [GameLinkButton]: a raised block in the
/// accent colour. Its frame turns white when hovered or focused, and it sinks
/// while pressed.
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
    return Transform.translate(
      offset: Offset(0, pressed ? 2 : 0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 22,
          vertical: compact ? 9 : 14,
        ),
        decoration: PixelBox(
          fill: Color.lerp(color, Colors.white, highlighted ? 0.2 : 0)!,
          trim: highlighted
              ? Colors.white
              : Color.lerp(color, const Color(0xFF140C1C), 0.35)!,
          raised: true,
          pressed: pressed,
          lift: pressed ? 0 : 1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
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
    this.compact = false,
  });

  final String label;
  final Uri uri;
  final Color? color;
  final IconData? icon;
  final bool compact;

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
        compact: compact,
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
        color: c.withValues(alpha: p.dark ? 0.12 : 0.08),
        border: Border.all(color: c.withValues(alpha: 0.55), width: 2),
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
          child: Text(
            text,
            style: hudStyle(size: 12.5, color: c, letterSpacing: 2.6),
          ),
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
                ? const [Shadow(color: Color(0xFF140C1C), offset: Offset(3, 3))]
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
              style: bodyStyle(
                size: phone ? 16 : 18,
                color: p.dim,
                height: 1.6,
              ),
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
    this.tight = false,
  });

  final Widget child;
  final Color? background;

  /// Painted behind the content, edge to edge.
  final Widget? backdrop;

  /// Less air above and below, for a window rather than a page.
  final bool tight;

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
            vertical: phone ? 44 : (tight ? 48 : 104),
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
                          colors: [
                            Color.lerp(color, Colors.white, 0.35)!,
                            color,
                          ],
                        )
                      : null,
                  color: i < filled ? null : p.faint.withValues(alpha: 0.6),
                  boxShadow: i < filled && p.dark
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.45),
                            blurRadius: 6,
                          ),
                        ]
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
