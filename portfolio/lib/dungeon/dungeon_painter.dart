import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/palette.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';

/// The pictures the dungeon draws with. Any of them may still be loading, in
/// which case a simple shape stands in.
class DungeonArt {
  ui.Image? hero;
  ui.Image? sage;
  ui.Image? bug;
  ui.Image? wisp;
  final Map<World, ui.Image> portals = {};
}

/// The floor and walls never change, so they are recorded once per tile size
/// and theme and replayed every frame.
class _StaticLayer {
  _StaticLayer(this.tile, this.dark, this.picture);
  final double tile;
  final bool dark;
  final ui.Picture picture;
}

_StaticLayer? _cache;

/// Paints one frame of the dungeon: the stone, everything standing on it,
/// the particles, and then the darkness with the lights cut out of it.
class DungeonPainter extends CustomPainter {
  DungeonPainter({
    required this.engine,
    required this.art,
    required this.palette,
    required this.tile,
    required this.visited,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final DungeonEngine engine;
  final DungeonArt art;
  final AppPalette palette;
  final double tile;
  final Set<World> visited;

  DungeonMap get map => engine.map;
  double get t => engine.time;

  @override
  void paint(Canvas canvas, Size size) {
    final T = tile;
    final full = Offset.zero & size;
    canvas.clipRect(full);
    canvas.drawRect(full, Paint()..color = const Color(0xFF050409));

    var shake = Offset.zero;
    if (engine.shake > 0) {
      final r = math.Random((t * 1000).floor());
      shake = Offset(
        (r.nextDouble() - 0.5) * engine.shake * T * 2,
        (r.nextDouble() - 0.5) * engine.shake * T * 2,
      );
    }
    final cam = engine.camera;
    final origin = Offset(-cam.dx * T, -cam.dy * T) + shake;

    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.drawPicture(_staticLayer(T).picture);
    _floorGlow(canvas);
    _drawables(canvas, size, origin);
    _particles(canvas);
    canvas.restore();

    _lighting(canvas, size, origin);
    _vignette(canvas, size);
  }

  // Static layer ---------------------------------------------------------------

  _StaticLayer _staticLayer(double T) {
    final c = _cache;
    if (c != null && c.tile == T && c.dark == palette.dark) return c;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    _paintStatic(canvas, T);
    final layer = _StaticLayer(T, palette.dark, rec.endRecording());
    _cache = layer;
    return layer;
  }

  Color _roomTint(Cell c) {
    final w = worldOfRoom(map.roomAt(c));
    if (w == null) return const Color(0x00000000);
    return palette.world(w);
  }

  void _paintStatic(Canvas canvas, double T) {
    final base = palette.dark
        ? const Color(0xFF2B2632)
        : const Color(0xFF433C4A);
    final gap = Paint()..color = const Color(0xFF141118);
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, T * 0.022);

    for (var y = 0; y < DungeonMap.height; y++) {
      for (var x = 0; x < DungeonMap.width; x++) {
        final c = Cell(x, y);
        if (!map.isFloor(c)) continue;
        final r = math.Random(x * 92821 + y * 68917 + 7);
        final rect = Rect.fromLTWH(x * T, y * T, T, T);
        canvas.drawRect(rect, gap);
        final tint = _roomTint(c);
        var stone = Color.lerp(base, tint, tint.a == 0 ? 0 : 0.09)!;
        final pattern = r.nextInt(4);
        final g = T * 0.035;
        final stones = <Rect>[
          if (pattern == 0) rect.deflate(g),
          if (pattern == 1) ...[
            Rect.fromLTWH(x * T + g, y * T + g, T - 2 * g, T / 2 - 1.5 * g),
            Rect.fromLTWH(
              x * T + g,
              y * T + T / 2 + g / 2,
              T - 2 * g,
              T / 2 - 1.5 * g,
            ),
          ],
          if (pattern == 2) ...[
            Rect.fromLTWH(x * T + g, y * T + g, T * 0.6 - 1.5 * g, T - 2 * g),
            Rect.fromLTWH(
              x * T + T * 0.6 + g / 2,
              y * T + g,
              T * 0.4 - 1.5 * g,
              T - 2 * g,
            ),
          ],
          if (pattern == 3)
            for (var i = 0; i < 4; i++)
              Rect.fromLTWH(
                x * T + (i % 2) * T / 2 + g * (i % 2 == 0 ? 1 : 0.5),
                y * T + (i ~/ 2) * T / 2 + g * (i ~/ 2 == 0 ? 1 : 0.5),
                T / 2 - 1.5 * g,
                T / 2 - 1.5 * g,
              ),
        ];
        for (final s in stones) {
          final j = (r.nextDouble() - 0.5) * 0.12;
          stone = Color.lerp(base, tint, tint.a == 0 ? 0 : 0.09)!;
          final shade = j > 0
              ? Color.lerp(stone, Colors.white, j)!
              : Color.lerp(stone, Colors.black, -j)!;
          fill.color = shade;
          final rr = RRect.fromRectAndRadius(s, Radius.circular(T * 0.04));
          canvas.drawRRect(rr, fill);
          // Light from the top-left, shadow on the bottom-right.
          line.color = Colors.white.withValues(alpha: 0.07);
          canvas.drawLine(
            s.topLeft + Offset(1, 1),
            s.topRight + Offset(-1, 1),
            line,
          );
          canvas.drawLine(
            s.topLeft + Offset(1, 1),
            s.bottomLeft + Offset(1, -1),
            line,
          );
          line.color = Colors.black.withValues(alpha: 0.28);
          canvas.drawLine(
            s.bottomLeft + Offset(1, -1),
            s.bottomRight + Offset(-1, -1),
            line,
          );
        }
        if (r.nextDouble() < 0.14) {
          final crack = Path()
            ..moveTo(x * T + r.nextDouble() * T, y * T + r.nextDouble() * T);
          for (var i = 0; i < 3; i++) {
            crack.relativeLineTo(
              (r.nextDouble() - 0.5) * T * 0.4,
              (r.nextDouble() - 0.5) * T * 0.4,
            );
          }
          line.color = Colors.black.withValues(alpha: 0.35);
          canvas.drawPath(crack, line);
        }
        if (r.nextDouble() < 0.1) {
          fill.color = const Color(0xFF4F6B3A).withValues(alpha: 0.22);
          for (var i = 0; i < 4; i++) {
            canvas.drawCircle(
              Offset(x * T + r.nextDouble() * T, y * T + r.nextDouble() * T),
              T * (0.03 + r.nextDouble() * 0.05),
              fill,
            );
          }
        }
      }
    }

    _carpet(canvas, T);
    _sigils(canvas, T);

    // Walls: a dark top, and a brick face wherever the floor below shows it.
    for (var y = 0; y < DungeonMap.height; y++) {
      for (var x = 0; x < DungeonMap.width; x++) {
        final c = Cell(x, y);
        if (map.isFloor(c) || !_touchesFloor(c)) continue;
        _wall(canvas, c, T);
      }
    }

    // Soft shadow where the floor meets a wall.
    for (var y = 0; y < DungeonMap.height; y++) {
      for (var x = 0; x < DungeonMap.width; x++) {
        final c = Cell(x, y);
        if (!map.isFloor(c)) continue;
        final rect = Rect.fromLTWH(x * T, y * T, T, T);
        void shadow(Rect r, Alignment from, Alignment to, double a) {
          canvas.drawRect(
            r,
            Paint()
              ..shader = LinearGradient(
                begin: from,
                end: to,
                colors: [
                  Colors.black.withValues(alpha: a),
                  Colors.black.withValues(alpha: 0),
                ],
              ).createShader(r),
          );
        }

        if (!map.isFloor(Cell(x, y - 1))) {
          shadow(
            Rect.fromLTWH(rect.left, rect.top, T, T * 0.55),
            Alignment.topCenter,
            Alignment.bottomCenter,
            0.55,
          );
        }
        if (!map.isFloor(Cell(x - 1, y))) {
          shadow(
            Rect.fromLTWH(rect.left, rect.top, T * 0.3, T),
            Alignment.centerLeft,
            Alignment.centerRight,
            0.4,
          );
        }
        if (!map.isFloor(Cell(x + 1, y))) {
          shadow(
            Rect.fromLTWH(rect.right - T * 0.3, rect.top, T * 0.3, T),
            Alignment.centerRight,
            Alignment.centerLeft,
            0.4,
          );
        }
      }
    }
  }

  bool _touchesFloor(Cell c) {
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (map.isFloor(Cell(c.x + dx, c.y + dy))) return true;
      }
    }
    return false;
  }

  void _wall(Canvas canvas, Cell c, double T) {
    final x = c.x * T;
    final y = c.y * T;
    final r = math.Random(c.x * 31337 + c.y * 7331);
    final top = palette.dark
        ? const Color(0xFF16131C)
        : const Color(0xFF26212C);
    canvas.drawRect(Rect.fromLTWH(x, y, T, T), Paint()..color = top);
    // Speckle on the top so it is not flat.
    final speck = Paint()..color = Colors.white.withValues(alpha: 0.025);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(x + r.nextDouble() * T, y + r.nextDouble() * T),
        T * 0.03,
        speck,
      );
    }
    final rim = Paint()
      ..color = const Color(0xFF3A3343)
      ..strokeWidth = math.max(1, T * 0.03);
    if (map.isFloor(Cell(c.x - 1, c.y))) {
      canvas.drawLine(Offset(x, y), Offset(x, y + T), rim);
    }
    if (map.isFloor(Cell(c.x + 1, c.y))) {
      canvas.drawLine(Offset(x + T, y), Offset(x + T, y + T), rim);
    }
    if (map.isFloor(Cell(c.x, c.y - 1))) {
      canvas.drawLine(Offset(x, y), Offset(x + T, y), rim);
    }

    if (!map.isFloor(Cell(c.x, c.y + 1))) return;

    // The brick face, seen from slightly above.
    final faceTop = y + T * 0.36;
    final faceH = T * 0.64;
    final rows = 4;
    final rowH = faceH / rows;
    final brick = Paint();
    canvas.drawRect(
      Rect.fromLTWH(x, faceTop, T, faceH),
      Paint()..color = const Color(0xFF1A161F),
    );
    for (var row = 0; row < rows; row++) {
      final off = row.isOdd ? T / 4 : 0.0;
      for (var i = -1; i < 3; i++) {
        final bx = x + i * T / 2 + off;
        final rect = Rect.fromLTWH(
          bx + 1,
          faceTop + row * rowH + 1,
          T / 2 - 2,
          rowH - 2,
        ).intersect(Rect.fromLTWH(x, faceTop, T, faceH));
        if (rect.width <= 0) continue;
        final j = r.nextDouble();
        brick.color = Color.lerp(
          const Color(0xFF3E3646),
          const Color(0xFF2E2835),
          j,
        )!;
        canvas.drawRect(rect, brick);
      }
    }
    final faceRect = Rect.fromLTWH(x, faceTop, T, faceH);
    canvas.drawRect(
      faceRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.06),
            Colors.black.withValues(alpha: 0.45),
          ],
        ).createShader(faceRect),
    );
    canvas.drawLine(
      Offset(x, faceTop),
      Offset(x + T, faceTop),
      Paint()
        ..color = const Color(0xFF5B5166)
        ..strokeWidth = math.max(1.5, T * 0.035),
    );
  }

  void _carpet(Canvas canvas, double T) {
    final a = map.carpet;
    final rect = Rect.fromLTRB(
      (a.left - 0.2) * T,
      (a.top) * T,
      (a.right + 1.2) * T,
      (a.bottom + 1) * T,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF4A1020), Color(0xFF6E1A2E), Color(0xFF4A1020)],
        ).createShader(rect),
    );
    final trim = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFB88A3E)
      ..strokeWidth = T * 0.04;
    canvas.drawRect(rect.deflate(T * 0.09), trim);
    trim.strokeWidth = T * 0.015;
    canvas.drawRect(rect.deflate(T * 0.17), trim);
    // A repeating diamond down the middle.
    final diamond = Paint()
      ..color = const Color(0xFFB88A3E).withValues(alpha: 0.55);
    for (var y = a.top; y <= a.bottom; y++) {
      final cx = rect.center.dx;
      final cy = (y + 0.5) * T;
      final d = T * 0.16;
      canvas.drawPath(
        Path()
          ..moveTo(cx, cy - d)
          ..lineTo(cx + d * 0.7, cy)
          ..lineTo(cx, cy + d)
          ..lineTo(cx - d * 0.7, cy)
          ..close(),
        diamond,
      );
    }
  }

  void _sigils(Canvas canvas, double T) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = T * 0.03;
    for (final prop in map.props) {
      if (prop.kind != PropKind.portal && prop.kind != PropKind.crystal) {
        continue;
      }
      final c = Offset((prop.at.x + 0.5) * T, (prop.at.y + 0.75) * T);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: T * 2.3, height: T * 1.15),
        p,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: T * 1.9, height: T * 0.92),
        p,
      );
      for (var i = 0; i < 12; i++) {
        final a = i / 12 * math.pi * 2;
        final o = c + Offset(math.cos(a) * T * 1.05, math.sin(a) * T * 0.52);
        canvas.drawLine(o, o + Offset(0, -T * 0.05), p);
      }
    }
  }

  // Dynamic --------------------------------------------------------------------

  void _floorGlow(Canvas canvas) {
    final T = tile;
    for (final prop in map.props) {
      if (prop.kind != PropKind.portal && prop.kind != PropKind.crystal) {
        continue;
      }
      final color = prop.world != null
          ? palette.world(prop.world!)
          : palette.pink;
      final c = Offset((prop.at.x + 0.5) * T, (prop.at.y + 0.75) * T);
      final pulse = 0.55 + 0.25 * math.sin(t * 2 + prop.at.x);
      final rect = Rect.fromCenter(center: c, width: T * 2.6, height: T * 1.3);
      canvas.drawOval(
        rect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.35 * pulse),
              color.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
      // The ring of runes lights up in the world's colour.
      final runes = Paint()
        ..color = color.withValues(alpha: 0.5 * pulse)
        ..strokeWidth = T * 0.035
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 12; i++) {
        final a = i / 12 * math.pi * 2 + t * 0.25;
        final o = c + Offset(math.cos(a) * T * 1.05, math.sin(a) * T * 0.52);
        canvas.drawLine(o, o + Offset(0, -T * 0.06), runes);
      }
    }
  }

  void _drawables(Canvas canvas, Size size, Offset origin) {
    final T = tile;
    final view = Rect.fromLTWH(
      -origin.dx / T - 2,
      -origin.dy / T - 2,
      size.width / T + 4,
      size.height / T + 4,
    );
    final items = <(double, void Function())>[];

    for (final prop in map.props) {
      if (!view.contains(Offset(prop.at.x.toDouble(), prop.at.y.toDouble()))) {
        continue;
      }
      items.add((prop.at.y + 0.9, () => _prop(canvas, prop)));
    }
    for (final c in engine.coins) {
      if (!view.contains(Offset(c.x.toDouble(), c.y.toDouble()))) continue;
      items.add((c.y + 0.6, () => _coin(canvas, c)));
    }
    for (final b in engine.bugs) {
      if (!b.alive && b.dying > 0.5) continue;
      items.add((b.pos.dy + 0.85, () => _bug(canvas, b)));
    }
    for (final torch in map.torches) {
      if (!view.contains(Offset(torch.x.toDouble(), torch.y.toDouble()))) {
        continue;
      }
      items.add((torch.y + 0.95, () => _torch(canvas, torch)));
    }
    items.add((engine.player.pos.dy + 0.88, () => _player(canvas)));
    items.sort((a, b) => a.$1.compareTo(b.$1));
    for (final i in items) {
      i.$2();
    }
    _wisp(canvas);
  }

  void _shadow(Canvas canvas, Offset feet, double w, [double a = 0.5]) {
    final T = tile;
    final rect = Rect.fromCenter(
      center: feet,
      width: w * T,
      height: w * T * 0.32,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: a),
            Colors.black.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  void _image(
    Canvas canvas,
    ui.Image img,
    Offset feet,
    double height, {
    bool flip = false,
    double opacity = 1,
    double tilt = 0,
    double scale = 1,
  }) {
    final T = tile;
    final h = height * T * scale;
    final w = h * img.width / img.height;
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    if (tilt != 0) canvas.rotate(tilt);
    if (flip) canvas.scale(-1, 1);
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: opacity);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(-w / 2, -h, w, h),
      paint,
    );
    canvas.restore();
  }

  void _player(Canvas canvas) {
    final T = tile;
    final p = engine.player;
    final pos = p.pos;
    final hop = p.moving ? math.sin(p.t * math.pi).abs() * 0.08 : 0.0;
    final breathe = engine.motion ? math.sin(t * 2.2) * 0.012 : 0.0;
    final lunge = engine.lunge * 0.22;
    final feet = Offset(
      (pos.dx + 0.5 + p.facing.dx * lunge) * T,
      (pos.dy + 0.9 + p.facing.dy * lunge) * T,
    );
    _shadow(canvas, feet, 0.85);
    final img = art.hero;
    if (img != null) {
      _image(
        canvas,
        img,
        feet - Offset(0, hop * T),
        1.75 + breathe,
        flip: p.facingLeft,
        tilt: p.moving ? math.sin(p.t * math.pi * 2) * 0.04 : 0,
      );
    } else {
      final body = Paint()..color = const Color(0xFFB9C0CC);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: feet - Offset(0, T * 0.6),
            width: T * 0.5,
            height: T * 1.1,
          ),
          Radius.circular(T * 0.2),
        ),
        body,
      );
    }
  }

  void _wisp(Canvas canvas) {
    final T = tile;
    final w = engine.wisp;
    final bob = engine.motion ? math.sin(t * 2.6) * 0.08 : 0.0;
    final c = Offset((w.dx + 0.5) * T, (w.dy + 0.5 + bob) * T);
    final glow = Rect.fromCircle(center: c, radius: T * 0.6);
    canvas.drawCircle(
      c,
      T * 0.6,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFC46B).withValues(alpha: 0.45),
            const Color(0x00FFC46B),
          ],
        ).createShader(glow),
    );
    final img = art.wisp;
    if (img != null) {
      _image(canvas, img, c + Offset(0, T * 0.32), 0.62);
    } else {
      canvas.drawCircle(c, T * 0.14, Paint()..color = const Color(0xFFFFD48A));
    }
  }

  void _bug(Canvas canvas, Bug b) {
    final T = tile;
    final pos = b.pos;
    final hop = b.moving ? math.sin(b.t * math.pi).abs() * 0.18 : 0.0;
    final feet = Offset((pos.dx + 0.5) * T, (pos.dy + 0.88 - hop) * T);
    if (b.alive) _shadow(canvas, Offset(feet.dx, (pos.dy + 0.88) * T), 0.7);
    final dying = b.alive ? 0.0 : (b.dying / 0.5).clamp(0.0, 1.0);
    final wobble = engine.motion ? math.sin(t * 3.2 + b.phase) * 0.07 : 0.0;
    final img = art.bug;
    if (img != null) {
      _image(
        canvas,
        img,
        feet,
        1.05,
        flip: b.facingLeft,
        tilt: wobble,
        opacity: 1 - dying,
        scale: 1 + dying * 0.8,
      );
    } else {
      canvas.drawCircle(
        feet - Offset(0, T * 0.35),
        T * 0.3 * (1 + dying),
        Paint()..color = const Color(0xFF2A4BC4).withValues(alpha: 1 - dying),
      );
    }
  }

  void _coin(Canvas canvas, Cell c) {
    final T = tile;
    final phase = c.x * 0.7 + c.y * 1.3;
    final bob = engine.motion ? math.sin(t * 2.5 + phase) * 0.06 : 0.0;
    final center = Offset((c.x + 0.5) * T, (c.y + 0.42 + bob) * T);
    _shadow(canvas, Offset((c.x + 0.5) * T, (c.y + 0.72) * T), 0.4, 0.4);
    final spin = engine.motion ? math.cos(t * 2.6 + phase) : 1.0;
    final w = T * 0.34 * spin.abs() + T * 0.04;
    final rect = Rect.fromCenter(center: center, width: w, height: T * 0.34);
    canvas.drawCircle(
      center,
      T * 0.4,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD55A).withValues(alpha: 0.3),
            const Color(0x00FFD55A),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: T * 0.4)),
    );
    canvas.drawOval(rect, Paint()..color = const Color(0xFF8A5A10));
    canvas.drawOval(
      rect.deflate(T * 0.025),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF1B0), Color(0xFFF2B636), Color(0xFFB57A14)],
        ).createShader(rect),
    );
    if (spin.abs() > 0.5) {
      canvas.drawOval(
        rect.deflate(T * 0.08),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.015
          ..color = const Color(0xFF9A6A14).withValues(alpha: 0.7),
      );
    }
  }

  void _torch(Canvas canvas, Cell c) {
    final T = tile;
    final base = Offset((c.x + 0.5) * T, (c.y + 0.78) * T);
    final bracket = Paint()..color = const Color(0xFF1E1A22);
    canvas.drawRect(
      Rect.fromCenter(center: base, width: T * 0.1, height: T * 0.22),
      bracket,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: base - Offset(0, T * 0.12),
        width: T * 0.2,
        height: T * 0.07,
      ),
      Paint()..color = const Color(0xFF4A3B2A),
    );
    _flame(canvas, base - Offset(0, T * 0.15), 0.55, c.x * 1.3 + c.y);
  }

  void _flame(Canvas canvas, Offset bottom, double scale, double phase) {
    final T = tile;
    final f = engine.motion
        ? 0.85 +
              0.12 * math.sin(t * 13 + phase) +
              0.07 * math.sin(t * 7.3 + phase * 2)
        : 1.0;
    final sway = engine.motion ? math.sin(t * 5 + phase) * 0.04 : 0.0;
    void tongue(double w, double h, Color color) {
      final hh = h * T * scale * f;
      final ww = w * T * scale;
      final tip = bottom + Offset(sway * T, -hh);
      final path = Path()
        ..moveTo(bottom.dx, bottom.dy)
        ..cubicTo(
          bottom.dx - ww,
          bottom.dy - hh * 0.2,
          tip.dx - ww * 0.5,
          tip.dy + hh * 0.45,
          tip.dx,
          tip.dy,
        )
        ..cubicTo(
          tip.dx + ww * 0.5,
          tip.dy + hh * 0.45,
          bottom.dx + ww,
          bottom.dy - hh * 0.2,
          bottom.dx,
          bottom.dy,
        )
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    canvas.drawCircle(
      bottom - Offset(0, T * 0.2 * scale),
      T * 0.55 * scale,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFFFF8A2B).withValues(alpha: 0.5),
                const Color(0x00FF8A2B),
              ],
            ).createShader(
              Rect.fromCircle(
                center: bottom - Offset(0, T * 0.2 * scale),
                radius: T * 0.55 * scale,
              ),
            ),
    );
    tongue(0.26, 0.62, const Color(0xE6FF4A1C));
    tongue(0.18, 0.46, const Color(0xF2FF9A2E));
    tongue(0.1, 0.28, const Color(0xFFFFEDB0));
  }

  void _prop(Canvas canvas, Prop prop) {
    switch (prop.kind) {
      case PropKind.portal:
        _portal(canvas, prop);
      case PropKind.sage:
        _sage(canvas, prop);
      case PropKind.chest:
        _chest(canvas, prop);
      case PropKind.crystal:
        _crystal(canvas, prop);
      case PropKind.brazier:
        _brazier(canvas, prop);
      case PropKind.pillar:
        _pillar(canvas, prop);
    }
  }

  void _pillar(Canvas canvas, Prop prop) {
    final T = tile;
    final x = prop.at.x * T;
    final y = prop.at.y * T;
    _shadow(canvas, Offset(x + T / 2, y + T * 0.92), 1.1, 0.6);
    final shaft = Rect.fromLTRB(
      x + T * 0.24,
      y - T * 0.75,
      x + T * 0.76,
      y + T * 0.8,
    );
    canvas.drawRect(
      shaft,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6A6175), Color(0xFF4A4352), Color(0xFF2A2530)],
          stops: [0, 0.45, 1],
        ).createShader(shaft),
    );
    final flute = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..strokeWidth = math.max(1, T * 0.02);
    for (var i = 1; i < 4; i++) {
      final fx = shaft.left + shaft.width * i / 4;
      canvas.drawLine(
        Offset(fx, shaft.top + T * 0.1),
        Offset(fx, shaft.bottom - T * 0.05),
        flute,
      );
    }
    final cap = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF7A7085), Color(0xFF332D3A)],
      ).createShader(Rect.fromLTWH(x, y, T, T));
    canvas.drawRect(
      Rect.fromLTRB(x + T * 0.14, y - T * 0.9, x + T * 0.86, y - T * 0.72),
      cap,
    );
    canvas.drawRect(
      Rect.fromLTRB(x + T * 0.14, y + T * 0.76, x + T * 0.86, y + T * 0.96),
      cap,
    );
  }

  void _brazier(Canvas canvas, Prop prop) {
    final T = tile;
    final cx = (prop.at.x + 0.5) * T;
    final y = prop.at.y * T;
    _shadow(canvas, Offset(cx, y + T * 0.9), 0.8);
    final iron = Paint()
      ..color = const Color(0xFF241F28)
      ..strokeWidth = T * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - T * 0.2, y + T * 0.88),
      Offset(cx - T * 0.08, y + T * 0.5),
      iron,
    );
    canvas.drawLine(
      Offset(cx + T * 0.2, y + T * 0.88),
      Offset(cx + T * 0.08, y + T * 0.5),
      iron,
    );
    canvas.drawLine(Offset(cx, y + T * 0.9), Offset(cx, y + T * 0.5), iron);
    final bowl = Path()
      ..moveTo(cx - T * 0.3, y + T * 0.38)
      ..quadraticBezierTo(cx, y + T * 0.72, cx + T * 0.3, y + T * 0.38)
      ..close();
    canvas.drawPath(
      bowl,
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF5A4A3E), Color(0xFF2A221E)],
            ).createShader(
              Rect.fromLTWH(cx - T * 0.3, y + T * 0.38, T * 0.6, T * 0.34),
            ),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, y + T * 0.38),
        width: T * 0.6,
        height: T * 0.12,
      ),
      Paint()..color = const Color(0xFFFF7A2E),
    );
    _flame(canvas, Offset(cx, y + T * 0.4), 0.9, prop.at.x + prop.at.y * 2.0);
  }

  void _portal(Canvas canvas, Prop prop) {
    final T = tile;
    final world = prop.world!;
    final color = palette.world(world);
    final cx = (prop.at.x + 0.5) * T;
    final cy = (prop.at.y + 0.05) * T;
    final R = T * 0.78;
    final center = Offset(cx, cy);

    // The plinth it stands on.
    final plinth = Rect.fromCenter(
      center: Offset(cx, (prop.at.y + 0.82) * T),
      width: T * 1.3,
      height: T * 0.34,
    );
    _shadow(canvas, plinth.center + Offset(0, T * 0.05), 1.7, 0.6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(plinth, Radius.circular(T * 0.05)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5E5568), Color(0xFF2B2631)],
        ).createShader(plinth),
    );
    // Legs of the arch down to the plinth.
    final leg = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF5A5164), Color(0xFF2C2733)],
      ).createShader(Rect.fromLTWH(cx - R, cy, R * 2, R));
    canvas.drawRect(
      Rect.fromLTRB(cx - R - T * 0.06, cy, cx - R + T * 0.14, plinth.top + 2),
      leg,
    );
    canvas.drawRect(
      Rect.fromLTRB(cx + R - T * 0.14, cy, cx + R + T * 0.06, plinth.top + 2),
      leg,
    );

    // The vortex, with the project's picture swirling inside it.
    final inner = Rect.fromCircle(center: center, radius: R - T * 0.08);
    canvas.save();
    canvas.clipPath(Path()..addOval(inner));
    canvas.drawRect(
      inner,
      Paint()..color = Color.lerp(color, Colors.black, 0.75)!,
    );
    final img = art.portals[world];
    if (img != null) {
      final scale =
          math.max(inner.width / img.width, inner.height / img.height) * 1.15;
      final w = img.width * scale;
      final h = img.height * scale;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      if (engine.motion) canvas.rotate(math.sin(t * 0.4) * 0.05);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(
            alpha: visited.contains(world) ? 0.8 : 0.55,
          ),
      );
      canvas.restore();
    }
    canvas.drawCircle(
      center,
      inner.width / 2,
      Paint()
        ..shader = SweepGradient(
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.25),
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.45),
            color.withValues(alpha: 0),
          ],
          transform: GradientRotation(t * 1.6),
        ).createShader(inner),
    );
    canvas.drawCircle(
      center,
      inner.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.35),
            color.withValues(alpha: 0.15),
            Colors.black.withValues(alpha: 0.55),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(inner),
    );
    canvas.restore();

    // The stone ring, its highlight and its runes.
    canvas.drawCircle(
      center,
      R,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.17
        ..shader = const SweepGradient(
          colors: [Color(0xFF6E6578), Color(0xFF2E2935), Color(0xFF6E6578)],
          transform: GradientRotation(-math.pi / 4),
        ).createShader(Rect.fromCircle(center: center, radius: R)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: R + T * 0.05),
      math.pi * 1.05,
      math.pi * 0.6,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.025
        ..color = Colors.white.withValues(alpha: 0.3),
    );
    final pulse = 0.6 + 0.4 * math.sin(t * 2.4 + prop.at.x);
    final rune = Paint()
      ..color = color.withValues(alpha: 0.85 * pulse)
      ..strokeWidth = T * 0.03
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final a = i / 10 * math.pi * 2 - math.pi / 2;
      final o = center + Offset(math.cos(a), math.sin(a)) * R;
      final tangent = Offset(-math.sin(a), math.cos(a)) * T * 0.04;
      canvas.drawLine(o - tangent, o + tangent, rune);
    }
    // Keystone with the world number.
    final key = center - Offset(0, R);
    canvas.drawPath(
      Path()
        ..moveTo(key.dx, key.dy - T * 0.16)
        ..lineTo(key.dx + T * 0.13, key.dy)
        ..lineTo(key.dx, key.dy + T * 0.16)
        ..lineTo(key.dx - T * 0.13, key.dy)
        ..close(),
      Paint()..color = color,
    );
    if (visited.contains(world)) {
      final star = Paint()..color = const Color(0xFFFFD55A);
      canvas.drawCircle(key, T * 0.05, star);
    }
  }

  void _sage(Canvas canvas, Prop prop) {
    final T = tile;
    final feet = Offset((prop.at.x + 0.5) * T, (prop.at.y + 0.9) * T);
    _shadow(canvas, feet, 0.9);
    final bob = engine.motion ? math.sin(t * 1.6) * 0.03 : 0.0;
    final img = art.sage;
    final faceLeft = engine.player.pos.dx < prop.at.x;
    if (img != null) {
      _image(canvas, img, feet - Offset(0, bob * T), 1.9, flip: !faceLeft);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: feet - Offset(0, T * 0.7),
            width: T * 0.6,
            height: T * 1.3,
          ),
          Radius.circular(T * 0.25),
        ),
        Paint()..color = const Color(0xFF5B7BA6),
      );
    }
    // The quill's glow.
    final tip = feet + Offset((faceLeft ? -0.38 : 0.38) * T, -1.7 * T);
    canvas.drawCircle(
      tip,
      T * 0.35,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFBFE3FF).withValues(alpha: 0.35),
            const Color(0x00BFE3FF),
          ],
        ).createShader(Rect.fromCircle(center: tip, radius: T * 0.35)),
    );
  }

  void _chest(Canvas canvas, Prop prop) {
    final T = tile;
    final x = prop.at.x * T;
    final y = prop.at.y * T;
    _shadow(canvas, Offset(x + T / 2, y + T * 0.9), 1.0, 0.6);
    final body = Rect.fromLTRB(
      x + T * 0.1,
      y + T * 0.42,
      x + T * 0.9,
      y + T * 0.88,
    );
    final wood = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF8A5530), Color(0xFF4A2A16)],
      ).createShader(body);
    final gold = Paint()..color = const Color(0xFFD8A845);
    final open = engine.chestOpen;
    if (open) {
      // Light spilling out of the open chest.
      final glow = Rect.fromCenter(
        center: Offset(x + T / 2, y + T * 0.3),
        width: T * 1.6,
        height: T * 1.4,
      );
      canvas.drawOval(
        glow,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFD55A).withValues(alpha: 0.55),
              const Color(0x00FFD55A),
            ],
          ).createShader(glow),
      );
      final lid = Path()
        ..moveTo(x + T * 0.1, y + T * 0.42)
        ..lineTo(x + T * 0.9, y + T * 0.42)
        ..lineTo(x + T * 0.84, y + T * 0.08)
        ..lineTo(x + T * 0.16, y + T * 0.08)
        ..close();
      canvas.drawPath(lid, Paint()..color = const Color(0xFF3A2010));
      canvas.drawRect(
        Rect.fromLTRB(x + T * 0.14, y + T * 0.36, x + T * 0.86, y + T * 0.46),
        Paint()..color = const Color(0xFFFFE08A),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(T * 0.04)),
      wood,
    );
    if (!open) {
      final lid = Rect.fromLTRB(
        x + T * 0.08,
        y + T * 0.26,
        x + T * 0.92,
        y + T * 0.5,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          lid,
          topLeft: Radius.circular(T * 0.18),
          topRight: Radius.circular(T * 0.18),
        ),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA0683A), Color(0xFF5E361C)],
          ).createShader(lid),
      );
      canvas.drawRect(
        Rect.fromLTRB(x + T * 0.08, y + T * 0.46, x + T * 0.92, y + T * 0.51),
        gold,
      );
    }
    for (final fx in [0.24, 0.76]) {
      canvas.drawRect(
        Rect.fromLTRB(
          x + T * (fx - 0.04),
          y + T * (open ? 0.42 : 0.28),
          x + T * (fx + 0.04),
          y + T * 0.88,
        ),
        gold,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x + T / 2, y + T * 0.56),
          width: T * 0.14,
          height: T * 0.16,
        ),
        Radius.circular(T * 0.02),
      ),
      gold,
    );
  }

  void _crystal(Canvas canvas, Prop prop) {
    final T = tile;
    final cx = (prop.at.x + 0.5) * T;
    final base = (prop.at.y + 0.85) * T;
    // Pedestal.
    _shadow(canvas, Offset(cx, base), 1.2, 0.6);
    final ped = Rect.fromLTRB(
      cx - T * 0.32,
      base - T * 0.36,
      cx + T * 0.32,
      base,
    );
    canvas.drawRect(
      ped,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6A6175), Color(0xFF2A2530)],
        ).createShader(ped),
    );
    canvas.drawRect(
      Rect.fromLTRB(
        cx - T * 0.4,
        base - T * 0.42,
        cx + T * 0.4,
        base - T * 0.34,
      ),
      Paint()..color = const Color(0xFF7A7085),
    );

    final float = engine.motion ? math.sin(t * 1.8) * 0.08 : 0.0;
    final center = Offset(cx, base - T * (1.15 + float));
    final r = T * 0.36;
    final h = T * 0.62;
    final a0 = engine.motion ? t * 0.9 : 0.6;
    final glowRect = Rect.fromCircle(center: center, radius: T * 1.1);
    canvas.drawCircle(
      center,
      T * 1.1,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            palette.pink.withValues(alpha: 0.4),
            palette.cyan.withValues(alpha: 0.12),
            Colors.transparent,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(glowRect),
    );

    final eq = [
      for (var k = 0; k < 4; k++)
        (
          a: a0 + k * math.pi / 2,
          p:
              center +
              Offset(
                math.cos(a0 + k * math.pi / 2) * r,
                math.sin(a0 + k * math.pi / 2) * r * 0.32,
              ),
        ),
    ];
    final top = center - Offset(0, h);
    final bottom = center + Offset(0, h * 0.85);
    final faces = <(double, Path, double)>[];
    for (var k = 0; k < 4; k++) {
      final a = eq[k];
      final b = eq[(k + 1) % 4];
      final mid = (a.a + b.a) / 2;
      final depth = math.sin(mid);
      final light = (math.cos(mid - 0.8) + 1) / 2;
      faces.add((
        depth,
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(a.p.dx, a.p.dy)
          ..lineTo(b.p.dx, b.p.dy)
          ..close(),
        light,
      ));
      faces.add((
        depth,
        Path()
          ..moveTo(bottom.dx, bottom.dy)
          ..lineTo(a.p.dx, a.p.dy)
          ..lineTo(b.p.dx, b.p.dy)
          ..close(),
        light * 0.6,
      ));
    }
    faces.sort((a, b) => a.$1.compareTo(b.$1));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, T * 0.015)
      ..color = Colors.white.withValues(alpha: 0.45);
    for (final f in faces) {
      final c = Color.lerp(palette.pink, palette.cyan, f.$3)!;
      canvas.drawPath(
        f.$2,
        Paint()
          ..color = Color.lerp(
            c,
            Colors.white,
            f.$3 * 0.35,
          )!.withValues(alpha: 0.92),
      );
      canvas.drawPath(f.$2, edge);
    }
  }

  // Particles ------------------------------------------------------------------

  void _particles(Canvas canvas) {
    final T = tile;
    final paint = Paint();
    for (final p in engine.particles) {
      final o = Offset(p.x * T, p.y * T);
      final a = p.fade;
      switch (p.kind) {
        case ParticleKind.ember:
        case ParticleKind.swirl:
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.fill
            ..color = p.color.withValues(alpha: a * 0.9);
          canvas.drawCircle(o, p.size * T, paint);
          paint.color = p.color.withValues(alpha: a * 0.25);
          canvas.drawCircle(o, p.size * T * 3, paint);
        case ParticleKind.mote:
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.fill
            ..color = p.color.withValues(alpha: 0.35 * math.sin(a * math.pi));
          canvas.drawCircle(o, p.size * T, paint);
        case ParticleKind.spark:
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, T * 0.025)
            ..strokeCap = StrokeCap.round
            ..color = p.color.withValues(alpha: a);
          canvas.drawLine(o, o - Offset(p.vx, p.vy) * T * 0.03, paint);
        case ParticleKind.ink:
          paint
            ..blendMode = BlendMode.srcOver
            ..style = PaintingStyle.fill
            ..color = p.color.withValues(alpha: a);
          canvas.drawCircle(o, p.size * T, paint);
        case ParticleKind.sparkle:
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.fill
            ..color = p.color.withValues(alpha: a);
          final s = p.size * T * 1.6;
          canvas.drawPath(
            Path()
              ..moveTo(o.dx, o.dy - s)
              ..lineTo(o.dx + s * 0.28, o.dy - s * 0.28)
              ..lineTo(o.dx + s, o.dy)
              ..lineTo(o.dx + s * 0.28, o.dy + s * 0.28)
              ..lineTo(o.dx, o.dy + s)
              ..lineTo(o.dx - s * 0.28, o.dy + s * 0.28)
              ..lineTo(o.dx - s, o.dy)
              ..lineTo(o.dx - s * 0.28, o.dy - s * 0.28)
              ..close(),
            paint,
          );
      }
    }
  }

  // Light ------------------------------------------------------------------------

  void _lighting(Canvas canvas, Size size, Offset origin) {
    final T = tile;
    final full = Offset.zero & size;
    final lights = <(Offset, double, Color?)>[];
    Offset screen(double x, double y) => Offset(x * T, y * T) + origin;
    double flick(double phase) => engine.motion
        ? 0.92 +
              0.06 * math.sin(t * 11 + phase) +
              0.04 * math.sin(t * 5.7 + phase * 3)
        : 1.0;

    final pp = engine.player.pos;
    lights.add((screen(pp.dx + 0.5, pp.dy + 0.4), 4.2, null));
    final w = engine.wisp;
    lights.add((
      screen(w.dx + 0.5, w.dy + 0.5),
      3.0 * flick(1),
      const Color(0xFFFFB45A),
    ));
    for (final p in map.props) {
      switch (p.kind) {
        case PropKind.brazier:
          lights.add((
            screen(p.at.x + 0.5, p.at.y + 0.2),
            3.0 * flick(p.at.x.toDouble()),
            const Color(0xFFFF8A2B),
          ));
        case PropKind.portal:
          lights.add((
            screen(p.at.x + 0.5, p.at.y + 0.1),
            2.8,
            palette.world(p.world!),
          ));
        case PropKind.crystal:
          lights.add((screen(p.at.x + 0.5, p.at.y - 0.3), 3.2, palette.pink));
        case PropKind.sage:
          lights.add((
            screen(p.at.x + 0.5, p.at.y - 0.4),
            1.6,
            const Color(0xFFBFE3FF),
          ));
        case PropKind.chest:
          if (engine.chestOpen) {
            lights.add((
              screen(p.at.x + 0.5, p.at.y + 0.3),
              1.8,
              const Color(0xFFFFD55A),
            ));
          }
        case PropKind.pillar:
          break;
      }
    }
    for (final c in map.torches) {
      lights.add((
        screen(c.x + 0.5, c.y + 0.6),
        2.2 * flick(c.y.toDouble()),
        const Color(0xFFFF9A3C),
      ));
    }

    final onScreen = lights
        .where((l) => full.inflate(l.$2 * T).contains(l.$1))
        .toList();

    canvas.saveLayer(full, Paint());
    canvas.drawRect(
      full,
      Paint()
        ..color =
            (palette.dark ? const Color(0xFF040309) : const Color(0xFF0E0B16))
                .withValues(alpha: palette.dark ? 0.88 : 0.7),
    );
    final cut = Paint()..blendMode = BlendMode.dstOut;
    for (final l in onScreen) {
      final r = l.$2 * T;
      cut.shader = RadialGradient(
        colors: [
          Colors.black,
          Colors.black.withValues(alpha: 0.75),
          Colors.black.withValues(alpha: 0),
        ],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromCircle(center: l.$1, radius: r));
      canvas.drawCircle(l.$1, r, cut);
    }
    canvas.restore();

    // Coloured bloom on top.
    final glow = Paint()..blendMode = BlendMode.plus;
    for (final l in onScreen) {
      final color = l.$3;
      if (color == null) continue;
      final r = l.$2 * T * 0.8;
      glow.shader = RadialGradient(
        colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: l.$1, radius: r));
      canvas.drawCircle(l.$1, r, glow);
    }
  }

  void _vignette(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          radius: 0.9,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
          stops: const [0.6, 1],
        ).createShader(full),
    );
  }

  @override
  bool shouldRepaint(DungeonPainter old) =>
      old.tile != tile ||
      old.palette.dark != palette.dark ||
      old.visited.length != visited.length;
}

/// The little map in the corner: rooms you have found, portals, and you.
class MinimapPainter extends CustomPainter {
  MinimapPainter({
    required this.engine,
    required this.palette,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final DungeonEngine engine;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / DungeonMap.width;
    final map = engine.map;
    final known = Paint()..color = const Color(0xFF4A4256);
    final unknown = Paint()..color = const Color(0xFF221E29);
    Rect area(Area a) => Rect.fromLTRB(
      a.left * s,
      a.top * s,
      (a.right + 1) * s,
      (a.bottom + 1) * s,
    );
    for (final a in DungeonMap.corridors) {
      canvas.drawRect(area(a), unknown);
    }
    for (final e in map.rooms.entries) {
      final r = area(e.value);
      final found = engine.discovered.contains(e.key);
      canvas.drawRect(r, found ? known : unknown);
      if (found) {
        final w = worldOfRoom(e.key);
        canvas.drawRect(
          r.deflate(0.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = (w != null ? palette.world(w) : const Color(0xFFB88A3E))
                .withValues(alpha: 0.8),
        );
      }
    }
    for (final p in map.props) {
      if (!engine.discovered.contains(map.roomAt(p.at))) continue;
      final c = Offset((p.at.x + 0.5) * s, (p.at.y + 0.5) * s);
      switch (p.kind) {
        case PropKind.portal:
          canvas.drawCircle(
            c,
            s * 0.9,
            Paint()..color = palette.world(p.world!),
          );
        case PropKind.crystal:
          canvas.drawCircle(c, s * 0.8, Paint()..color = palette.pink);
        case PropKind.chest:
        case PropKind.sage:
          canvas.drawCircle(
            c,
            s * 0.55,
            Paint()..color = const Color(0xFFE8C27A),
          );
        case PropKind.brazier:
        case PropKind.pillar:
          break;
      }
    }
    final pp = engine.player.pos;
    final pc = Offset((pp.dx + 0.5) * s, (pp.dy + 0.5) * s);
    final pulse = engine.motion ? 0.5 + 0.5 * math.sin(engine.time * 5) : 1.0;
    canvas.drawCircle(
      pc,
      s * (1.2 + pulse * 0.6),
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );
    canvas.drawCircle(pc, s * 0.9, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(MinimapPainter old) => false;
}
