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
/// title screen can fill exactly one window.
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

/// The pixel face, for short labels, HUD readouts, buttons and titles.
TextStyle pixelStyle({
  required double size,
  required Color color,
  double? height,
  double letterSpacing = 0,
  List<Shadow>? shadows,
}) => GoogleFonts.pressStart2p(
  fontSize: size,
  color: color,
  height: height ?? 1.5,
  letterSpacing: letterSpacing,
  shadows: shadows,
  // The pixel face ships an "fi" ligature drawn at a different size.
  fontFeatures: const [FontFeature.disable('liga')],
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

/// A chunky game panel: solid fill, thick outline and a hard offset shadow
/// with no blur. Every block of text on the site sits on one of these.
class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.color,
    this.edgeColor,
    this.padding = const EdgeInsets.all(20),
    this.shadow = 8,
    this.edge = 4,
  });

  final Widget child;
  final Color? color;
  final Color? edgeColor;
  final EdgeInsetsGeometry padding;
  final double shadow;
  final double edge;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return Container(
      margin: EdgeInsets.only(right: shadow, bottom: shadow),
      decoration: BoxDecoration(
        color: color ?? p.panel,
        border: Border.all(color: edgeColor ?? p.edge, width: edge),
        boxShadow: [
          if (shadow > 0)
            BoxShadow(color: p.shadow, offset: Offset(shadow, shadow)),
        ],
      ),
      padding: padding,
      child: child,
    );
  }
}

/// The look shared by [PixelButton] and [PixelLinkButton]: a filled block that
/// sinks into its shadow while pressed, and lifts when hovered or focused.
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
    final depth = pressed ? 1.0 : (highlighted ? 7.0 : 5.0);
    final ink = p.onFill(color);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 70),
      margin: EdgeInsets.only(
        left: 5 - depth.clamp(0, 5),
        top: 5 - depth.clamp(0, 5),
        right: depth,
        bottom: depth,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 18,
        vertical: compact ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: highlighted ? Color.lerp(color, Colors.white, 0.18) : color,
        border: Border.all(color: p.edge, width: 3),
        boxShadow: [BoxShadow(color: p.shadow, offset: Offset(depth, depth))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 14 : 16, color: ink),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: pixelStyle(size: compact ? 9 : 11, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// A game button that runs [onPressed]. Works with a pointer, Tab + Enter or
/// Space, and screen readers. A null [onPressed] shows it disabled.
class PixelButton extends StatefulWidget {
  const PixelButton({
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
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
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
              color: widget.color ?? p.pink,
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

/// A [PixelButton] look that opens a link, built on [LinkTarget] so it is a
/// real link for the keyboard and for screen readers.
class PixelLinkButton extends StatelessWidget {
  const PixelLinkButton({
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
        color: color ?? p.pink,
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
    final c = color ?? p.dim;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.inset,
        border: Border.all(color: c, width: 2),
      ),
      child: Text(label, style: pixelStyle(size: 8, color: p.ink)),
    );
  }
}

/// A short pixel label above a heading, like "WORLD 2" or "PLAYER 1".
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: pixelStyle(
      size: 10,
      color: color ?? paletteOf(context).coin,
      letterSpacing: 1,
    ),
  );
}

/// The heading block of a section: eyebrow, pixel title and a sentence.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow, color: color),
        const SizedBox(height: 14),
        Text(
          title,
          style: pixelStyle(
            size: phone ? 20 : 30,
            color: p.ink,
            height: 1.4,
            shadows: [
              Shadow(color: color ?? p.pink, offset: const Offset(3, 3)),
            ],
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(
              subtitle!,
              style: bodyStyle(size: phone ? 16 : 18, color: p.dim, height: 1.55),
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

  /// Painted behind the content, edge to edge (a starfield, a grid).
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
            vertical: phone ? 56 : 96,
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

/// A segmented meter like a health or XP bar.
class SegmentMeter extends StatelessWidget {
  const SegmentMeter({
    super.key,
    required this.value,
    required this.color,
    this.segments = 10,
    this.height = 14,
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
        border: Border.all(color: p.edge, width: 2),
      ),
      child: Row(
        children: [
          for (var i = 0; i < segments; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                color: i < filled ? color : p.faint.withValues(alpha: 0.5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Motion --------------------------------------------------------------------

/// Blinks its child on and off like an arcade attract screen. Holds still when
/// the visitor prefers reduced motion.
class Blink extends StatefulWidget {
  const Blink({super.key, required this.child, this.period = 1100});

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
      builder: (context, child) =>
          Opacity(opacity: _c.value < 0.62 ? 1 : 0.15, child: child),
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

/// Night: twinkling square stars drifting sideways. Day: drifting pixel clouds.
class SkyPainter extends CustomPainter {
  SkyPainter({required this.t, required this.palette, this.density = 1});

  final double t;
  final AppPalette palette;
  final double density;

  static final _stars = () {
    final r = math.Random(7);
    return List.generate(
      140,
      (_) => (
        x: r.nextDouble(),
        y: r.nextDouble(),
        s: r.nextDouble() < 0.18 ? 4.0 : 2.0,
        phase: r.nextDouble() * math.pi * 2,
        speed: 0.6 + r.nextDouble() * 1.8,
        tint: r.nextInt(9),
      ),
    );
  }();

  static final _clouds = () {
    final r = math.Random(3);
    return List.generate(
      7,
      (_) => (
        x: r.nextDouble(),
        y: 0.05 + r.nextDouble() * 0.45,
        w: 3 + r.nextInt(4),
        speed: 0.004 + r.nextDouble() * 0.006,
      ),
    );
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    if (palette.dark) {
      final count = (_stars.length * density).round();
      for (final s in _stars.take(count)) {
        final x = ((s.x + t * 0.002 * s.speed) % 1) * size.width;
        final y = s.y * size.height;
        final a = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * s.speed + s.phase));
        paint.color = (s.tint == 0 ? palette.cyan : (s.tint == 1 ? palette.pink : palette.ink))
            .withValues(alpha: a);
        canvas.drawRect(Rect.fromLTWH(x.floorToDouble(), y.floorToDouble(), s.s, s.s), paint);
      }
    } else {
      paint.color = Colors.white.withValues(alpha: 0.9);
      for (final c in _clouds) {
        final unit = (size.width / 90).clamp(6.0, 14.0);
        final w = c.w * unit * 3;
        final x = ((c.x + t * c.speed) % 1.3 - 0.15) * size.width;
        final y = c.y * size.height;
        canvas.drawRect(Rect.fromLTWH(x, y + unit, w, unit * 2), paint);
        canvas.drawRect(Rect.fromLTWH(x + unit * 2, y, w - unit * 4, unit), paint);
        canvas.drawRect(Rect.fromLTWH(x + unit * 3, y - unit, unit * 4, unit), paint);
      }
    }
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.t != t || old.palette.dark != palette.dark;
}

/// Two layers of stepped pixel mountains along the bottom edge.
class MountainsPainter extends CustomPainter {
  MountainsPainter({required this.palette, this.shift = 0});

  final AppPalette palette;
  final double shift;

  static const _far = [6, 8, 11, 9, 13, 10, 7, 12, 15, 11, 8, 10, 14, 9, 7, 11, 13, 8];
  static const _near = [4, 5, 3, 6, 4, 3, 5, 7, 4, 3, 5, 4, 6, 3, 4, 5, 3, 4];

  @override
  void paint(Canvas canvas, Size size) {
    final far = palette.dark ? const Color(0xFF221A4D) : const Color(0xFF7FB6E8);
    final near = palette.dark ? const Color(0xFF18123A) : const Color(0xFF4E8F5A);
    void layer(List<int> heights, Color color, double unit, double offset) {
      final paint = Paint()..color = color;
      final colW = size.width / (heights.length - 1);
      for (var i = 0; i < heights.length; i++) {
        final h = heights[i] * unit;
        final x = i * colW - offset % colW;
        canvas.drawRect(Rect.fromLTWH(x, size.height - h, colW + 1, h), paint);
      }
    }

    final unit = size.height / 16;
    layer(_far, far, unit, shift * 0.3);
    layer(_near, near, unit, shift);
  }

  @override
  bool shouldRepaint(MountainsPainter old) =>
      old.palette.dark != palette.dark || old.shift != shift;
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

/// Builds sprite rows from left halves, mirrored to the right.
List<String> mirrored(List<String> halves) =>
    [for (final h in halves) h + h.split('').reversed.join()];
