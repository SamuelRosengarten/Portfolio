import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/palette.dart';

/// A cloth banner on a wall, with the realm's device on it, stirring in the
/// draught. The cloth is recorded once per realm, then shown in thin slices
/// that each sway a little more than the one above.
class WallBanner {
  WallBanner._();

  static final Map<String, ui.Picture> _cloth = {};

  static const double _w = 0.62;
  static const double _h = 1.12;

  static void paint(
    Canvas canvas, {
    required Offset foot,
    required double tile,
    required World? realm,
    required Color color,
    required double time,
    required double phase,
    required (double, double, double) light,
  }) {
    final top = foot - Offset(0, tile * 1.36);
    final cloth = _cloth['${realm?.name}:${color.toARGB32()}'] ??= _record(
      realm,
      color,
    );
    double c(double v) => (v * 0.95).clamp(0.0, 1.0);
    final (r, g, b) = light;
    canvas.save();
    canvas.translate(top.dx, top.dy);
    canvas.scale(tile);
    // Its shadow on the stone behind it.
    canvas.drawRect(
      const Rect.fromLTWH(-_w / 2 + 0.05, 0.06, _w, _h - 0.08),
      Paint()..color = const Color(0x59000000),
    );
    canvas.saveLayer(
      const Rect.fromLTRB(-_w, -0.1, _w, _h + 0.2),
      Paint()
        ..colorFilter = ColorFilter.mode(
          Color.from(alpha: 1, red: c(r), green: c(g), blue: c(b)),
          BlendMode.modulate,
        ),
    );
    const slices = 9;
    for (var i = 0; i < slices; i++) {
      final k = i / slices;
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(
          -_w,
          i == 0 ? -0.1 : (_h + 0.1) * k,
          _w,
          (_h + 0.1) * (i + 1) / slices,
        ),
        doAntiAlias: false,
      );
      canvas.translate(math.sin(time * 1.3 + phase - k * 2.2) * 0.035 * k, 0);
      canvas.drawPicture(cloth);
      canvas.restore();
    }
    canvas.restore();
    canvas.restore();
  }

  /// The cloth at one unit to the tile, hanging down from the origin.
  static ui.Picture _record(World? realm, Color color) {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final shape = Path()
      ..moveTo(-_w / 2, 0)
      ..lineTo(_w / 2, 0)
      ..lineTo(_w / 2, _h * 0.86)
      ..lineTo(0, _h)
      ..lineTo(-_w / 2, _h * 0.86)
      ..close();
    const box = Rect.fromLTWH(-_w / 2, 0, _w, _h);
    final deep = Color.lerp(color, const Color(0xFF0A0610), 0.55)!;
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [deep, Color.lerp(deep, Colors.black, 0.4)!],
        ).createShader(box),
    );
    // Folds.
    canvas.save();
    canvas.clipPath(shape);
    for (var i = 0; i < 4; i++) {
      final fold = Rect.fromLTWH(
        -_w / 2 + _w * (0.16 + i * 0.23) - 0.05,
        0,
        0.1,
        _h,
      );
      canvas.drawRect(
        fold,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x00000000), Color(0x55000000), Color(0x22FFFFFF)],
          ).createShader(fold),
      );
    }
    canvas.restore();
    const gold = Color(0xFFD9A94E);
    final inner = Matrix4.identity()
      ..translateByDouble(0, 0.045, 0, 1)
      ..scaleByDouble(0.84, 0.9, 1, 1);
    canvas.drawPath(
      shape.transform(inner.storage),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.028
        ..color = gold,
    );
    realmDevice(canvas, realm, const Offset(0, 0.44), 0.17, gold);
    // The rod.
    const rod = Rect.fromLTWH(-_w / 2 - 0.06, -0.045, _w + 0.12, 0.06);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rod, const Radius.circular(0.03)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9A7A48), Color(0xFF3A2A18)],
        ).createShader(rod),
    );
    return rec.endRecording();
  }
}

/// Each realm's device: a network for Synapse OS, an hourglass for Shared
/// Centuries, a maple leaf for Across Canada, an alef for Alef Delve and the
/// site's own diamond for the hall.
void realmDevice(Canvas canvas, World? realm, Offset c, double r, Color color) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.17
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;
  final fill = Paint()..color = color;
  Offset at(double x, double y) => c + Offset(x, y) * r;
  Path shape(List<(double, double)> points) {
    final path = Path();
    for (final (i, (x, y)) in points.indexed) {
      final p = at(x, y);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  switch (realm) {
    case World.synapse:
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + i * math.pi * 2 / 5;
        final p = at(math.cos(a), math.sin(a));
        canvas.drawLine(c, p, line);
        canvas.drawCircle(p, r * 0.2, fill);
      }
      canvas.drawCircle(c, r * 0.32, fill);
    case World.centuries:
      canvas.drawPath(
        shape(const [(-0.75, -1), (0.75, -1), (-0.75, 1), (0.75, 1)]),
        line,
      );
      canvas.drawPath(
        shape(const [(-0.42, 0.86), (0.42, 0.86), (0, 0.3)]),
        fill,
      );
    case World.canada:
      canvas.drawPath(mapleLeaf(c, r * 1.1), fill);
    case World.alef:
      Path stroke(
        double x0,
        double y0,
        double cx,
        double cy,
        double x,
        double y,
      ) {
        final a = at(x0, y0);
        final q = at(cx, cy);
        final b = at(x, y);
        return Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(q.dx, q.dy, b.dx, b.dy);
      }

      final brush = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.square
        ..color = color;
      canvas.drawLine(
        at(-0.7, -0.75),
        at(0.7, 0.75),
        brush..strokeWidth = r * 0.34,
      );
      brush.strokeWidth = r * 0.26;
      canvas.drawPath(stroke(0.68, -0.8, 0.75, -0.2, 0.22, 0.05), brush);
      canvas.drawPath(stroke(-0.68, 0.8, -0.8, 0.15, -0.25, -0.1), brush);
    case null:
      canvas.drawPath(shape(const [(0, -1), (1, 0), (0, 1), (-1, 0)]), line);
      canvas.drawPath(
        shape(const [(0, -0.42), (0.42, 0), (0, 0.42), (-0.42, 0)]),
        fill,
      );
  }
}

/// A maple leaf centred on [c], about [r] from its middle to its tips.
Path mapleLeaf(Offset c, double r) {
  // The right half, from the top point to the stem; the left is its mirror.
  const half = [
    (0.0, -1.0), (0.18, -0.64), (0.40, -0.74), (0.32, -0.26), //
    (0.60, -0.52), (0.66, -0.36), (0.98, -0.40), (0.86, -0.08), //
    (0.98, 0.02), (0.50, 0.40), (0.56, 0.58), (0.06, 0.50), (0.05, 1.0),
  ];
  final path = Path();
  for (final (i, (x, y)) in half.indexed) {
    final p = c + Offset(x, y) * r;
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  for (final (x, y) in half.reversed) {
    path.lineTo(c.dx - x * r, c.dy + y * r);
  }
  return path..close();
}
