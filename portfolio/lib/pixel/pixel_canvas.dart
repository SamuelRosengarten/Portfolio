import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'pixel_atlas.dart';

/// A light in the scene, in stage pixels.
class PixelLight {
  const PixelLight(
    this.x,
    this.y,
    this.radius,
    this.color,
    this.power, {
    this.height = 10,
    this.shadows = false,
  });

  final double x;
  final double y;
  final double radius;
  final ui.Color color;

  /// 1 lights a surface right under it to about its full colour.
  final double power;

  /// Above the floor, in pixels. Low lights rake across the relief.
  final double height;

  /// Whether walls block it. Only in a scene with a [PixelMood.level].
  final bool shadows;
}

/// What the stage is drawn on: everything lands on whole pixels, and is
/// drawn twice in step, once as colour and once as the surface that colour
/// sits on, which is what lets the lights rake across it.
class PixelCanvas {
  PixelCanvas(this.width, this.height)
    : _colorRec = ui.PictureRecorder(),
      _surfaceRec = ui.PictureRecorder() {
    final all = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    color = ui.Canvas(_colorRec, all)..clipRect(all, doAntiAlias: false);
    surface = ui.Canvas(_surfaceRec, all)
      ..clipRect(all, doAntiAlias: false)
      ..drawRect(all, ui.Paint()..color = flat);
  }

  /// The stage's size, in whole pixels.
  final int width;
  final int height;

  final ui.PictureRecorder _colorRec;
  final ui.PictureRecorder _surfaceRec;

  /// The two layers. Draw through the methods below where you can; anything
  /// drawn straight on [color] keeps whatever surface was under it.
  late final ui.Canvas color;
  late final ui.Canvas surface;

  final List<PixelLight> lights = [];

  /// A surface that faces us, neither shiny nor bright.
  static const flat = ui.Color(0xFF808000);

  /// The same, with gloss (over .5 it is metal) or, winning over it, glow.
  static ui.Color matter({double gloss = 0, double glow = 0}) => ui.Color.from(
    alpha: 1,
    red: 128 / 255,
    green: 128 / 255,
    blue: glow > 0
        ? 0.5 + glow.clamp(0.0, 1.0) * 0.5
        : gloss.clamp(0.0, 1.0) * 0.49,
  );

  void save() {
    color.save();
    surface.save();
  }

  void restore() {
    color.restore();
    surface.restore();
  }

  void translate(double dx, double dy) {
    color.translate(dx.roundToDouble(), dy.roundToDouble());
    surface.translate(dx.roundToDouble(), dy.roundToDouble());
  }

  void clipRect(ui.Rect r) {
    color.clipRect(r, doAntiAlias: false);
    surface.clipRect(r, doAntiAlias: false);
  }

  void light(
    double x,
    double y,
    double radius,
    ui.Color c,
    double power, {
    double height = 10,
    bool shadows = false,
  }) => lights.add(
    PixelLight(x, y, radius, c, power, height: height, shadows: shadows),
  );

  /// Draws [name] with its pivot on ([x], [y]). [frame] wraps around.
  void sprite(
    PixelAtlas atlas,
    String name,
    double x,
    double y, {
    int frame = 0,
    bool flip = false,
    double opacity = 1,
    ui.Color? flash,
    double flashAmount = 0,
    double glow = 0,
    double scale = 1,
  }) {
    final s = atlas[name];
    if (s == null) return;
    blit(
      atlas.image,
      s.src.translate(s.src.width * (frame % s.frames), 0),
      ui.Offset(x, y),
      pivot: s.pivot,
      flip: flip,
      opacity: opacity,
      flash: flash,
      flashAmount: flashAmount,
      glow: glow,
      scale: scale,
    );
  }

  static final _plain = ui.Paint()..filterQuality = ui.FilterQuality.none;

  /// Mirrored art faces the other way: left becomes right in its surface.
  static final _mirrored = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..colorFilter = const ui.ColorFilter.matrix([
      -1, 0, 0, 0, 255, //
      0, 1, 0, 0, 0, //
      0, 0, 1, 0, 0, //
      0, 0, 0, 1, 0,
    ]);

  /// Draws part of a stacked picture (colours above, surface below) with its
  /// [pivot] on [at]. A [scale] other than 1 is for things seen at a
  /// distance, and stays hard-edged.
  void blit(
    ui.Image image,
    ui.Rect src,
    ui.Offset at, {
    ui.Offset pivot = ui.Offset.zero,
    bool flip = false,
    double opacity = 1,
    ui.Color? flash,
    double flashAmount = 0,
    double glow = 0,
    double scale = 1,
  }) {
    if (opacity <= 0.01) return;
    final x = at.dx.roundToDouble();
    final y = at.dy.roundToDouble();
    final dst = ui.Rect.fromLTWH(-pivot.dx, -pivot.dy, src.width, src.height);
    final paint = opacity >= 1 && (flash == null || flashAmount <= 0)
        ? _plain
        : (ui.Paint()
            ..filterQuality = ui.FilterQuality.none
            ..color = ui.Color.fromRGBO(255, 255, 255, opacity.clamp(0, 1))
            ..colorFilter = flash == null || flashAmount <= 0
                ? null
                : ui.ColorFilter.mode(
                    flash.withValues(alpha: flashAmount.clamp(0, 1)),
                    ui.BlendMode.srcATop,
                  ));
    final under = src.translate(0, image.height / 2);
    final ui.Paint matterPaint;
    if (glow > 0) {
      matterPaint = ui.Paint()
        ..filterQuality = ui.FilterQuality.none
        ..colorFilter = ui.ColorFilter.mode(
          matter(glow: glow),
          ui.BlendMode.srcIn,
        );
    } else {
      matterPaint = flip ? _mirrored : _plain;
    }
    for (final (c, s, p) in [
      (color, src, paint),
      if (opacity > 0.5) (surface, under, matterPaint),
    ]) {
      c.save();
      c.translate(x, y);
      if (flip || scale != 1) c.scale(flip ? -scale : scale, scale);
      c.drawImageRect(image, s, dst, p);
      c.restore();
    }
  }

  /// A filled box of whole pixels.
  void rect(
    double x,
    double y,
    double w,
    double h,
    ui.Color c, {
    double glow = 0,
    double gloss = 0,
  }) {
    final r = ui.Rect.fromLTWH(
      x.roundToDouble(),
      y.roundToDouble(),
      math.max(1, w.roundToDouble()),
      math.max(1, h.roundToDouble()),
    );
    color.drawRect(
      r,
      ui.Paint()
        ..isAntiAlias = false
        ..color = c,
    );
    if (c.a > 0.5 || glow > 0) {
      surface.drawRect(
        r,
        ui.Paint()
          ..isAntiAlias = false
          ..color = matter(gloss: gloss, glow: glow * c.a),
      );
    }
  }

  void dot(double x, double y, ui.Color c, {double glow = 0}) =>
      rect(x, y, 1, 1, c, glow: glow);

  /// Many single pixels of one colour in one draw: far cheaper than [dot]
  /// for sparks and lines.
  void dots(
    List<ui.Offset> at,
    ui.Color c, {
    double glow = 0,
    double size = 1,
  }) {
    if (at.isEmpty) return;
    final list = Float32List(at.length * 2);
    for (var i = 0; i < at.length; i++) {
      list[i * 2] = at[i].dx.floorToDouble() + size / 2;
      list[i * 2 + 1] = at[i].dy.floorToDouble() + size / 2;
    }
    void put(ui.Canvas canvas, ui.Color k) => canvas.drawRawPoints(
      ui.PointMode.points,
      list,
      ui.Paint()
        ..isAntiAlias = false
        ..strokeWidth = size
        ..strokeCap = ui.StrokeCap.square
        ..color = k,
    );
    put(color, c);
    if (c.a > 0.5 || glow > 0) put(surface, matter(glow: glow * c.a));
  }

  void line(
    double x0,
    double y0,
    double x1,
    double y1,
    ui.Color c, {
    double glow = 0,
    double size = 1,
  }) {
    final n = math.max((x1 - x0).abs(), (y1 - y0).abs()).ceil();
    dots(
      [
        for (var i = 0; i <= n; i++)
          ui.Offset(
            x0 + (x1 - x0) * (n == 0 ? 0 : i / n),
            y0 + (y1 - y0) * (n == 0 ? 0 : i / n),
          ),
      ],
      c,
      glow: glow,
      size: size,
    );
  }

  /// A hard-edged filled ellipse, a row at a time.
  void ellipse(
    double cx,
    double cy,
    double rx,
    double ry,
    ui.Color c, {
    double glow = 0,
    double gloss = 0,
  }) {
    if (rx < 0.5 || ry < 0.5) return;
    final path = ui.Path();
    for (var j = -ry.floor(); j <= ry.floor(); j++) {
      final half = rx * math.sqrt(math.max(0, 1 - j * j / (ry * ry)));
      path.addRect(
        ui.Rect.fromLTRB(
          (cx - half).roundToDouble(),
          (cy + j).roundToDouble(),
          (cx + half).roundToDouble(),
          (cy + j).roundToDouble() + 1,
        ),
      );
    }
    color.drawPath(
      path,
      ui.Paint()
        ..isAntiAlias = false
        ..color = c,
    );
    if (c.a > 0.5 || glow > 0) {
      surface.drawPath(
        path,
        ui.Paint()
          ..isAntiAlias = false
          ..color = matter(gloss: gloss, glow: glow * c.a),
      );
    }
  }

  /// A one-pixel ring, or part of one from [from] to [to] (radians). [gap]
  /// leaves that share of it out in even dashes.
  void ring(
    double cx,
    double cy,
    double rx,
    double ry,
    ui.Color c, {
    double glow = 0,
    double from = 0,
    double to = math.pi * 2,
    double size = 1,
    int dashes = 0,
    double turn = 0,
  }) {
    final n = (math.max(rx, ry) * (to - from).abs() * 1.2).ceil();
    if (n <= 0) return;
    dots(
      [
        for (var i = 0; i <= n; i++)
          if (dashes == 0 || (i * dashes * 2 ~/ n).isEven)
            ui.Offset(
              cx + math.cos(from + turn + (to - from) * i / n) * rx,
              cy + math.sin(from + turn + (to - from) * i / n) * ry,
            ),
      ],
      c,
      glow: glow,
      size: size,
    );
  }

  /// The soft-stepped shadow under something standing at ([x], [y]).
  void shadow(double x, double y, double w, [double strength = 0.4]) {
    final c = ui.Color.fromRGBO(12, 6, 24, strength.clamp(0, 1));
    ellipse(x, y, w / 2, math.max(1, w / 5.2), c);
    ellipse(x, y, w / 3, math.max(1, w / 8), c);
  }

  /// Draws every box in [batch] at once, on the colour layer or the surface.
  void batch(PixelBatch batch, {bool onSurface = false}) =>
      batch._drawOn(onSurface ? surface : color);

  /// Both layers as one picture: colour in the top half, surface below.
  ui.Picture finish() {
    final a = _colorRec.endRecording();
    final b = _surfaceRec.endRecording();
    final rec = ui.PictureRecorder();
    ui.Canvas(rec)
      ..drawPicture(a)
      ..translate(0, height.toDouble())
      ..drawPicture(b);
    final out = rec.endRecording();
    a.dispose();
    b.dispose();
    return out;
  }
}

/// Many flat boxes of whole pixels in a single draw, for things made of
/// hundreds of them, like a road drawn a row at a time.
class PixelBatch {
  PixelBatch(int most)
    : _at = Float32List(most * 12),
      _colors = Int32List(most * 6);

  final Float32List _at;
  final Int32List _colors;
  int _n = 0;

  void clear() => _n = 0;

  void add(double l, double t, double r, double b, ui.Color c) {
    if (r <= l || b <= t || (_n + 1) * 6 > _colors.length) return;
    final i = _n * 12;
    _at
      ..[i] = l
      ..[i + 1] = t
      ..[i + 2] = r
      ..[i + 3] = t
      ..[i + 4] = r
      ..[i + 5] = b
      ..[i + 6] = l
      ..[i + 7] = t
      ..[i + 8] = r
      ..[i + 9] = b
      ..[i + 10] = l
      ..[i + 11] = b;
    final argb = c.toARGB32();
    for (var k = 0; k < 6; k++) {
      _colors[_n * 6 + k] = argb;
    }
    _n++;
  }

  void _drawOn(ui.Canvas canvas) {
    if (_n == 0) return;
    final v = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_at, 0, _n * 12),
      colors: Int32List.sublistView(_colors, 0, _n * 6),
    );
    canvas.drawVertices(v, ui.BlendMode.dst, ui.Paint()..isAntiAlias = false);
    v.dispose();
  }
}
